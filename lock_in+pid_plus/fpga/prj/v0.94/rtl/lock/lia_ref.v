`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// lia_ref (lock_in+pid_plus v0.9.0, 2026-10-30; v2.0.0 2026-10-31: output reference follows the external one;
//          v2.1.0 2026-11-12: demodulation on a harmonic (N+1)f, one oscillator selection (loc_ext))
//
// Reference generator of the lock-in. Replaces gen_mod_h.v of lock_in+pid_harmonic
// (table of 2520 values with a period set in clock ticks, plus the 1f/2f/3f harmonics).
// Uses the DDS of pruebas/DDS (nco32, DDS_mem, adpll; App DDS 0.1.0-6, tested on RP2).
//
//  (a) Output reference: two DDS_mem: cos_ref = cos(phi), sin_ref = sin(phi). In lock.v cos_ref goes to the
//      outputs through mod_out1 (out1) and (v2.1.0) also through mod_out2 (out2; it was sin_ref up to 2.0.3).
//      phi = phase of the NCO of 32 bits (u_nco_ref, f = ftw*125e6/2^32, 0.0291 Hz steps) with the internal
//      reference (ref_sw = 0), or (v2.0.0) the phase of the ADPLL locked to the external reference
//      (ref_sw != 0), only after its FIRST lock (loc_ext): until then everything runs on the internal DDS
//      (no DC step on the outputs, and the modulation keeps going out: a loop through the system can give
//      the reference). After the lock the modulation added to out1/out2 is the external reference
//      regenerated, with a fixed phase to it (pll_phase_off / pll_lat_comp; NOT lia_phase, which moves only
//      x_ref/y_ref). Without the external reference (NO REF / re-acquisition) it is what the ADPLL NCO does:
//      it keeps running at the holdover frequency (IIR of the ftw of the last locked edges); at the next
//      acquisition (ALIGN) its phase jumps once to the new reference.
//      v2.1.0: the option out_follow (register ref_out_ext, 0x1D0, 2.0.0-rc3) was removed: the output and the
//      local oscillators always follow the same phase (as out_follow = 1). 0x1D0 is a reserved hole now.
//  (b) Local oscillator in phase:   x_ref = cos((N+1)*phi - N*po + lia_phase)   -> demodulation of X
//  (c) Local oscillator quadrature: y_ref = sin((N+1)*phi - N*po + lia_phase)   -> demodulation of Y
//      po = pll_phase_off with the ADPLL (loc_ext = 1, v2.1.0-rc2: the harmonic has the same phase as the
//      fundamental at the edge of the reference, for any N), 0 with the internal reference.
//      (v2.1.0) N = harm (0..31): x_ref/y_ref oscillate at (N+1) times the frequency of cos_ref/sin_ref.
//      lia_phase is the phase of the demodulation on the harmonic (added after the multiplication).
//      With N = 0 and lia_phase = 0, x_ref = cos_ref and y_ref = sin_ref (same samples), with any reference.
//      The multiplication is done on the full 32-bit phase (acc of the NCO / of the ADPLL, 1/2^32 cycle),
//      modulo 2^32, and only then truncated to the 14 bits of DDS_mem: (N+1)*phi keeps 32 bits of
//      resolution (truncating phi to 14 bits first would give phase steps of (N+1)/16384 cycle).
//
//  Amplitude: DDS_mem gives +-8191; the references are DDS_mem >>> 1 (+-4095), the amplitude of the
//  tables of gen_mod_h.v (4094), so that the modulation amplitude (mod_out1/2) and the scale of X, Y
//  are the ones of lock_in+pid_harmonic.
//
//  External reference -> binary ref_bin (3 clocks from in1/in2 or from the pin, same latency):
//    pin:     2-FF synchronizer of DIO0_P (external_trigger of lock.v, asynchronous) + 1 register
//    in1/in2: register of the input + comparator with hysteresis (as dummy.v of rp_DDS): goes up
//             when x >= 0 and down when x < -ref_hyst (ref_hyst = 0: sign bit) + 1 register
//  The ADPLL (adpll.v) uses only the rising edges of ref_bin. It runs (en) only with ref_sw != 0;
//  with ref_sw = 0 it stays in MEAS (holdover). Reset: rst | pll_reset | change of ref_sw.
//
//  ref_trig: one clock pulse when the phase of the FUNDAMENTAL wraps (start of a period of cos_ref, before
//  lia_phase, not of the harmonic); it replaces harmonic_trig of gen_mod_h.v (Ext Trig "reference period", bit 3).
//
//  Latencies: 32-bit phase (acc) -> DDS_mem out: 2 + 4 = 6 clk (v2.1.0; 4 up to 2.0.3). The 2 new clocks are
//  the pipeline of the multiplication by N+1 (x_ref/y_ref); the phase of cos_ref/sin_ref and ref_trig is
//  delayed by the same 2 registers, so all of them keep their relative timing (N = 0: same samples).
//  With the external reference, pll_lat_comp = 184 (11.5 clk, 4 bits fractional; 152 = 9.5 clk up to 2.0.3) =
//  3 (ref_bin) + 1 (ref_r of the ADPLL) + 0.5 (quantization) + 2 (multiplication, v2.1.0) + 4 (DDS_mem) + 1
//  (register of the references before the multipliers of lock.v) leaves x_ref at the multipliers in phase
//  with IN1 when pll_phase_off = -16384 (-90 deg: x_ref = cos crosses zero going up at the rising edge, so
//  x_ref follows a sine on IN1). With N > 0 (v2.1.0-rc2) the -N*pll_phase_off term keeps the phase of x_ref at the
//  edge equal to pll_phase_off: x_ref follows sin((N+1)*theta) if the reference is sin(theta).
//////////////////////////////////////////////////////////////////////////////////

module lia_ref (
    input  wire                 clk,
    input  wire                 rst,            // synchronous, active high
    // signals
    input  wire signed [14-1:0] in1,
    input  wire signed [14-1:0] in2,
    input  wire                 ext_pin,        // DIO0_P (asynchronous)
    // configuration
    input  wire        [32-1:0] ftw,            // output reference: f = ftw*125e6/2^32
    input  wire        [14-1:0] lia_phase,      // phase of x_ref/y_ref (16384 = 360 deg)
    input  wire        [ 2-1:0] ref_sw,         // 0 internal, 1 DIO0_P, 2 IN1, 3 IN2
    input  wire        [13-1:0] ref_hyst,       // hysteresis of the comparator (ADC counts)
    input  wire                 pll_reset,
    input  wire        [ 5-1:0] harm,           // v2.1.0: N, x_ref/y_ref at (N+1) times the reference frequency
    input  wire        [ 5-1:0] pll_kp_sh,
    input  wire        [ 5-1:0] pll_ki_sh,
    input  wire signed [16-1:0] pll_phase_off,  // 1/2^16 cycle
    input  wire        [10-1:0] pll_lat_comp,   // clk, 4 fractional bits
    input  wire        [15-1:0] pll_lock_thr,   // 1/2^16 cycle
    input  wire        [ 8-1:0] pll_blank,      // clk
    // references (+-4095)
    output wire signed [14-1:0] cos_ref,
    output wire signed [14-1:0] sin_ref,
    output wire signed [14-1:0] x_ref,
    output wire signed [14-1:0] y_ref,
    output reg                  ref_bin = 1'b0, // binary external reference (input of the ADPLL)
    output reg                  ref_trig = 1'b0,
    // ADPLL monitor
    output wire        [32-1:0] pll_ftw,
    output wire signed [16-1:0] pll_err,
    output wire        [24-1:0] pll_period,
    output wire        [ 9-1:0] pll_status      // {loc_ext, loc_ext, n_reacq[2:0], state[1:0], ref_lost, locked} (v2.1.0: bit 7 = bit 8)
);

    // External reference -> binary ----------------------------------------------------------
    (* ASYNC_REG = "TRUE" *) reg pin_m = 1'b0, pin_s = 1'b0;
    reg  signed [14-1:0] ext_sig = 14'sd0 ;
    reg  signed [14-1:0] ext_nh  = 14'sd0 ;  // -ref_hyst
    reg                  cmp     = 1'b0 ;
    reg                  pin_d   = 1'b0 ;

    always @(posedge clk) begin
        pin_m  <= ext_pin ;
        pin_s  <= pin_m ;
        ext_nh <= -$signed({1'b0, ref_hyst}) ;
        if (rst) begin
            ext_sig <= 14'sd0 ;
            cmp     <= 1'b0 ;
            pin_d   <= 1'b0 ;
            ref_bin <= 1'b0 ;
        end else begin
            ext_sig <= ref_sw[0] ? in2 : in1 ;     // used with ref_sw = 2 (in1) / 3 (in2)
            if (ext_sig >= 14'sd0)        cmp <= 1'b1 ;
            else if (ext_sig < ext_nh)    cmp <= 1'b0 ;
            pin_d   <= pin_s ;
            case (ref_sw)
                2'd1:    ref_bin <= pin_d ;
                2'd2,
                2'd3:    ref_bin <= cmp ;
                default: ref_bin <= 1'b0 ;
            endcase
        end
    end

    // Internal NCO --------------------------------------------------------------------------
    wire [32-1:0] ref_acc ;                   // full phase, 1/2^32 cycle (v2.1.0: acc; was phase = acc[31:18])
    nco32 u_nco_ref (
        .clk    ( clk       ),
        .reset  ( rst       ),
        .step   ( ftw       ),
        .ld     ( 1'b0      ),
        .ld_val ( 32'd0     ),
        .acc    ( ref_acc   ),
        .phase  (           )
    );

    // ADPLL ---------------------------------------------------------------------------------
    wire          ext = |ref_sw ;
    wire [32-1:0] pll_acc ;                   // v2.1.0: full phase of the ADPLL NCO (acc_mon, its phase = acc[31:18])
    wire [ 7-1:0] pll_st ;                    // status of adpll.v: {n_reacq[2:0], state[1:0], ref_lost, locked}

    // loc_ext = the phase of the ADPLL drives the oscillators: the output reference cos_ref/sin_ref (out1/out2) AND
    // x_ref/y_ref. v2.1.0: one signal (2.0.0-rc3 .. 2.0.3 had loc_ext for x_ref/y_ref and out_ext = loc_ext &
    // out_follow for the output; now it is as out_follow = 1 always).
    // v2.0.0-rc2: 0 until the first lock (pll_st[0] = locked) after selecting an external reference: before that the
    // ADPLL NCO is not running at the reference (in MEAS its ftw is 0 -> cos_ref stuck at +4095: a DC step of
    // mod_out/2 on out1, and on a loop through the system no modulation -> no reference -> no lock). With
    // loc_ext = 0 everything runs on the internal DDS, exactly as ref_sw = 0. Back to 0 with rst, pll_reset,
    // ref_sw = 0 or any change of ref_sw (a new source locks again). After the first lock it stays 1 through
    // NO REF / re-acquisition (holdover frequency of the ADPLL, phase jump at the next ALIGN).
    reg           loc_ext  = 1'b0 ;
    reg  [ 2-1:0] ref_sw_d = 2'd0 ;
    // 2.0.0-rc4 (bug 7 of the board test of rc3): a change of the source also RESETS the ADPLL (1 clk). Before, only
    // loc_ext was cleared, and the next clock it was set again by the lock of the previous source (pll_st[0] still 1),
    // with n_reacq kept: the oscillators stayed on the old holdover frequency. Now, after any change of ref_sw,
    // everything runs on the internal DDS until a NEW lock of the new source, with n_reacq = 0 (the reset of
    // adpll.v clears acc, ftw, the FSM (MEAS), locked and n_reacq; the holdover of the old source is lost).
    wire          sw_chg   = (ref_sw != ref_sw_d) ;
    always @(posedge clk) begin
        ref_sw_d <= ref_sw ;
        if (rst | pll_reset | ~ext | sw_chg)
            loc_ext <= 1'b0 ;
        else if (pll_st[0])
            loc_ext <= 1'b1 ;
    end

    adpll #(.PW(24)) u_pll (
        .clk        ( clk              ),
        .reset      ( rst | pll_reset | sw_chg ),
        .en         ( ext              ),
        .ref_in     ( ref_bin          ),
        .kp_sh      ( pll_kp_sh        ),
        .ki_sh      ( pll_ki_sh        ),
        .phase_off  ( pll_phase_off    ),
        .lat_comp   ( pll_lat_comp     ),
        .lock_thr   ( pll_lock_thr     ),
        .blank      ( pll_blank        ),
        .phase      (                  ),
        .acc_mon    ( pll_acc          ),
        .ftw_mon    ( pll_ftw          ),
        .err_mon    ( pll_err          ),
        .period_mon ( pll_period       ),
        .status     ( pll_st           )
    );
    // v2.1.0: bit 7 (out_ext up to 2.0.3: out1/out2 on the ADPLL) = bit 8 (loc_ext): the output and the local
    // oscillators follow the same phase now. Locked: 397 (as 2.0.3 with "Output follows").
    assign pll_status = {loc_ext, loc_ext, pll_st} ;

    // Phase of the oscillators (32 bits): the ADPLL once it has locked (loc_ext), the internal NCO otherwise
    wire [32-1:0] loc_acc = loc_ext ? pll_acc : ref_acc ;

    // v2.1.0: harmonic of the demodulation -----------------------------------------------------------
    // hrm_acc = (N+1) * loc_acc - (loc_ext ? N * PO : 0)  (mod 2^32), 2 clocks later; PO = {pll_phase_off, 16'h0}.
    // Shift-and-add of the 6 bits of m = N+1 (1..32):
    //   clk 1: pp01 = m0*acc + m1*(acc<<1), pp23 = m2*(acc<<2) + m3*(acc<<3),
    //          pp45 = (m5 ? acc<<5 : m4 ? acc<<4 : 0) + (loc_ext ? ncorr : 0)   (m4 and m5 are never both 1)
    //   clk 2: sum of the three
    // v2.1.0-rc2: compensation of pll_phase_off on the harmonic (ncorr = -N*PO). With the ADPLL locked, adpll.v makes
    // acc = off_eff = PO + ftw*lat_comp at the detected edge, i.e. the phase of the references at the rising edge of
    // the reference (after the latencies compensated by lat_comp) is PO. Multiplied by N+1 it would be (N+1)*PO: the
    // -N*PO term leaves the harmonic at PO too, whatever N (pll_phase_off -90 deg: x_ref = cos crosses zero going up at
    // the edge, so with N = 0 x_ref follows sin(theta) on the reference and with N it follows sin((N+1)*theta)).
    // lat_comp is NOT compensated: it is a delay in time, its phase scales with N+1 as the one of the signal.
    // With the internal reference (loc_ext = 0) no correction. N = 0: ncorr = 0 -> hrm_acc = loc_acc exactly.
    // ncorr only depends on registers (harm, pll_phase_off): computed in its own registered pipeline (2 clk), not
    // in the path of the phase; after a change of N or pll_phase_off it settles in 3 clocks.
    // The fundamental (cos_ref/sin_ref, ref_trig) is delayed by the same 2 clocks (fnd_d2): with N = 0,
    // hrm_acc[31:18] == fnd_d2 on every clock -> x_ref == cos_ref, y_ref == sin_ref (lia_phase = 0).
    reg  [ 6-1:0] m      = 6'd1 ;
    reg  [16-1:0] npo    = 16'd0 ;                // (N * pll_phase_off) mod 2^16
    reg  [32-1:0] ncorr  = 32'd0 ;                // -N*PO mod 2^32 = {-npo, 16'h0}
    reg  [32-1:0] pp01   = 32'd0, pp23 = 32'd0, pp45 = 32'd0 ;
    reg  [32-1:0] hrm_acc = 32'd0 ;
    reg  [14-1:0] fnd_d1 = 14'd0, fnd_d2 = 14'd0 ;
    wire [32-1:0] sh45   = m[5] ? {loc_acc[26:0], 5'b0} : (m[4] ? {loc_acc[27:0], 4'b0} : 32'd0) ;
    always @(posedge clk) begin
        m       <= {1'b0, harm} + 6'd1 ;
        npo     <= harm * pll_phase_off ;          // low 16 bits (the high ones are whole cycles)
        ncorr   <= {16'd0 - npo, 16'h0000} ;
        pp01    <= (m[0] ? loc_acc       : 32'd0) + (m[1] ? {loc_acc[30:0], 1'b0} : 32'd0) ;
        pp23    <= (m[2] ? {loc_acc[29:0], 2'b0} : 32'd0) + (m[3] ? {loc_acc[28:0], 3'b0} : 32'd0) ;
        pp45    <= sh45 + (loc_ext ? ncorr : 32'd0) ;
        hrm_acc <= pp01 + pp23 + pp45 ;
        fnd_d1  <= loc_acc[31:18] ;
        fnd_d2  <= fnd_d1 ;
    end
    wire [14-1:0] fnd_phase = fnd_d2 ;          // fundamental (cos_ref / sin_ref)
    wire [14-1:0] hrm_phase = hrm_acc[31:18] ;  // harmonic (x_ref / y_ref), truncated after the multiplication

    // start of a period of the fundamental (phase wraps: msb 1 -> 0); same timing to cos_ref as up to 2.0.3
    reg loc_msb = 1'b0 ;
    always @(posedge clk) begin
        loc_msb  <= fnd_phase[13] ;
        ref_trig <= loc_msb & ~fnd_phase[13] ;
    end

    // DDS memories (latency 4) ------------------------------------------------------------------
    wire signed [14-1:0] cos_w, sin_w, x_w, y_w ;
    wire [14-1:0] lia_phase_q = lia_phase + 14'd12288 ;   // -4096 mod 2^14: sin = cos(x - pi/2)

    DDS_mem u_mem_cos (.clk(clk), .reset(rst), .en(1'b1), .phase(fnd_phase), .phase_off(14'd0      ), .out(cos_w), .sq_ref());
    DDS_mem u_mem_sin (.clk(clk), .reset(rst), .en(1'b1), .phase(fnd_phase), .phase_off(14'd12288  ), .out(sin_w), .sq_ref());
    DDS_mem u_mem_x   (.clk(clk), .reset(rst), .en(1'b1), .phase(hrm_phase), .phase_off(lia_phase  ), .out(x_w  ), .sq_ref());
    DDS_mem u_mem_y   (.clk(clk), .reset(rst), .en(1'b1), .phase(hrm_phase), .phase_off(lia_phase_q), .out(y_w  ), .sq_ref());

    // +-8191 -> +-4095 (amplitude of the tables of gen_mod_h.v)
    assign cos_ref = cos_w >>> 1 ;
    assign sin_ref = sin_w >>> 1 ;
    assign x_ref   = x_w   >>> 1 ;
    assign y_ref   = y_w   >>> 1 ;

endmodule
