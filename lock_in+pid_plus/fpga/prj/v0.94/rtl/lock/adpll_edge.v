// -----------------------------------------------------------------------------
// adpll_edge
// Deteccion del flanco de subida de la referencia del ADPLL: blanking
// (anti-rebote sin latencia), holdoff, periodo entre flancos y ref_lost.
// Extraido de adpll.v (2026-10-30) sin cambios funcionales.
//
//  - ref_r <= ref_in (1 registro). ref_s = estado aceptado de la referencia.
//  - Blanking: un cambio de ref_r (subida o bajada) se acepta si bcnt = 0 y
//    carga bcnt = blank: durante blank clk se ignoran los cambios siguientes.
//    El primer cruce pasa sin demora (no agrega latencia). blank = 0: sin
//    blanking. Requiere blank < P/2 (duty 50 %).
//  - rise: subida aceptada = cambio aceptado a 1 y holdoff cumplido (hold_ok,
//    registrado: cnt >= hold_thr). hold_thr: con trk = 1, 3/8 de p_ref (fijo);
//    con trk = 0, max(period_mon/4, HMIN).
//  - period_mon: clk entre las dos ultimas subidas aceptadas (0 si la anterior
//    llego con ref_lost = 1: despues de una perdida el periodo no es valido).
//  - ref_lost: sin flanco en 2*P (P = p_ref con trk = 1; si no, period_mon,
//    si es != 0) o contador de periodo saturado (2^PW - 1 clk). Se borra con
//    la proxima subida aceptada. Arranca en 1 (reset).
//  - rise es combinacional (mismo clk que el cambio aceptado de ref_r);
//    rise_d = rise retrasado 1 clk (period_mon ya actualizado).
//
//  Parametros: PW (ancho del contador de periodo), HMIN (holdoff minimo con
//  trk = 0, clk). reset: sincronico, activo en alto.
// -----------------------------------------------------------------------------
module adpll_edge #(
    parameter PW   = 24,                        // contador de periodo (clk)
    parameter HMIN = 8                          // holdoff minimo fuera de TRACK (clk)
) (
    input  wire              clk,
    input  wire              reset,             // sincronico, activo en alto
    input  wire              ref_in,            // referencia binaria, sincronica a clk
    input  wire [8-1:0]      blank,             // blanking despues de cada cambio (clk; 0 = sin)
    input  wire              trk,               // 1: seguimiento (holdoff y ref_lost desde p_ref)
    input  wire [PW-1:0]     p_ref,             // periodo de referencia en seguimiento (clk)
    output wire              rise,              // subida aceptada (combinacional)
    output reg               rise_d,            // rise retrasado 1 clk
    output reg  [PW-1:0]     period_mon,        // clk entre subidas aceptadas
    output reg               ref_lost           // referencia perdida
);

    localparam [PW-1:0] HMIN_W = HMIN;

    reg            ref_r;
    reg            ref_s;                       // estado aceptado de ref (con blanking)
    reg  [8-1:0]   bcnt;                        // clk de blanking que faltan
    reg  [8-1:0]   blank_r;
    reg            hold_ok;
    reg  [PW-1:0]  cnt;                         // clk desde el ultimo flanco aceptado
    reg  [PW-1:0]  hold_thr;                    // trk: 3*p_ref/8; si no: max(P/4, HMIN)
    reg  [PW+1-1:0] lost_thr;                   // 2*P
    reg            lost_en;                     // hay un periodo valido para detectar la perdida
    wire [PW-1:0]  hold_pm = {2'b00, period_mon[PW-1:2]};
    wire           ref_chg = (ref_r != ref_s) && (bcnt == 8'd0);

    assign rise = ref_chg & ref_r & hold_ok;

    always @(posedge clk) begin
        if (reset) begin
            ref_r      <= 1'b0;
            ref_s      <= 1'b0;
            bcnt       <= 8'd0;
            blank_r    <= 8'd0;
            hold_ok    <= 1'b1;
            rise_d     <= 1'b0;
            cnt        <= {PW{1'b0}};
            hold_thr   <= {PW{1'b0}};
            lost_thr   <= {(PW+1){1'b0}};
            lost_en    <= 1'b0;
            period_mon <= {PW{1'b0}};
            ref_lost   <= 1'b1;
        end else begin
            ref_r    <= ref_in;
            blank_r  <= blank;
            rise_d   <= rise;
            // blanking: un cambio aceptado (subida o bajada, aunque el holdoff rechace la subida) congela ref_s
            if (ref_chg) begin
                ref_s <= ref_r;
                bcnt  <= blank_r;
            end else if (bcnt != 8'd0) begin
                bcnt  <= bcnt - 1'b1;
            end
            if (trk) begin
                hold_thr <= {2'b00, p_ref[PW-1:2]} + {3'b000, p_ref[PW-1:3]};
                lost_thr <= {p_ref, 1'b0};
                lost_en  <= 1'b1;
            end else begin
                hold_thr <= (hold_pm < HMIN_W) ? HMIN_W : hold_pm;
                lost_thr <= {period_mon, 1'b0};
                lost_en  <= (period_mon != {PW{1'b0}});
            end
            hold_ok  <= (cnt >= hold_thr);
            if (rise) begin
                // despues de una perdida el periodo no es valido: 0 = sin holdoff ni ref_lost
                period_mon <= ref_lost ? {PW{1'b0}} : cnt + 1'b1;
                cnt        <= {PW{1'b0}};
                ref_lost   <= 1'b0;
            end else begin
                if (cnt != {PW{1'b1}})
                    cnt <= cnt + 1'b1;
                if ((lost_en && ({1'b0, cnt} > lost_thr)) || (cnt == {PW{1'b1}}))
                    ref_lost <= 1'b1;           // sin flanco en 2 periodos, o en 2^PW-1 clk sin periodo medido
            end
        end
    end

endmodule
