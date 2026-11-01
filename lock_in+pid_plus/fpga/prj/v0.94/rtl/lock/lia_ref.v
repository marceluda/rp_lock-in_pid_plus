`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// lia_ref (lock_in+pid_plus v0.9.0, 2026-10-30; v2.0.0 2026-10-31: output reference follows the external one)
//
// Reference generator of the lock-in. Replaces gen_mod_h.v of lock_in+pid_harmonic
// (table of 2520 values with a period set in clock ticks, plus the 1f/2f/3f harmonics).
// Uses the DDS of pruebas/DDS (nco32, DDS_mem, adpll; App DDS 0.1.0-6, tested on RP2).
//
//  (a) Output reference: two DDS_mem: cos_ref = cos(phi_out), sin_ref = sin(phi_out). They go to the
//      outputs through mod_out1 (cos_ref) and mod_out2 (sin_ref), as in lock_in+pid_harmonic.
//      phi_out = phase of the NCO of 32 bits (u_nco_ref, f = ftw*125e6/2^32, 0.0291 Hz steps) with the
//      internal reference (ref_sw = 0), or (v2.0.0) the phase of the ADPLL locked to the external reference
//      (ref_sw != 0): the modulation added to out1/out2 is then the external reference regenerated, with a
//      fixed phase to it (pll_phase_off / pll_lat_comp; NOT lia_phase, which moves only x_ref/y_ref).
//      Without the external reference (NO REF / re-acquisition) it is what the ADPLL NCO does: it keeps
//      running at the holdover frequency (IIR of the ftw of the last locked edges); at the next
//      acquisition (ALIGN) its phase jumps once to the new reference.
//      v2.0.0-rc3: only with out_follow = 1 (register ref_out_ext, 0x1D0, default 0 = always the internal DDS).
//      v2.0.0-rc2: only after the FIRST lock of the ADPLL (out_ext, bit 7 of pll_status). Until then the
//      output reference and x_ref/y_ref run on the internal DDS (as with ref_sw = 0): no DC step on the
//      outputs, and the modulation keeps going out (a loop through the system can give the reference).
//  (b) Local oscillator in phase:   x_ref = cos(phi_loc + lia_phase)   -> demodulation of X
//  (c) Local oscillator quadrature: y_ref = sin(phi_loc + lia_phase)   -> demodulation of Y
//      phi_loc = phi_ref (internal reference, ref_sw = 0) or the phase of the ADPLL locked to the
//      external reference (ref_sw = 1: DIO0_P pin, 2: IN1, 3: IN2).
//      With lia_phase = 0, x_ref = cos_ref and y_ref = sin_ref (same samples), with any reference.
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
//  with ref_sw = 0 it stays in MEAS (holdover). Reset: rst | pll_reset.
//
//  ref_trig: one clock pulse when phi_loc wraps (start of a period of the local oscillator, before
//  lia_phase); it replaces harmonic_trig of gen_mod_h.v (Ext Trig "reference period", bit 3).
//
//  Latencies: phase -> DDS_mem out 4 clk. With the external reference, pll_lat_comp = 152
//  (9.5 clk, 4 bits fractional) = 3 (ref_bin) + 1 (ref_r of the ADPLL) + 0.5 (quantization) + 4
//  (DDS_mem) + 1 (register of the references before the multipliers of lock.v) leaves x_ref at the
//  multipliers in phase with IN1 when pll_phase_off = -16384 (-90 deg: x_ref = cos crosses zero
//  going up at the rising edge, so x_ref follows a sine on IN1). Not measured on the board yet.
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
    input  wire                 out_follow,     // 2.0.0-rc3: 1 = the output reference follows the external one (after the lock)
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
    output wire        [ 9-1:0] pll_status      // {loc_ext, out_ext, n_reacq[2:0], state[1:0], ref_lost, locked}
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

    // Output reference NCO (a) --------------------------------------------------------------
    wire [14-1:0] ref_phase ;
    nco32 u_nco_ref (
        .clk    ( clk       ),
        .reset  ( rst       ),
        .step   ( ftw       ),
        .ld     ( 1'b0      ),
        .ld_val ( 32'd0     ),
        .acc    (           ),
        .phase  ( ref_phase )
    );

    // ADPLL ---------------------------------------------------------------------------------
    wire          ext = |ref_sw ;
    wire [14-1:0] pll_phase ;
    wire [ 7-1:0] pll_st ;                    // status of adpll.v: {n_reacq[2:0], state[1:0], ref_lost, locked}

    // v2.0.0-rc3: loc_ext = the phase of the ADPLL drives x_ref/y_ref; out_ext = it also drives the output reference
    // (cos_ref/sin_ref -> out1/out2), only if out_follow = 1 ("Output follows external reference"). With
    // out_follow = 0 (default) out1/out2 are always the internal DDS (as 0.9.x): on a bench where the reference comes
    // back from the own output (testAgent rc2: IN1 = OUT1 through the system) the ADPLL would lock to itself and drift.
    // (rc2 comment, about loc_ext, which was out_ext:)
    // v2.0.0-rc2: out_ext = the phase of the ADPLL drives the oscillators (output reference AND x_ref/y_ref).
    // 0 until the first lock (pll_st[0] = locked) after selecting an external reference: before that the ADPLL
    // NCO is not running at the reference (in MEAS its ftw is 0 -> cos_ref stuck at +4095: a DC step of
    // mod_out/2 on out1, and on a loop through the system no modulation -> no reference -> no lock). With
    // out_ext = 0 everything runs on the internal DDS, exactly as ref_sw = 0. Back to 0 with rst, pll_reset,
    // ref_sw = 0 or any change of ref_sw (a new source locks again). After the first lock it stays 1 through
    // NO REF / re-acquisition (holdover frequency of the ADPLL, phase jump at the next ALIGN).
    reg           loc_ext  = 1'b0 ;
    reg  [ 2-1:0] ref_sw_d = 2'd0 ;
    // 2.0.0-rc4 (bug 7 of the board test of rc3): a change of the source also RESETS the ADPLL (1 clk). Before, only
    // loc_ext was cleared, and the next clock it was set again by the lock of the previous source (pll_st[0] still 1),
    // with n_reacq kept: x_ref/y_ref (and out1/out2 with ref_out_ext) stayed on the old holdover frequency. Now, after
    // any change of ref_sw, everything runs on the internal DDS until a NEW lock of the new source, with n_reacq = 0
    // (the reset of adpll.v clears acc, ftw, the FSM (MEAS), locked and n_reacq; the holdover of the old source is lost).
    wire          sw_chg   = (ref_sw != ref_sw_d) ;
    always @(posedge clk) begin
        ref_sw_d <= ref_sw ;
        if (rst | pll_reset | ~ext | sw_chg)
            loc_ext <= 1'b0 ;
        else if (pll_st[0])
            loc_ext <= 1'b1 ;
    end
    wire          out_ext  = loc_ext & out_follow ;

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
        .phase      ( pll_phase        ),
        .ftw_mon    ( pll_ftw          ),
        .err_mon    ( pll_err          ),
        .period_mon ( pll_period       ),
        .status     ( pll_st           )
    );
    assign pll_status = {loc_ext, out_ext, pll_st} ;

    // Phase of the local oscillator and of the output reference: the ADPLL once it has locked (out_ext), the
    // internal NCO otherwise (v2.0.0-rc2; in rc1 it was ext, without waiting for the lock)
    wire [14-1:0] loc_phase = loc_ext ? pll_phase : ref_phase ;
    wire [14-1:0] out_phase = out_ext ? pll_phase : ref_phase ;

    // start of a period of the local oscillator (phase wraps: msb 1 -> 0)
    reg loc_msb = 1'b0 ;
    always @(posedge clk) begin
        loc_msb  <= loc_phase[13] ;
        ref_trig <= loc_msb & ~loc_phase[13] ;
    end

    // DDS memories (latency 4) ------------------------------------------------------------------
    wire signed [14-1:0] cos_w, sin_w, x_w, y_w ;
    wire [14-1:0] lia_phase_q = lia_phase + 14'd12288 ;   // -4096 mod 2^14: sin = cos(x - pi/2)

    DDS_mem u_mem_cos (.clk(clk), .reset(rst), .en(1'b1), .phase(out_phase), .phase_off(14'd0      ), .out(cos_w), .sq_ref());
    DDS_mem u_mem_sin (.clk(clk), .reset(rst), .en(1'b1), .phase(out_phase), .phase_off(14'd12288  ), .out(sin_w), .sq_ref());
    DDS_mem u_mem_x   (.clk(clk), .reset(rst), .en(1'b1), .phase(loc_phase), .phase_off(lia_phase  ), .out(x_w  ), .sq_ref());
    DDS_mem u_mem_y   (.clk(clk), .reset(rst), .en(1'b1), .phase(loc_phase), .phase_off(lia_phase_q), .out(y_w  ), .sq_ref());

    // +-8191 -> +-4095 (amplitude of the tables of gen_mod_h.v)
    assign cos_ref = cos_w >>> 1 ;
    assign sin_ref = sin_w >>> 1 ;
    assign x_ref   = x_w   >>> 1 ;
    assign y_ref   = y_w   >>> 1 ;

endmodule
