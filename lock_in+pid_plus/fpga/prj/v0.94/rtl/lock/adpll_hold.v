// -----------------------------------------------------------------------------
// adpll_hold
// Promedio IIR de primer orden de la frecuencia del ADPLL para el holdover:
//     havg += x - havg / 2^HOLD_SH        (havg = promedio * 2^HOLD_SH)
//     ftw_hold = havg >> HOLD_SH
// Constante de tiempo 2^HOLD_SH muestras (default 6: 64 flancos).
// Extraido de adpll.v (2026-10-30) sin cambios funcionales.
//
//  - init (pulso): en el clk siguiente havg = {x, 0} (el IIR arranca en la x
//    de ese clk: en el ADPLL, la ftw_f recien cargada por la division) y
//    valid = 1 (queda en 1 hasta reset).
//  - smp (pulso): muestra x (hsmp = x, antes de que el ADPLL la corrija);
//    pipeline hsmp -> hdel = hsmp - ftw_hold (t+1) -> havg += hdel (t+2).
//    Las muestras deben estar separadas >= 3 clk (en el ADPLL, flancos >= 16 clk).
//  - init tiene prioridad sobre la suma en havg.
//  reset: sincronico, activo en alto (todo a 0, valid = 0).
// -----------------------------------------------------------------------------
module adpll_hold #(
    parameter W       = 48,                     // ancho de x (ftw_f del ADPLL)
    parameter HOLD_SH = 6                       // constante del IIR: 2^HOLD_SH muestras
) (
    input  wire            clk,
    input  wire            reset,               // sincronico, activo en alto
    input  wire            init,                // arranca el IIR con x (clk siguiente)
    input  wire            smp,                 // muestra x
    input  wire [W-1:0]    x,                   // valor a promediar
    output wire [W-1:0]    ftw_hold,            // promedio
    output reg             valid                // hubo init desde el reset
);

    reg  [W+HOLD_SH-1:0]   havg;                // promedio * 2^HOLD_SH
    reg  [W-1:0]           hsmp;                // x de la muestra
    reg  signed [W+1-1:0]  hdel;                // hsmp - promedio
    reg                    hupd1, hupd2;
    reg                    hinit;

    assign ftw_hold = havg[W+HOLD_SH-1:HOLD_SH];

    always @(posedge clk) begin
        if (reset) begin
            havg  <= {(W+HOLD_SH){1'b0}};
            hsmp  <= {W{1'b0}};
            hdel  <= {(W+1){1'b0}};
            hupd1 <= 1'b0;
            hupd2 <= 1'b0;
            hinit <= 1'b0;
            valid <= 1'b0;
        end else begin
            hupd1 <= smp;
            hupd2 <= hupd1;
            if (smp)
                hsmp <= x;
            if (hupd1)
                hdel <= $signed({1'b0, hsmp}) - $signed({1'b0, ftw_hold});
            hinit <= init;
            if (hinit)
                havg <= {x, {HOLD_SH{1'b0}}};
            else if (hupd2)
                havg <= havg + {{(HOLD_SH-1){hdel[W]}}, hdel};
            if (init)
                valid <= 1'b1;
        end
    end

endmodule
