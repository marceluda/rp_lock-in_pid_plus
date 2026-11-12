// -----------------------------------------------------------------------------
// adpll
// ADPLL tipo II que engancha un NCO de 32 bits a una referencia binaria ref_in
// (opcion F del estudio pruebas/reportes/estudios/2026-10-29_1342_ADPLL.md):
//
//   - NCO: acc (32 b) += ftw cada clock; f = ftw * f_clk / 2^32 (0,029 Hz a
//     125 MHz). La frecuencia se guarda con 16 bits fraccionarios (ftw_f, 48 b)
//     para que el integrador no tenga sesgo por truncamiento. phase = acc[31:18].
//   - Detector de fase por muestreo ("timestamp"): en cada flanco de subida
//     aceptado de ref_in se latchea acc: e = acc - off_eff (32 b, con signo,
//     modulo 2^32 = 1 ciclo). Lineal en +-180 grados, no depende del duty cycle.
//   - Filtro PI con shifts:
//       P (salto de fase):  acc   -= e >>> kp_sh
//       I (frecuencia):     ftw_f -= (e << 16) >>> (ki_sh + lg2P)
//     lg2P = floor(log2(periodo medido)) normaliza la ganancia integral (ki/P).
//     Amortiguamiento critico con ki_sh = 2*kp_sh + 2 (kp_sh = 3, ki_sh = 8:
//     constante de tiempo ~16 periodos, BW ~ f_ref/40).
//   - Adquisicion (FLL de un tiro): mide 16 periodos consecutivos (cada uno
//     dentro de +-1/8 del anterior; si no, reinicia), ftw = 2^52 / suma
//     (divisor restoring de 53 clk), espera 8 clk y en el flanco siguiente
//     alinea la fase: acc := off_eff. Evita el pull-in y el enganche en
//     armonicos.
//   - Blanking (anti-rebote sin latencia): despues de cada cambio aceptado de
//     ref_in (subida o bajada) se ignoran los cambios durante blank clk. El
//     primer cruce pasa sin demora, asi que la latencia no cambia; elimina el
//     ringing de una cuadrada rapida (cruces falsos hasta ~17 clk despues del
//     flanco en RP2) que, despues de la bajada, daba subidas falsas en P/2 y
//     enganche en 2f. blank = 0: sin blanking. Requiere blank < P/2 (duty 50 %).
//   - Holdoff: se ignoran subidas antes de un minimo desde la ultima aceptada:
//     en TRACK 3P/8 del periodo de la adquisicion p_ref (fijo: una rafaga de
//     flancos falsos no lo achica; 3P/8 < P/2, asi un salto x2/x3 sigue dando
//     periodos fbad y re-adquiere en vez de quedar en un subarmonico); fuera de
//     TRACK, P/4 del ultimo periodo medido, con un minimo de HMIN = 8 clk.
//   - ref_lost: sin flanco en 2*P (P = p_ref en TRACK; fuera de TRACK, el
//     ultimo periodo medido) o, si no hay periodo medido (period_mon = 0, p. ej.
//     un solo flanco del transitorio despues de una perdida), con el contador
//     de periodo saturado (2^PW - 1 clk = 134 ms con PW = 24, el periodo maximo
//     medible). La FSM vuelve a medir y el NCO sigue con ftw_hold (holdover).
//   - Chequeo de frecuencia en seguimiento: un flanco con periodo fuera de
//     +-1/8 de p_ref (fbad) no corrige P ni I ni cuenta para el lock; 8
//     seguidos -> vuelve a medir (cuenta en status[6:4], satura en 7).
//   - Holdover: ftw_hold es un promedio IIR de primer orden de la ftw (antes de
//     corregir) en los flancos buenos de TRACK (no fbad):
//         havg += (ftw - havg) / 2^HOLD_SH
//     (constante de tiempo 2^HOLD_SH flancos; default HOLD_SH = 6: 64 flancos,
//     unas 4 veces la del lazo con kp_sh = 3, asi promedia el ciclo limite de
//     la rama I y sigue una deriva lenta). Arranca con la ftw de la division.
//     Al pasar a MEAS (ref_lost, en = 0 o re-adquisicion) se restaura.
//   - Lock: |e| < lock_thr durante 64 flancos seguidos.
//   - off_eff = phase_off + ftw * lat_comp: compensa una latencia fija de
//     lat_comp clk (formato 6.4) a cualquier frecuencia. Producto pipelinado
//     (4 registros) para cerrar a 125 MHz.
//
// Convencion de fase: phase_off es la fase del NCO en el flanco de subida de
// ref_in (+ lat_comp clk). phase_off = -16384 (-90 grados) => el coseno que
// genera DDS_mem con esta fase cruza por cero subiendo en el flanco.
//
// Latencias internas: ref_in -> flanco detectado: 1 clk (registro ref_r);
// flanco -> correccion de acc: 4 clk. Requiere periodo >= ~16 clk.
//
// en = 0: FSM en MEAS, NCO libre con ftw_hold (holdover).
// reset: sincronico, activo en alto; acc = 0, ftw = 0.
//
// Estructura (2026-10-30): la logica de cada bloque esta en un modulo aparte,
// instanciado aca; adpll.v conserva la maquina de estados (state, ftw_f, p_ref,
// contador de ALIGN, acc_step, err_mon, chequeo de frecuencia badcnt/n_reacq) y
// el cableado. Funcionalidad identica, ciclo a ciclo, a la version 0.1.0-5
// (adpll.v monolitico, md5 ecc3827d...):
//   u_nco    nco32         NCO de 32 b (acc), carga en ALIGN
//   u_edge   adpll_edge    blanking, holdoff, periodo (period_mon), ref_lost
//   u_meas   adpll_meas    medicion de 16 periodos (S_MEAS)
//   u_div    div_restoring 2^52 / suma (S_DIV, 53 clk)
//   u_pd     adpll_pd      detector de fase + PI (pcorr, icorr), fbad, |e| < lock_thr
//   u_lock   adpll_lock    lock detect (64 flancos)
//   u_hold   adpll_hold    IIR de la ftw para el holdover
//   u_off    adpll_offeff  off_eff = phase_off + ftw*lat_comp
// -----------------------------------------------------------------------------
module adpll #(
    parameter PW      = 24,                     // contador de periodo: 2^PW clk maximo (24 -> ~8,4 Hz)
    parameter HOLD_SH = 6                       // constante del IIR de ftw_hold: 2^HOLD_SH flancos
) (
    input  wire                 clk,
    input  wire                 reset,          // sincronico, activo en alto
    input  wire                 en,             // 0: MEAS + holdover
    input  wire                 ref_in,         // referencia binaria, sincronica a clk
    input  wire        [5-1:0]  kp_sh,          // kp = 2^-kp_sh
    input  wire        [5-1:0]  ki_sh,          // ki = 2^-ki_sh (critico: 2*kp_sh+2)
    input  wire signed [16-1:0] phase_off,      // fase del NCO en el flanco (1/2^16 ciclo)
    input  wire        [10-1:0] lat_comp,       // latencia a compensar, clk en formato 6.4
    input  wire        [15-1:0] lock_thr,       // |e| maximo para lock (1/2^16 ciclo)
    input  wire        [8-1:0]  blank,          // blanking de ref_in despues de cada cambio (clk; 0 = sin)
    output wire        [14-1:0] phase,          // acc[31:18]
    output wire        [32-1:0] acc_mon,        // acc completo (lock_in+pid_plus v2.1.0: fase del armonico en lia_ref.v)
    output wire        [32-1:0] ftw_mon,        // f = ftw*125e6/2^32
    output reg  signed [16-1:0] err_mon,        // e[31:16] del ultimo flanco (1/2^16 ciclo)
    output wire        [PW-1:0] period_mon,     // clk por periodo (ultimo flanco aceptado)
    output wire        [7-1:0]  status          // {n_reacq[2:0], state[1:0], ref_lost, locked}
);

    localparam [2-1:0] S_MEAS = 2'd0, S_DIV = 2'd1, S_ALIGN = 2'd2, S_TRACK = 2'd3;

    // ---------------------------------------------------------------- estado (FSM)
    reg  [48-1:0]  ftw_f;                       // ftw con 16 bits fraccionarios
    wire [32-1:0]  ftw = ftw_f[47:16];
    reg  [2-1:0]   state;
    reg  [3-1:0]   n_reacq;                     // re-adquisiciones por chequeo de frecuencia
    reg  [3-1:0]   badcnt;                      // flancos fbad seguidos en TRACK
    reg  [PW-1:0]  p_ref;                       // periodo de la adquisicion (clk)
    reg  [4-1:0]   acnt;                        // espera de ALIGN (8 clk)
    reg  [32-1:0]  acc_step;                    // paso del NCO en el clk v4 (ftw - pcorr)
    wire           trk = (state == S_TRACK);

    // ---------------------------------------------------------------- cables entre bloques
    wire [32-1:0]        acc;
    wire                 rise, rise_d, ref_lost, locked;
    wire                 meas_done, div_done, hold_v;
    wire [PW+4-1:0]      sum;
    wire [53-1:0]        quo;
    wire [32-1:0]        off_eff;
    wire                 v3, v4, lt, fbad;
    wire signed [32-1:0] e3, pcorr;
    wire signed [48-1:0] icorr;
    wire [48-1:0]        ftw_hold;

    // condiciones de la FSM
    wire act      = en & ~ref_lost;                             // FSM habilitada (si no: MEAS + holdover)
    wire trk_v3   = act & trk & v3;                             // flanco de TRACK listo para corregir
    wire good     = trk_v3 & ~fbad;                             // flanco bueno: P, I, lock, IIR
    wire reacq    = trk_v3 & fbad & (badcnt == 3'd7);           // 8 periodos malos: re-adquirir
    wire div_fin  = act & (state == S_DIV) & div_done;          // fin de la division
    wire align_ld = act & (state == S_ALIGN) & (acnt == 4'd0) & rise;   // alineacion de fase

    // ---------------------------------------------------------------- NCO
    // acc <= align_ld ? off_eff + ftw : acc + (v4 en TRACK ? acc_step : ftw)
    nco32 u_nco (
        .clk    (clk),
        .reset  (reset),
        .step   ((act & trk & v4) ? acc_step : ftw),
        .ld     (align_ld),
        .ld_val (off_eff + ftw),                                // fase = off_eff en este flanco
        .acc    (acc),
        .phase  (phase)
    );

    // ---------------------------------------------------------------- flanco, blanking, holdoff, periodo, ref_lost
    adpll_edge #(.PW(PW), .HMIN(8)) u_edge (
        .clk        (clk),
        .reset      (reset),
        .ref_in     (ref_in),
        .blank      (blank),
        .trk        (trk),
        .p_ref      (p_ref),
        .rise       (rise),
        .rise_d     (rise_d),
        .period_mon (period_mon),
        .ref_lost   (ref_lost)
    );

    // ---------------------------------------------------------------- medicion de 16 periodos (S_MEAS)
    adpll_meas #(.PW(PW)) u_meas (
        .clk        (clk),
        .reset      (reset),
        .clr        (~act | reacq),
        .act        (act & (state == S_MEAS)),
        .rise_d     (rise_d),
        .period_mon (period_mon),
        .done       (meas_done),
        .sum        (sum)
    );

    // ---------------------------------------------------------------- division 2^52 / suma (S_DIV)
    div_restoring #(.NW(53), .DW(PW+4), .CW(6)) u_div (
        .clk    (clk),
        .reset  (reset),
        .start  (act & (state == S_MEAS) & meas_done),
        .run    (act & (state == S_DIV)),
        .num_in ({1'b1, 52'd0}),                                // 2^52
        .den    (sum),
        .quo    (quo),
        .done   (div_done)
    );

    // ---------------------------------------------------------------- off_eff = phase_off + ftw*lat_comp
    adpll_offeff u_off (
        .clk       (clk),
        .ftw       (ftw),
        .lat_comp  (lat_comp),
        .phase_off (phase_off),
        .off_eff   (off_eff)
    );

    // ---------------------------------------------------------------- detector de fase + PI
    adpll_pd #(.PW(PW)) u_pd (
        .clk        (clk),
        .reset      (reset),
        .rise       (rise),
        .trk        (trk),
        .acc        (acc),
        .off_eff    (off_eff),
        .kp_sh      (kp_sh),
        .ki_sh      (ki_sh),
        .lock_thr   (lock_thr),
        .p_ref      (p_ref),
        .period_mon (period_mon),
        .v3         (v3),
        .v4         (v4),
        .e3         (e3),
        .pcorr      (pcorr),
        .icorr      (icorr),
        .lt         (lt),
        .fbad       (fbad)
    );

    // ---------------------------------------------------------------- lock detect
    adpll_lock #(.LN(64), .CW(7)) u_lock (
        .clk     (clk),
        .reset   (reset),
        .clr     (~act | (trk_v3 & fbad)),
        .clr_cnt (align_ld),
        .upd     (good),
        .in_thr  (lt),
        .locked  (locked)
    );

    // ---------------------------------------------------------------- holdover: IIR de la ftw_f de los flancos buenos
    adpll_hold #(.W(48), .HOLD_SH(HOLD_SH)) u_hold (
        .clk      (clk),
        .reset    (reset),
        .init     (div_fin),                                    // arranca en la ftw de la division
        .smp      (good),                                       // ftw_f antes de corregir con este flanco
        .x        (ftw_f),
        .ftw_hold (ftw_hold),
        .valid    (hold_v)
    );

    // ---------------------------------------------------------------- maquina de estados
    always @(posedge clk) begin
        if (reset) begin
            ftw_f    <= 48'd0;
            state    <= S_MEAS;
            n_reacq  <= 3'd0;
            p_ref    <= {PW{1'b0}};
            acnt     <= 4'd0;
            badcnt   <= 3'd0;
            acc_step <= 32'd0;
            err_mon  <= 16'sd0;
        end else if (!act) begin                                // en = 0 o ref_lost: MEAS + holdover
            if (hold_v)
                ftw_f <= ftw_hold;                              // holdover con el promedio IIR de la ftw
            state  <= S_MEAS;
            badcnt <= 3'd0;
        end else begin
            case (state)
            S_MEAS: begin                                       // 17 flancos -> 16 periodos (u_meas)
                if (meas_done)
                    state <= S_DIV;                             // u_div arranca en este clk
            end
            S_DIV: begin                                        // restoring: 1 bit por clk (u_div)
                if (div_done) begin
                    ftw_f <= quo[47:0];                         // 2^52/(16 P) = 2^48/P
                    p_ref <= sum[PW+3:4];                       // periodo medio
                    state <= S_ALIGN;
                    acnt  <= 4'd8;                              // espera a que off_eff use la ftw nueva
                end
            end
            S_ALIGN: begin
                if (acnt != 4'd0)
                    acnt <= acnt - 1'b1;
                else if (rise) begin                            // u_nco carga acc = off_eff + ftw
                    state  <= S_TRACK;
                    badcnt <= 3'd0;
                end
            end
            default: begin                                      // S_TRACK
                if (v3) begin
                    err_mon <= e3[31:16];
                    if (fbad) begin
                        // periodo fuera de +-1/8 de p_ref (rebote, rafaga al perder la referencia o salto
                        // grande): no se corrige P ni I y no cuenta para el lock
                        acc_step <= ftw;
                        if (badcnt == 3'd7) begin               // 8 periodos fuera de +-1/8: re-adquirir
                            state <= S_MEAS;
                            if (hold_v)
                                ftw_f <= ftw_hold;
                            if (n_reacq != 3'd7)
                                n_reacq <= n_reacq + 1'b1;
                        end
                        badcnt <= badcnt + 1'b1;
                    end else begin
                        acc_step <= ftw - pcorr;                // P: salto de fase
                        ftw_f    <= ftw_f - icorr;              // I: frecuencia
                        badcnt   <= 3'd0;
                    end
                end
            end
            endcase
        end
    end

    assign ftw_mon = ftw;
    assign acc_mon = acc;
    assign status  = {n_reacq, state, ref_lost, locked};

endmodule
