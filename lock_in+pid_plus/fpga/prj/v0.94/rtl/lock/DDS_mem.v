// -----------------------------------------------------------------------------
// DDS_mem
// Memoria de coseno por cuadrantes + maquina de estados + interpolacion lineal.
//
//  - ROM de 64 valores de 14 bits: mem[k] = round(8191*cos(k*(pi/2)/64)), k=0..63
//    (coseno entre 0 y pi/2, sin incluir el extremo pi/2 donde vale 0).
//  - La fase con offset, phase_sum = phase + phase_off (14 bits), se separa en:
//        phase8 = phase_sum[13:6] -> [13:12] cuadrante, [11:6] indice en el cuadrante
//        phase6 = phase_sum[5:0]  -> fraccion para la interpolacion (0..63)
//  - out_now  = coseno(phase8)       (lookup por cuadrantes)
//    out_next = coseno(phase8 + 1)   (mismo algoritmo; phase8 desborda 255 -> 0,
//                                     o sea 2*pi -> 0, que es coherente)
//  - out = out_now + (out_next - out_now) * phase6 / 64
//    La division por 64 es un desplazamiento aritmetico de 6 bits.
//  - Salida en complemento a 2 (14 bits con signo), rango +-8191.
//  - phase_off (14 bits): offset de fase que se suma (modulo 2^14) a phase antes
//    de la ROM: out = cos(2*pi*(phase + phase_off)/2^14). phase_off se registra
//    adentro (off_r, y off_r + 64 para phase8+1, que sale de una segunda suma en
//    paralelo en vez de un +1 en serie); la suma queda antes de la etapa 1, que
//    es corta. Un cambio de phase_off aparece en out 1 ciclo habilitado mas
//    tarde que un cambio de phase. La latencia phase -> out no cambia (4).
//  - sq_ref = 1 si out >= 0, 0 si out < 0 (~out[13]): cuadrada de referencia
//    alineada con out (mismo ciclo). Con out = 0, sq_ref = 1.
//    (No se llama ref porque es palabra clave de SystemVerilog.)
//
//  Estado (cuadrante) | coseno         | salida
//      Q0 (00)        |  cos(x)        |  mem[addr]
//      Q1 (01)        | -cos(pi - x)   | -mem[64-addr]
//      Q2 (10)        | -cos(x - pi)   | -mem[addr]
//      Q3 (11)        |  cos(2pi - x)  |  mem[64-addr]
//  mem[64] se toma como 0 (cos(pi/2)).
//
//  Latencia: 4 ciclos de clk con en=1.
//    ciclo 1: las FSM (now y next) capturan cuadrante e indice; se guarda phase6
//    ciclo 2: se arma addr segun el estado y se lee la memoria (now y next)
//    ciclo 3: se aplica el signo -> out_now, out_next
//    ciclo 4: interpolacion lineal -> out
//
//  Timing (2026-10-29 20:30, opcion A): la suma final de la interpolacion va
//  en el post-sumador del DSP48 y el registro de salida (p_r) es su PREG:
//    p = (out_now <<< 6) + (out_next - out_now) * frac3 ;  out = p >>> 6
//  bit-exacto con out_now + (((out_next - out_now) * frac3) >>> 6) y misma
//  latencia (4).
// -----------------------------------------------------------------------------
module DDS_mem (
    input  wire               clk,
    input  wire               reset,   // sincronico, activo en alto
    input  wire               en,
    input  wire        [14-1:0] phase,
    input  wire        [14-1:0] phase_off, // offset de fase, se suma modulo 2^14
    output wire signed [14-1:0] out,
    output wire                 sq_ref     // 1: out >= 0, 0: out < 0
);

    localparam [2-1:0] Q0 = 2'd0, Q1 = 2'd1, Q2 = 2'd2, Q3 = 2'd3;

    // Offset de fase registrado: off_r = phase_off, off64_r = phase_off + 64
    // (phase8 + 1 sale de una segunda suma en paralelo, sin carry en serie)
    reg  [14-1:0] off_r, off64_r;

    // Separacion de la fase (con offset, modulo 2^14)
    wire [14-1:0] phase_sum  = phase + off_r;      // fase con offset
    wire [14-1:0] phase_sum1 = phase + off64_r;    // = phase_sum + 64
    wire [8-1:0] phase8      = phase_sum[13:6];
    wire [6-1:0] phase6      = phase_sum[5:0];
    wire [8-1:0] phase8_next = phase_sum1[13:6];  // = phase8 + 1, desborda 255 -> 0

    // Etapa 1: estado (cuadrante) e indice, para "now" y "next"
    reg [2-1:0]  state_now,  state_next;
    reg [6-1:0]  idx_now,    idx_next;
    reg [6-1:0]  frac1;

    // Etapa 2: lectura de memoria
    reg [14-1:0] data_now,   data_next;
    reg        neg_now,    neg_next;
    reg [6-1:0]  frac2;

    // Etapa 3: valores con signo
    reg signed [14-1:0] out_now, out_next;
    reg [6-1:0]  frac3;

    // ROM 64 x 14 (a = 64 devuelve 0)
    function [14-1:0] DDS_rom;
        input [7-1:0] a;
        begin
            case (a)
                7'd0: DDS_rom = 14'd8191;
                7'd1: DDS_rom = 14'd8189;
                7'd2: DDS_rom = 14'd8181;
                7'd3: DDS_rom = 14'd8169;
                7'd4: DDS_rom = 14'd8152;
                7'd5: DDS_rom = 14'd8129;
                7'd6: DDS_rom = 14'd8102;
                7'd7: DDS_rom = 14'd8070;
                7'd8: DDS_rom = 14'd8034;
                7'd9: DDS_rom = 14'd7992;
                7'd10: DDS_rom = 14'd7946;
                7'd11: DDS_rom = 14'd7894;
                7'd12: DDS_rom = 14'd7838;
                7'd13: DDS_rom = 14'd7778;
                7'd14: DDS_rom = 14'd7712;
                7'd15: DDS_rom = 14'd7642;
                7'd16: DDS_rom = 14'd7567;
                7'd17: DDS_rom = 14'd7488;
                7'd18: DDS_rom = 14'd7405;
                7'd19: DDS_rom = 14'd7316;
                7'd20: DDS_rom = 14'd7224;
                7'd21: DDS_rom = 14'd7127;
                7'd22: DDS_rom = 14'd7026;
                7'd23: DDS_rom = 14'd6920;
                7'd24: DDS_rom = 14'd6811;
                7'd25: DDS_rom = 14'd6697;
                7'd26: DDS_rom = 14'd6579;
                7'd27: DDS_rom = 14'd6457;
                7'd28: DDS_rom = 14'd6332;
                7'd29: DDS_rom = 14'd6202;
                7'd30: DDS_rom = 14'd6069;
                7'd31: DDS_rom = 14'd5932;
                7'd32: DDS_rom = 14'd5792;
                7'd33: DDS_rom = 14'd5648;
                7'd34: DDS_rom = 14'd5501;
                7'd35: DDS_rom = 14'd5350;
                7'd36: DDS_rom = 14'd5196;
                7'd37: DDS_rom = 14'd5039;
                7'd38: DDS_rom = 14'd4879;
                7'd39: DDS_rom = 14'd4716;
                7'd40: DDS_rom = 14'd4551;
                7'd41: DDS_rom = 14'd4382;
                7'd42: DDS_rom = 14'd4211;
                7'd43: DDS_rom = 14'd4037;
                7'd44: DDS_rom = 14'd3861;
                7'd45: DDS_rom = 14'd3683;
                7'd46: DDS_rom = 14'd3502;
                7'd47: DDS_rom = 14'd3319;
                7'd48: DDS_rom = 14'd3135;
                7'd49: DDS_rom = 14'd2948;
                7'd50: DDS_rom = 14'd2759;
                7'd51: DDS_rom = 14'd2569;
                7'd52: DDS_rom = 14'd2378;
                7'd53: DDS_rom = 14'd2185;
                7'd54: DDS_rom = 14'd1990;
                7'd55: DDS_rom = 14'd1795;
                7'd56: DDS_rom = 14'd1598;
                7'd57: DDS_rom = 14'd1400;
                7'd58: DDS_rom = 14'd1202;
                7'd59: DDS_rom = 14'd1003;
                7'd60: DDS_rom = 14'd803;
                7'd61: DDS_rom = 14'd603;
                7'd62: DDS_rom = 14'd402;
                7'd63: DDS_rom = 14'd201;
                default: DDS_rom = 14'd0;   // a = 64 -> cos(pi/2) = 0
            endcase
        end
    endfunction

    // Decodificacion por estado: devuelve {neg, addr[6:0]}
    function [8-1:0] decode;
        input [2-1:0] st;
        input [6-1:0] ix;
        begin
            case (st)
                Q0:      decode = {1'b0, {1'b0, ix}};
                Q1:      decode = {1'b1, 7'd64 - {1'b0, ix}};
                Q2:      decode = {1'b1, {1'b0, ix}};
                Q3:      decode = {1'b0, 7'd64 - {1'b0, ix}};
                default: decode = 8'd0;
            endcase
        end
    endfunction

    wire [8-1:0] dec_now  = decode(state_now,  idx_now);
    wire [8-1:0] dec_next = decode(state_next, idx_next);

    // Interpolacion: out_now + ((out_next - out_now) * frac) >>> 6, con la suma
    // final en el DSP: p = (out_now <<< 6) + (out_next - out_now) * frac3,
    // out = p >>> 6 (|p| < 2^21).
    wire signed [22-1:0] diff   = out_next - out_now;
    wire signed [22-1:0] base   = {{2{out_now[13]}}, out_now, 6'd0};   // out_now <<< 6
    wire signed [22-1:0] p_c    = base + diff * $signed({16'd0, frac3});
    reg  signed [22-1:0] p_r;                                          // PREG

    always @(posedge clk) begin
        if (reset) begin
            state_now  <= Q0;  state_next <= Q0;
            idx_now    <= 6'd0; idx_next  <= 6'd0;
            frac1      <= 6'd0;
            data_now   <= 14'd0; data_next <= 14'd0;
            neg_now    <= 1'b0;  neg_next  <= 1'b0;
            frac2      <= 6'd0;
            out_now    <= 14'sd0; out_next <= 14'sd0;
            frac3      <= 6'd0;
            p_r        <= 22'sd0;
            off_r      <= 14'd0;
            off64_r    <= 14'd64;
        end else if (en) begin
            // offset de fase (entra en la suma del ciclo siguiente)
            off_r      <= phase_off;
            off64_r    <= phase_off + 14'd64;
            // etapa 1: cuadrante e indice de phase8 y phase8+1
            state_now  <= phase8[7:6];
            idx_now    <= phase8[5:0];
            state_next <= phase8_next[7:6];
            idx_next   <= phase8_next[5:0];
            frac1      <= phase6;
            // etapa 2: lectura de memoria
            data_now   <= DDS_rom(dec_now[6:0]);
            neg_now    <= dec_now[7];
            data_next  <= DDS_rom(dec_next[6:0]);
            neg_next   <= dec_next[7];
            frac2      <= frac1;
            // etapa 3: signo
            out_now    <= neg_now  ? -$signed(data_now)  : $signed(data_now);
            out_next   <= neg_next ? -$signed(data_next) : $signed(data_next);
            frac3      <= frac2;
            // etapa 4: interpolacion lineal (suma final en el DSP)
            p_r        <= p_c;
        end
    end

    assign out = p_r[19:6];                // /64 (|out| <= 8191)

    // Cuadrada de referencia: signo de out (1 si out >= 0), alineada con out
    assign sq_ref = ~out[13];

endmodule
