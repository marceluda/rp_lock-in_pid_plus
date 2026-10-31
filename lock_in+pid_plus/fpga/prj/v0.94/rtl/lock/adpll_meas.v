// -----------------------------------------------------------------------------
// adpll_meas
// Medicion del periodo de la referencia para la adquisicion del ADPLL (estado
// S_MEAS): suma NP = 16 periodos consecutivos, cada uno dentro de +-1/8 del
// anterior; si uno queda afuera, reinicia la cuenta. Extraido de adpll.v
// (2026-10-30) sin cambios funcionales.
//
//  - act = 1 (FSM en MEAS y habilitada): en cada rise_d (period_mon = periodo
//    que termino) cuenta un flanco. El primero (nmeas = 0) arranca la suma; a
//    partir del tercero se chequea period_mon contra la ventana
//    [prev - prev/8, prev + prev/8] del periodo anterior (si falla: nmeas = 1,
//    sum = 0). Con 17 flancos (16 periodos) done = 1 y sum = suma de los 16.
//  - clr: nmeas = 0, sum = 0 (salida de MEAS por en = 0, ref_lost o
//    re-adquisicion). Tiene prioridad sobre act.
//  - Con act = 0 y clr = 0 nmeas y sum se conservan (sum la usa el divisor
//    mientras la FSM esta en DIV; p_ref = sum/16).
//  - prev_lo/prev_hi se registran cada clk desde prev (ventana +-1/8).
//    Ojo (bug conocido, problema 23 de la bitacora): prev_hi tiene PW bits y
//    desborda con P > 8/9 * 2^PW (con PW = 24, f_ref < ~8,4 Hz no engancha).
//
//  reset: sincronico, activo en alto.
// -----------------------------------------------------------------------------
module adpll_meas #(
    parameter PW = 24                           // ancho del periodo (clk)
) (
    input  wire              clk,
    input  wire              reset,             // sincronico, activo en alto
    input  wire              clr,               // nmeas = 0, sum = 0
    input  wire              act,               // FSM en MEAS: cuenta los flancos
    input  wire              rise_d,            // flanco aceptado (period_mon ya actualizado)
    input  wire [PW-1:0]     period_mon,        // periodo que termino en el flanco
    output wire              done,              // 17 flancos = 16 periodos medidos
    output reg  [PW+4-1:0]   sum                // suma de los 16 periodos
);

    reg  [5-1:0]     nmeas;                     // flancos de la medicion (17 -> 16 periodos)
    reg  [PW-1:0]    prev, prev_lo, prev_hi;    // periodo anterior y ventana +-1/8

    assign done = (nmeas == 5'd17);

    always @(posedge clk) begin
        if (reset) begin
            nmeas    <= 5'd0;
            sum      <= {(PW+4){1'b0}};
            prev     <= {PW{1'b0}};
            prev_lo  <= {PW{1'b0}};
            prev_hi  <= {PW{1'b0}};
        end else begin
            prev_lo <= prev - {3'b000, prev[PW-1:3]};
            prev_hi <= prev + {3'b000, prev[PW-1:3]};
            if (clr) begin
                nmeas <= 5'd0;
                sum   <= {(PW+4){1'b0}};
            end else if (act && rise_d) begin
                if (nmeas == 5'd0) begin
                    nmeas <= 5'd1;
                    sum   <= {(PW+4){1'b0}};
                end else if ((nmeas != 5'd1) &&
                             ((period_mon < prev_lo) || (period_mon > prev_hi))) begin
                    nmeas <= 5'd1;                      // periodo inconsistente: reinicia
                    sum   <= {(PW+4){1'b0}};
                end else begin
                    sum   <= sum + {4'b0000, period_mon};
                    prev  <= period_mon;
                    nmeas <= nmeas + 1'b1;
                end
            end
        end
    end

endmodule
