// -----------------------------------------------------------------------------
// adpll_offeff
// Fase esperada del NCO en el flanco de la referencia, con compensacion de
// latencia:  off_eff = {phase_off, 16'h0} + (ftw * lat_comp) >> 4   (mod 2^32)
// ftw * lat_comp = cuanto avanza la fase en lat_comp clk (formato 6.4), asi
// una latencia fija se compensa a cualquier frecuencia. Extraido de adpll.v
// (2026-10-30) sin cambios funcionales.
//
//  - Pipeline de 4 registros (ftw_r/lat_r -> prod -> prod_r -> off_eff):
//    un cambio de ftw llega a off_eff 4 clk despues. Producto 32 x 10 en DSP.
//  - Sin reset (los registros se llenan en 4 clk).
// -----------------------------------------------------------------------------
module adpll_offeff (
    input  wire                 clk,
    input  wire        [32-1:0] ftw,            // f = ftw * f_clk / 2^32
    input  wire        [10-1:0] lat_comp,       // latencia a compensar, clk (6.4)
    input  wire signed [16-1:0] phase_off,      // 1/2^16 ciclo
    output reg         [32-1:0] off_eff         // 1/2^32 ciclo
);

    reg  [32-1:0]  ftw_r;
    reg  [10-1:0]  lat_r;
    reg  [42-1:0]  prod, prod_r;

    always @(posedge clk) begin
        ftw_r   <= ftw;
        lat_r   <= lat_comp;
        prod    <= ftw_r * lat_r;               // 32 x 10
        prod_r  <= prod;
        off_eff <= {phase_off, 16'h0000} + prod_r[35:4];   // /16 (4 bits fraccionarios), mod 2^32
    end

endmodule
