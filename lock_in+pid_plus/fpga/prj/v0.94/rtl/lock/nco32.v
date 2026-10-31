// -----------------------------------------------------------------------------
// nco32
// NCO (acumulador de fase) de 32 bits con carga sincronica.
//
//   acc <= reset ? 0 : ld ? ld_val : acc + step        (modulo 2^32)
//   phase = acc[31:18]                                 (14 bits, 0..2^14-1 = 0..2*pi)
//
//  - Con step = ftw constante: f = ftw * f_clk / 2^32. A 125 MHz la resolucion
//    es 0,0291 Hz y el rango 0 .. 62,5 MHz (ftw < 2^31). ftw = 34 -> 0,99 Hz.
//  - ld/ld_val cargan el acumulador (p. ej. la alineacion de fase del ADPLL);
//    la carga tiene prioridad sobre la suma. Para un NCO libre: ld = 0.
//  - step puede cambiar en cada clk (el ADPLL suma ftw - correccion de fase P
//    en un clk); el mux que elige step lo hace quien instancia.
//  - Latencia: phase sale directo del registro acc (0 clk desde acc). Un cambio
//    de step aparece en acc 1 clk despues.
//  - El mux de carga va DESPUES del sumador (acc + step se calcula siempre en
//    paralelo), asi un ld tardio (p. ej. el flanco de la referencia) solo
//    atraviesa el mux final.
//  - Sin en: avanza siempre (salvo reset).
//
//  Usos: DDS_lolo (NCO libre, step = ftw del usuario) y adpll (NCO del lazo).
//  reset: sincronico, activo en alto (acc = 0).
// -----------------------------------------------------------------------------
module nco32 (
    input  wire           clk,
    input  wire           reset,    // sincronico, activo en alto
    input  wire [32-1:0]  step,     // incremento de fase por clk (ftw)
    input  wire           ld,       // 1: acc <= ld_val (prioridad sobre la suma)
    input  wire [32-1:0]  ld_val,
    output reg  [32-1:0]  acc,      // fase completa (1/2^32 ciclo)
    output wire [14-1:0]  phase     // acc[31:18]
);

    always @(posedge clk) begin
        if (reset)
            acc <= 32'd0;
        else if (ld)
            acc <= ld_val;
        else
            acc <= acc + step;          // desborda modulo 2^32
    end

    assign phase = acc[31:18];

endmodule
