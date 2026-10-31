// -----------------------------------------------------------------------------
// div_restoring
// Divisor entero sin signo por restas sucesivas (restoring), 1 bit de
// cociente por clk: quo = floor(num_in / den), NW bits, en NW clk.
// Extraido de adpll.v (2026-10-30, estado S_DIV) sin cambios funcionales; en el
// ADPLL: num_in = 2^52, den = suma de 16 periodos, quo[47:0] = 2^48/P = ftw_f.
//
//  - start: carga num = num_in, rem = 0, quo = 0, cnt = NW (empieza a dividir
//    en el clk siguiente). Tiene prioridad sobre run.
//  - run = 1 y cnt != 0: un paso por clk (rem = 2*rem + bit de num; si
//    rem >= den se resta y el bit del cociente es 1). run = 0 congela la
//    division (se retoma con run = 1 o se reinicia con start).
//  - done = (cnt == 0): quo valido (despues de NW pasos desde start). Tambien
//    vale 1 despues de reset.
//  - den debe quedar fijo durante la division. Con den = 0 el cociente sale
//    con todos los bits en 1.
//  - Parametros: NW = bits de num_in y quo; DW = bits de den y rem (rem < den);
//    CW = bits del contador (2^CW > NW).
//  reset: sincronico, activo en alto (todo a 0).
// -----------------------------------------------------------------------------
module div_restoring #(
    parameter NW = 53,                          // bits del dividendo y del cociente
    parameter DW = 28,                          // bits del divisor y del resto
    parameter CW = 6                            // bits del contador de pasos (2^CW > NW)
) (
    input  wire            clk,
    input  wire            reset,               // sincronico, activo en alto
    input  wire            start,               // carga y arranca
    input  wire            run,                 // habilita los pasos
    input  wire [NW-1:0]   num_in,              // dividendo (se carga con start)
    input  wire [DW-1:0]   den,                 // divisor (fijo durante la division)
    output reg  [NW-1:0]   quo,                 // cociente
    output wire            done                 // cnt == 0
);

    localparam [CW-1:0] NSTEP = NW;

    reg  [CW-1:0]  cnt;
    reg  [DW-1:0]  rem;
    reg  [NW-1:0]  num;
    wire [DW+1-1:0] rem_sh = {rem, num[NW-1]};
    wire [DW+2-1:0] rem_df = {1'b0, rem_sh} - {2'b00, den};

    assign done = (cnt == {CW{1'b0}});

    always @(posedge clk) begin
        if (reset) begin
            cnt <= {CW{1'b0}};
            rem <= {DW{1'b0}};
            num <= {NW{1'b0}};
            quo <= {NW{1'b0}};
        end else if (start) begin
            cnt <= NSTEP;
            rem <= {DW{1'b0}};
            num <= num_in;
            quo <= {NW{1'b0}};
        end else if (run && (cnt != {CW{1'b0}})) begin
            num <= {num[NW-2:0], 1'b0};
            if (!rem_df[DW+1]) begin
                rem <= rem_df[DW-1:0];
                quo <= {quo[NW-2:0], 1'b1};
            end else begin
                rem <= rem_sh[DW-1:0];
                quo <= {quo[NW-2:0], 1'b0};
            end
            cnt <= cnt - 1'b1;
        end
    end

endmodule
