// -----------------------------------------------------------------------------
// adpll_lock
// Detector de enganche del ADPLL: locked = 1 despues de LN flancos buenos
// seguidos con |e| < lock_thr; un flanco fuera del umbral (o uno con periodo
// malo) lo baja. Extraido de adpll.v (2026-10-30) sin cambios funcionales.
//
//  Entradas de control (prioridad en este orden):
//    clr     : lockcnt = 0, locked = 0 (salida de TRACK: en = 0 o ref_lost;
//              o flanco fbad en TRACK)
//    clr_cnt : lockcnt = 0, locked se conserva (alineacion de ALIGN -> TRACK)
//    upd     : un flanco bueno de TRACK; in_thr = |e| < lock_thr:
//              in_thr = 1 -> lockcnt++ (satura en LN), locked = (lockcnt >= LN-1)
//              in_thr = 0 -> lockcnt = 0, locked = 0
//  Parametros: LN (flancos seguidos, default 64), CW (bits de lockcnt, 2^CW > LN).
//  reset: sincronico, activo en alto.
// -----------------------------------------------------------------------------
module adpll_lock #(
    parameter LN = 64,                          // flancos seguidos con |e| < lock_thr
    parameter CW = 7                            // bits del contador (2^CW > LN)
) (
    input  wire   clk,
    input  wire   reset,                        // sincronico, activo en alto
    input  wire   clr,                          // lockcnt = 0, locked = 0
    input  wire   clr_cnt,                      // lockcnt = 0
    input  wire   upd,                          // flanco bueno
    input  wire   in_thr,                       // |e| < lock_thr en ese flanco
    output reg    locked
);

    localparam [CW-1:0] LN_W  = LN;
    localparam [CW-1:0] LN_W1 = LN - 1;

    reg  [CW-1:0] lockcnt;

    always @(posedge clk) begin
        if (reset) begin
            lockcnt <= {CW{1'b0}};
            locked  <= 1'b0;
        end else if (clr) begin
            lockcnt <= {CW{1'b0}};
            locked  <= 1'b0;
        end else if (clr_cnt) begin
            lockcnt <= {CW{1'b0}};
        end else if (upd) begin
            if (in_thr) begin
                if (lockcnt != LN_W)
                    lockcnt <= lockcnt + 1'b1;
                locked <= (lockcnt >= LN_W1);
            end else begin
                lockcnt <= {CW{1'b0}};
                locked  <= 1'b0;
            end
        end
    end

endmodule
