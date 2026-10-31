// -----------------------------------------------------------------------------
// adpll_pd
// Detector de fase por muestreo (timestamp) + filtro PI con shifts del ADPLL,
// con el chequeo de periodo (fbad) y la comparacion de lock. Extraido de
// adpll.v (2026-10-30) sin cambios funcionales.
//
//  Pipeline (t = clk del flanco aceptado rise):
//    t+1: theta = acc (fase del NCO en el flanco)
//    t+2: e2 = theta - off_eff (32 b con signo, modulo 1 ciclo)
//    t+3: e3 = e2; pcorr = e2 >>> kp_sh (P); icorr = (e2 << 16) >>> (ki_sh + lg2P) (I, 48 b);
//         lt = (|e2| < lock_thr); fbad = period_mon fuera de [p_ref - p_ref/8, p_ref + p_ref/8]
//    v1..v4: rise & trk retrasado 1..4 clk. Con v3 se usan e3/pcorr/icorr/lt/fbad
//    (quien instancia corrige ftw y arma acc_step); con v4 se aplica acc_step.
//  - lg2P = floor(log2(p_ref)) (priority encoder registrado): normaliza la rama I
//    (ki/P). Critico con ki_sh = 2*kp_sh + 2.
//  - fbad usa period_mon ya actualizado (period_mon cambia 1 clk despues de rise).
//    Ojo (bug conocido, problema 23): p_hi tiene PW bits y desborda con P > 8/9 * 2^PW.
//  - Solo v1..v4 tienen reset; el resto de los registros no (se cargan en uso).
// -----------------------------------------------------------------------------
module adpll_pd #(
    parameter PW = 24                           // ancho de los periodos (clk)
) (
    input  wire                 clk,
    input  wire                 reset,          // sincronico, activo en alto (v1..v4)
    input  wire                 rise,           // flanco aceptado
    input  wire                 trk,            // FSM en TRACK
    input  wire        [32-1:0] acc,            // fase del NCO
    input  wire        [32-1:0] off_eff,        // fase esperada en el flanco
    input  wire        [5-1:0]  kp_sh,          // kp = 2^-kp_sh
    input  wire        [5-1:0]  ki_sh,          // ki = 2^-ki_sh (normalizado por P)
    input  wire        [15-1:0] lock_thr,       // |e| maximo para lock (1/2^16 ciclo)
    input  wire        [PW-1:0] p_ref,          // periodo de la adquisicion (clk)
    input  wire        [PW-1:0] period_mon,     // periodo del ultimo flanco (clk)
    output reg                  v3,             // e3/pcorr/icorr/lt/fbad validos (flanco de TRACK)
    output reg                  v4,             // aplicar acc_step
    output reg  signed [32-1:0] e3,             // error de fase (1/2^32 ciclo)
    output reg  signed [32-1:0] pcorr,          // correccion de fase (P)
    output reg  signed [48-1:0] icorr,          // correccion de frecuencia (I, unidades de ftw_f)
    output wire                 lt,             // |e| < lock_thr
    output reg                  fbad            // periodo fuera de +-1/8 de p_ref
);

    // ------------------------------------------------ lg2P y shift de I
    // lg2P sale de p_ref (fijo en TRACK, que es donde se usa): una rafaga de flancos falsos no lo achica
    reg  [5-1:0]   lg2P_c;
    reg  [5-1:0]   lg2P;
    reg  [6-1:0]   ish;                         // ki_sh + lg2P (0..62)
    integer i;
    always @(*) begin
        lg2P_c = 5'd0;
        for (i = 0; i < PW; i = i + 1)
            if (p_ref[i]) lg2P_c = i[5-1:0];
    end
    always @(posedge clk) begin
        lg2P <= lg2P_c;
        ish  <= {1'b0, ki_sh} + {1'b0, lg2P};
    end

    // ------------------------------------------------ detector de fase (pipeline)
    reg         [32-1:0] theta;
    reg  signed [32-1:0] e2;
    reg  signed [32-1:0] thr_p, thr_n;
    reg                  lt_hi, lt_lo;
    reg                  v1, v2;
    reg         [PW-1:0] p_lo, p_hi;            // ventana +-1/8 de p_ref

    assign lt = lt_hi & lt_lo;

    always @(posedge clk) begin
        thr_p <= $signed({1'b0, lock_thr, 16'h0000});
        thr_n <= -$signed({1'b0, lock_thr, 16'h0000});
        p_lo  <= p_ref - {3'b000, p_ref[PW-1:3]};
        p_hi  <= p_ref + {3'b000, p_ref[PW-1:3]};
        if (rise)
            theta <= acc;                                   // timestamp
        e2    <= $signed(theta - off_eff);                  // error de fase, mod 2^32
        e3    <= e2;
        pcorr <= e2 >>> kp_sh;
        icorr <= $signed({e2, 16'h0000}) >>> ish;
        lt_hi <= (e2 < thr_p);
        lt_lo <= (e2 > thr_n);
        fbad  <= (period_mon < p_lo) || (period_mon > p_hi);   // period_mon ya es el del flanco
    end
    always @(posedge clk) begin
        if (reset) begin
            v1 <= 1'b0; v2 <= 1'b0; v3 <= 1'b0; v4 <= 1'b0;
        end else begin
            v1 <= rise & trk;
            v2 <= v1;
            v3 <= v2;
            v4 <= v3;
        end
    end

endmodule
