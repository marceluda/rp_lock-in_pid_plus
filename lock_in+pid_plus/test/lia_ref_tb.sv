`timescale 1ns / 1ps
// lock_in+pid_plus v0.9.0: testbench of the DDS reference of the lock-in (lock/lia_ref.v) inside lock.v.
// Run with test/lia_ref_sim.sh (Vivado 2020.1 xsim). Prints "TB RESULT: PASS" or "TB RESULT: FAIL".
//
//  1. Registers: reset values of the new registers (0x18C..0x1CC), holes of the removed registers
//     (sg_amp1..3, lpf_F1..3, gen_mod_*, cos_1f..3f, F1..F3: read 0), write/read back.
//  2. Internal reference (ref_sw = 0, default 49.603 kHz): period of cos_ref measured on the bus = 2^32/ftw;
//     x_ref = cos_ref and y_ref = sin_ref; amplitude 4095; signal_i = cos_ref -> X = 4095^2/2, Y ~ 0 (as
//     lock_in+pid_harmonic with its tables of amplitude 4094); out1 = cos_ref with mod_out1 = 8191.
//  3. lia_phase = 4096 (90 deg): X ~ 0, |Y| = 4095^2/2.
//  4. External reference IN1 (ref_sw = 2): sine of 100 kHz on in1 -> ADPLL locked (status 13), pll_ftw,
//     X ~ A*4095/2 and Y ~ 0 with signal_i = in1 (phase reported).
//  5. External reference DIO0_P (ref_sw = 1): square of 20 kHz on external_trigger -> locked, pll_ftw.
//  6. Ext Trig bit 3 (reference period, was harmonic mod.): scope trigger pulses with the period of the
//     local oscillator.
//  v2.0.0-rc2: 3b. external reference IN1 selected but without signal: the ADPLL never locks, out_ext (bit 7 of
//     pll_status) stays 0 and the output reference / x_ref keep running on the internal DDS (no DC on out1).
//  v2.0.0-rc3: ref_out_ext (0x1D0, "Output follows external reference"), pll_status bit 7 out_ext, bit 8 loc_ext.
//     3b runs with ref_out_ext = 1 (worst case); 4a: ref_out_ext = 0 (default): x_ref follows the ADPLL, out1/cos_ref
//     stay on the internal DDS (status 269); 4b: ref_out_ext = 1: cos_ref follows IN1 (status 397).
//  v2.0.0-rc4 (bug 7): 4c. locked on IN1 -> change to a source without signal (DIO0_P, then IN2): loc_ext and out_ext
//     stay 0 (every clock), x_ref = cos_ref on the internal DDS, n_reacq 0; with ref_out_ext = 1 and = 0.
//  v2.1.0: ref_out_ext removed (0x1D0 reads 0), new lia_harm (0x1D4, N): x_ref/y_ref at (N+1) f. pll_status bit 7 = bit 8
//     (loc_ext; locked 397); out1/out2 always follow the ADPLL after the lock (old 4a removed); pll_lat_comp 184.
//     7. harmonic: every clock hrm_phase == ((N+1)*acc)[31:18] of a model of the phase delayed 2 clk, cos/sin phase ==
//     acc[31:18] delayed 2 (N = 0, 1, 2, 31; internal and ADPLL); period of x_ref = 2520/(N+1); x_ref == cos_ref,
//     y_ref == sin_ref with N = 0; demodulation of a sine at 2f / 3f on in1: R = A*4095/2 with N = 1 / 2, ~0 with
//     another N; Ext Trig ref. period stays on the fundamental (2520 clk) with N = 2.
//  v2.1.0-rc2: 7b with the -N*pll_phase_off term in the model; 7c. reference IN2 (sine) 50 kHz, in1 = sine at (N+1)*f in
//     phase with the reference (sin((N+1)theta)), pll_phase_off -16384 / 0 / +5000, N = 0, 1, 2, 31: model on every
//     clock, and the demodulated phase atan2(Y, X) with N equal to the one with N = 0 (same pll_phase_off).
//  v2.0.0: 4b. with the external reference IN1 the output reference follows the ADPLL: cos_ref has the period of
//     IN1, cos_ref = x_ref with lia_phase 0, out1 = cos_ref (mod_out1 8191), and its phase to IN1 does not move
//     with lia_phase (only x_ref/y_ref move); sin_ref = cos_ref - 90 deg.

module lia_ref_tb;

    reg clk = 1'b0, rst = 1'b1;
    always #4 clk = ~clk;              // 125 MHz

    reg  signed [14-1:0] in1 = 14'sd0, in2 = 14'sd0;
    reg                  ext_trig = 1'b0;
    wire signed [14-1:0] out1, out2, osc1, osc2;
    wire                 trigger;
    wire [24-1:0]        pwm_a, pwm_b, pwm_c, pwm_d;
    wire [32-1:0]        osc_ctrl_w;

    reg  [32-1:0] sys_addr = 32'd0, sys_wdata = 32'd0;
    reg           sys_wen = 1'b0, sys_ren = 1'b0;
    wire [32-1:0] sys_rdata;
    wire          sys_err, sys_ack;

    lock dut (
        .clk(clk), .rst(rst), .in1(in1), .in2(in2), .external_trigger(ext_trig),
        .out1(out1), .out2(out2), .osc1(osc1), .osc2(osc2), .trigger(trigger),
        .digital_modulation(), .ramp_direction_out(),
        .pwm_cfg_a(pwm_a), .pwm_cfg_b(pwm_b), .pwm_cfg_c(pwm_c), .pwm_cfg_d(pwm_d),
        .osc_ctrl_w(osc_ctrl_w),
        .sys_addr(sys_addr), .sys_wdata(sys_wdata), .sys_sel(4'hf), .sys_wen(sys_wen), .sys_ren(sys_ren),
        .sys_rdata(sys_rdata), .sys_err(sys_err), .sys_ack(sys_ack)
    );

    integer errors = 0;

    task wr(input [20-1:0] a, input [32-1:0] d);
        begin
            @(posedge clk); sys_addr <= {12'h406, a}; sys_wdata <= d; sys_wen <= 1'b1;
            @(posedge clk); sys_wen <= 1'b0;
            @(posedge clk);
        end
    endtask

    task rd(input [20-1:0] a, output [32-1:0] d);
        begin
            @(posedge clk); sys_addr <= {12'h406, a}; sys_ren <= 1'b1;
            @(posedge clk);
            @(posedge clk); sys_ren <= 1'b0;
            #1 d = sys_rdata;
            @(posedge clk);
        end
    endtask

    task check(input [255:0] what, input ok);
        begin
            if (ok) $display("  ok   %0s", what);
            else begin $display("  FAIL %0s", what); errors = errors + 1; end
        end
    endtask

    task expect_rd(input [20-1:0] a, input [32-1:0] exp, input [255:0] what);
        reg [32-1:0] d;
        begin
            rd(a, d);
            if (d !== exp) begin
                $display("  FAIL %0s: 0x%05h read 0x%08h, expected 0x%08h", what, a, d, exp);
                errors = errors + 1;
            end else $display("  ok   %0s: 0x%05h = 0x%08h", what, a, d);
        end
    endtask

    task waitclk(input integer n);
        integer k;
        begin for (k = 0; k < n; k = k + 1) @(posedge clk); end
    endtask

    // signed 28-bit X/Y read
    function integer s28(input [32-1:0] d);
        s28 = $signed(d);
    endfunction

    // ---- stimulus of in1 (sine) and of the pin (square) --------------------------------------------
    real    f_in1 = 0.0, a_in1 = 4000.0, t_ns = 0.0;
    real    f_pin = 0.0;
    real    f_in2 = 0.0;   // v2.1.0-rc2: reference on IN2 (7c)
    always @(posedge clk) in2 <= (f_in2 > 0.0) ? $rtoi(a_in1 * $sin(2.0 * 3.14159265358979 * f_in2 * $realtime * 1e-9)) : 14'sd0;
    always @(posedge clk) begin
        t_ns = $realtime;
        if (f_in1 > 0.0) in1 <= $rtoi(a_in1 * $sin(2.0 * 3.14159265358979 * f_in1 * t_ns * 1e-9) + (a_in1 > 0 ? 0.0 : 0.0));
        else             in1 <= 14'sd0;
        if (f_pin > 0.0) ext_trig <= ($sin(2.0 * 3.14159265358979 * f_pin * t_ns * 1e-9) >= 0.0);
        else             ext_trig <= 1'b0;
    end

    // ---- monitors over a window -----------------------------------------------------------------------
    integer max_cos, min_cos, max_out1, diff_xc, diff_ys, ncross, last_cross, period_sum, nper;
    reg     mon = 1'b0;
    reg signed [14-1:0] cos_q = 0, in1_q = 0, sin_q = 0;
    integer last_in1, dsum, nd, ssum, ns;
    always @(posedge clk) if (mon) begin
        if (dut.cos_ref > max_cos) max_cos = dut.cos_ref;
        if (dut.cos_ref < min_cos) min_cos = dut.cos_ref;
        if (out1 > max_out1) max_out1 = out1;
        if (dut.x_ref !== dut.cos_ref) diff_xc = diff_xc + 1;
        if (dut.y_ref !== dut.sin_ref) diff_ys = diff_ys + 1;
        if (in1_q < 0 && in1 >= 0) last_in1 = $time/8;
        // delay from the rising crossing of in1 to the rising crossing of cos_ref (clk)
        if (cos_q < 0 && dut.cos_ref >= 0 && last_in1 > 0) begin dsum = dsum + (($time/8) - last_in1); nd = nd + 1; end
        if ((sin_q < 0) && (dut.sin_ref >= 0) && ncross > 0) begin ssum = ssum + (($time/8) - last_cross); ns = ns + 1; end
        // rising zero crossings of cos_ref
        if (cos_q < 0 && dut.cos_ref >= 0) begin
            if (ncross > 0) begin period_sum = period_sum + (($time/8) - last_cross); nper = nper + 1; end
            last_cross = $time/8; ncross = ncross + 1;
        end
    end
    // previous samples, always updated (with the monitor off they were stale and gave a false crossing at mon_start)
    always @(posedge clk) begin cos_q <= dut.cos_ref; in1_q <= in1; sin_q <= dut.sin_ref; end
    task mon_start;
        begin
            max_cos = -99999; min_cos = 99999; max_out1 = -99999; diff_xc = 0; diff_ys = 0;
            ncross = 0; period_sum = 0; nper = 0; last_cross = 0; last_in1 = 0; dsum = 0; nd = 0; ssum = 0; ns = 0;
            mon = 1'b1;
        end
    endtask

    integer ntrig, last_trig, trig_per;
    integer ext_hi;    // clocks with loc_ext or out_ext = 1 while watched (4c)
    reg     ext_mon = 1'b0;
    always @(posedge clk) if (ext_mon && (dut.i_lia_ref.loc_ext || dut.pll_status[7])) ext_hi = ext_hi + 1;
    reg trig_q = 1'b0;   // trigger_input holds the tick 7 clocks: rising edges
    always @(posedge clk) trig_q <= trigger;
    always @(posedge clk) if (trigger & ~trig_q) begin
        if (ntrig > 0) trig_per = ($time/8) - last_trig;
        last_trig = $time/8; ntrig = ntrig + 1;
    end

    // ---- v2.1.0: model of the phases (harmonic), every clock while hmon ------------------------------
    reg  [32-1:0] acc_d1 = 0, acc_d2 = 0;
    reg           lx_d1 = 0, lx_d2 = 0;
    reg  [ 6-1:0] m_tb = 1;
    always @(posedge clk) begin acc_d1 <= dut.i_lia_ref.loc_acc; acc_d2 <= acc_d1;
                                lx_d1 <= dut.i_lia_ref.loc_ext; lx_d2 <= lx_d1; end
    // v2.1.0-rc2: with the ADPLL (loc_ext) the harmonic is (N+1)*acc - N*{pll_phase_off, 16'h0}
    wire [32-1:0] po_tb   = {dut.pll_phase_off, 16'h0000};
    wire [32-1:0] prod_tb = acc_d2 * m_tb - (lx_d2 ? (m_tb - 1) * po_tb : 32'd0);
    integer hbad, fbad_n, hn, xcross, xfirst, xlast;
    reg     hmon = 1'b0;
    reg signed [14-1:0] x_q = 0;
    always @(posedge clk) begin
        x_q <= dut.x_ref;
        if (hmon) begin
            hn = hn + 1;
            if (dut.i_lia_ref.hrm_phase !== prod_tb[31:18])      hbad   = hbad + 1;
            if (dut.i_lia_ref.fnd_phase !== acc_d2[31:18])       fbad_n = fbad_n + 1;
            if (x_q < 0 && dut.x_ref >= 0) begin
                if (xcross == 0) xfirst = $time/8;
                xlast = $time/8; xcross = xcross + 1;
            end
        end
    end
    task hmon_run(input integer n);
        begin
            hbad = 0; fbad_n = 0; hn = 0; xcross = 0; xfirst = 0; xlast = 0;
            hmon = 1'b1; waitclk(n); hmon = 1'b0;
        end
    endtask
    function real xper;  input dummy; xper = (xcross > 1) ? 1.0*(xlast - xfirst)/(xcross - 1) : 0.0; endfunction

    reg [32-1:0] d, st, ftw;
    integer kh, hN, R2, kp, po_v;
    real    ph0;
    real fh, Rr;
    integer X, Y;
    real ph, fexp, fm, d0, d1;
    integer k4;

    initial begin
        ntrig = 0; trig_per = 0;
        waitclk(10); rst = 1'b0; waitclk(10);

        $display("== 1. registers");
        expect_rd(20'h0018C, 32'd1704352, "lia_ftw reset (49.603 kHz)");
        expect_rd(20'h00190, 32'd0,       "lia_phase reset");
        expect_rd(20'h00194, 32'd0,       "ref_sw reset");
        expect_rd(20'h00198, 32'd40,      "ref_hyst reset (40)");
        expect_rd(20'h001A0, 32'd3,       "pll_kp_sh reset");
        expect_rd(20'h001A4, 32'd8,       "pll_ki_sh reset");
        expect_rd(20'h001A8, 32'hFFFFC000,"pll_phase_off reset (-16384, sign extended)");
        expect_rd(20'h001AC, 32'd184,     "pll_lat_comp reset (184 = 11.5 clk, v2.1.0)");
        expect_rd(20'h001B0, 32'd1024,    "pll_lock_thr reset");
        expect_rd(20'h001B4, 32'd32,      "pll_blank reset");
        expect_rd(20'h001D4, 32'd0,       "lia_harm reset (0: fundamental)");
        wr(20'h001D0, 32'd1); expect_rd(20'h001D0, 32'd0, "hole 0x1D0 (ref_out_ext removed in 2.1.0): reads 0 after a write");
        wr(20'h001D4, 32'hFFFF_FFFF); expect_rd(20'h001D4, 32'd31, "lia_harm write/read (5 bits)");
        wr(20'h001D4, 32'd0);
        expect_rd(20'h00058, 32'd0, "hole sg_amp1");
        expect_rd(20'h00070, 32'd0, "hole lpf_F3");
        expect_rd(20'h00090, 32'd0, "hole gen_mod_phase");
        expect_rd(20'h00094, 32'd0, "hole gen_mod_hp");
        expect_rd(20'h000C8, 32'd0, "hole cos_1f");
        expect_rd(20'h000FC, 32'd0, "hole F3_28");
        expect_rd(20'h00064, 32'd32, "lpf_F0 unchanged address");
        expect_rd(20'h00188, 32'd0,  "stream_cmd unchanged address");
        wr(20'h00190, 32'd12345); expect_rd(20'h00190, 32'd12345, "lia_phase write/read");
        wr(20'h00190, 32'd0);
        wr(20'h001A8, 32'h0000_8000); expect_rd(20'h001A8, 32'hFFFF8000, "pll_phase_off -32768");
        wr(20'h001A8, 32'hFFFF_C000);

        $display("== 2. internal reference, default ftw");
        wr(20'h0004C, 32'd3);          // signal_sw = cos_ref
        wr(20'h00088, 32'd8191);       // mod_out1 = 8191
        waitclk(300);
        mon_start; waitclk(20000); mon = 1'b0;
        $display("  cos_ref max %0d min %0d, out1 max %0d, period %0.3f clk (2^32/ftw = %0.3f)",
                 max_cos, min_cos, max_out1, (nper>0) ? 1.0*period_sum/nper : 0.0, 4294967296.0/1704352.0);
        check("cos_ref amplitude 4095", max_cos == 4095 && min_cos <= -4094);
        check("x_ref == cos_ref, y_ref == sin_ref (lia_phase 0, internal)", diff_xc == 0 && diff_ys == 0);
        check("out1 = cos_ref (mod_out1 8191)", max_out1 >= 4093 && max_out1 <= 4095);
        check("period = 2^32/ftw", nper > 3 && (1.0*period_sum/nper) > 2519.0 && (1.0*period_sum/nper) < 2521.0);
        waitclk(200000);   // LPF 131 us, order 2
        rd(20'h000EC, d); X = s28(d); rd(20'h000F0, d); Y = s28(d);
        $display("  X = %0d  Y = %0d  (4095^2/2 = %0d)", X, Y, 4095*4095/2);
        check("X = 4095^2/2 +- 1 %", X > 0.99*8384512 && X < 1.01*8384512);
        check("|Y| < 1 % of X", Y < 0.01*X && Y > -0.01*X);
        $display("  ref period trigger: Ext Trig bit 3");
        wr(20'h0000C, 32'd8);  ntrig = 0; waitclk(12000);
        $display("  trigger pulses %0d, last period %0d clk", ntrig, trig_per);
        check("Ext Trig 'reference period' = 2520 clk", ntrig >= 3 && trig_per == 2520);
        wr(20'h0000C, 32'd0);

        $display("== 3. lia_phase = 4096 (90 deg)");
        wr(20'h00190, 32'd4096);
        waitclk(200000);
        rd(20'h000EC, d); X = s28(d); rd(20'h000F0, d); Y = s28(d);
        $display("  X = %0d  Y = %0d", X, Y);
        check("X ~ 0, |Y| = 4095^2/2", (X < 0.01*8384512 && X > -0.01*8384512) &&
                                       ((Y > 0.99*8384512 && Y < 1.01*8384512) || (Y < -0.99*8384512 && Y > -1.01*8384512)));
        wr(20'h00190, 32'd0);

        $display("== 3b. external reference IN1 selected, no signal on IN1 (v2.0.0-rc2)");
        f_in1 = 0.0;
        wr(20'h00194, 32'd2);          // ref_sw = IN1, in1 = 0
        waitclk(30000);
        rd(20'h001B8, st);
        mon_start; waitclk(12600); mon = 1'b0;
        $display("  pll_status %0d, cos_ref max %0d min %0d, period %0.3f clk, out1 max %0d, x_ref != cos_ref %0d",
                 st, max_cos, min_cos, (nper>0) ? 1.0*period_sum/nper : 0.0, max_out1, diff_xc);
        check("not locked, bit 7 = 0, loc_ext (bit 8) = 0", st[0] == 1'b0 && st[7] == 1'b0 && st[8] == 1'b0);
        check("cos_ref on the internal DDS: period 2520 clk, +-4095 (no DC)", nper > 3 && (1.0*period_sum/nper) > 2519.5 &&
              (1.0*period_sum/nper) < 2520.5 && max_cos == 4095 && min_cos <= -4094);
        check("out1 modulated (mod_out1 8191), x_ref = cos_ref", max_out1 >= 4093 && diff_xc == 0);

        $display("== 4. external reference IN1, sine 100 kHz, amplitude 4000");
        f_in1 = 100000.0;
        wr(20'h0004C, 32'd0);          // signal_sw = in1
        wr(20'h00194, 32'd2);          // ref_sw = IN1
        waitclk(150000);               // 1.2 ms: 120 periods (lock in ~82)
        rd(20'h001B8, st); rd(20'h001BC, ftw);
        fexp = 100000.0 * 4294967296.0 / 125e6; fm = ftw * 125e6 / 4294967296.0;
        $display("  pll_status %0d, pll_ftw %0d (expected %0.1f), f %0.3f Hz", st, ftw, fexp, fm);
        check("ADPLL locked, oscillators on the ADPLL (status 397: loc_ext x2, TRACK, locked)", st == 397);
        check("pll_ftw within 100 ppm", ftw > fexp*(1-1e-4) && ftw < fexp*(1+1e-4));
        rd(20'h001C4, d); $display("  pll_period %0d clk", d);
        check("pll_period 1250 clk", d >= 1249 && d <= 1251);
        waitclk(200000);
        rd(20'h000EC, d); X = s28(d); rd(20'h000F0, d); Y = s28(d);
        ph = $atan2(1.0*Y, 1.0*X) * 180.0 / 3.14159265358979;
        $display("  X = %0d  Y = %0d  (A*4095/2 = %0d), phase %0.2f deg", X, Y, 4000*4095/2, ph);
        check("X = A*4095/2 +- 2 %", X > 0.98*8190000 && X < 1.02*8190000);
        check("|phase| < 1.5 deg (lat_comp 184)", ph < 1.5 && ph > -1.5);
        rd(20'h001C0, d); $display("  pll_err %0d (1/65536 cycle)", $signed(d));

        wr(20'h0000C, 32'd8);  ntrig = 0; waitclk(6000);
        check("Ext Trig ref. period = period of the ADPLL (1250 clk)", ntrig >= 3 && trig_per == 1250);
        wr(20'h0000C, 32'd0);

        $display("== 4b. output reference with the external reference IN1 (always since v2.1.0)");
        waitclk(100);
        rd(20'h001B8, st); $display("  pll_status %0d", st);
        check("status 397 (loc_ext, out_ext, TRACK, locked)", st == 397);
        mon_start; waitclk(12600); mon = 1'b0;
        d0 = (nd > 0) ? 1.0*dsum/nd : -1.0;
        $display("  cos_ref period %0.3f clk, x_ref != cos_ref in %0d samples, out1 max %0d, in1 -> cos_ref %0.2f clk, cos_ref -> sin_ref %0.2f clk",
                 (nper>0) ? 1.0*period_sum/nper : 0.0, diff_xc, max_out1, d0, (ns>0) ? 1.0*ssum/ns : -1.0);
        check("cos_ref follows IN1: period 1250 clk", nper > 3 && (1.0*period_sum/nper) > 1249.5 && (1.0*period_sum/nper) < 1250.5);
        check("cos_ref = x_ref (lia_phase 0)", diff_xc == 0);
        check("out1 = cos_ref with mod_out1 8191", max_out1 >= 4093 && max_out1 <= 4095);
        check("sin_ref 90 deg after cos_ref (312.5 clk)", ns > 3 && (1.0*ssum/ns) > 311.0 && (1.0*ssum/ns) < 314.0);
        wr(20'h00190, 32'd4096);       // lia_phase 90 deg: only x_ref / y_ref move
        waitclk(100);
        mon_start; waitclk(12600); mon = 1'b0;
        d1 = (nd > 0) ? 1.0*dsum/nd : -1.0;
        $display("  lia_phase 4096: in1 -> cos_ref %0.2f clk (was %0.2f), x_ref != cos_ref in %0d samples", d1, d0, diff_xc);
        check("cos_ref phase to IN1 not moved by lia_phase", d0 >= 0 && d1 >= 0 && (d1 - d0) < 1.0 && (d0 - d1) < 1.0);
        check("x_ref moved by lia_phase", diff_xc > 1000);
        wr(20'h00190, 32'd0);

        // 4c: change of source while locked (v2.0.0-rc4, bug 7)
        for (k4 = 0; k4 < 2; k4 = k4 + 1) begin
            $display("== 4c.%0d locked on IN1 -> %s without signal (v2.0.0-rc4)", k4, k4 ? "IN2" : "DIO0_P");
            wr(20'h00194, 32'd2);  waitclk(150000);          // (re)lock on IN1
            rd(20'h001B8, st);
            check("locked on IN1 before the change", st[0] && st[8] && st[7]);
            wr(20'h00194, k4 ? 32'd3 : 32'd1);                // IN2 (in2 = 0) / DIO0_P (pin 0): no signal
            waitclk(2);                                       // ref_sw written and sw_chg applied (bug 7: set again here)
            ext_hi = 0; ext_mon = 1'b1;
            waitclk(5);
            mon_start; waitclk(40000); mon = 1'b0; ext_mon = 1'b0;
            rd(20'h001B8, st);
            $display("  clocks with loc_ext/out_ext = 1: %0d, pll_status %0d, cos_ref period %0.3f clk, x_ref != cos_ref %0d",
                     ext_hi, st, (nper>0) ? 1.0*period_sum/nper : 0.0, diff_xc);
            check("loc_ext = out_ext = 0 held after the change (every clock)", ext_hi == 0 && st[7] == 1'b0 && st[8] == 1'b0);
            check("not locked, n_reacq 0", st[0] == 1'b0 && st[6:4] == 3'd0);
            check("x_ref = cos_ref on the internal DDS (period 2520 clk)", diff_xc == 0 && nper > 3 &&
                  (1.0*period_sum/nper) > 2519.5 && (1.0*period_sum/nper) < 2520.5);
        end

        $display("== 5. external reference DIO0_P, square 20 kHz");
        f_in1 = 0.0;
        f_pin = 20000.0;
        wr(20'h00194, 32'd1);          // ref_sw = DIO0_P
        waitclk(700000);               // 5.6 ms: 112 periods
        rd(20'h001B8, st); rd(20'h001BC, ftw);
        fexp = 20000.0 * 4294967296.0 / 125e6; fm = ftw * 125e6 / 4294967296.0;
        $display("  pll_status %0d, pll_ftw %0d (expected %0.1f), f %0.3f Hz", st, ftw, fexp, fm);
        check("ADPLL locked on the pin, loc_ext/out_ext again after the change of ref_sw (status 397)", st == 397);
        check("pll_ftw within 100 ppm", ftw > fexp*(1-1e-4) && ftw < fexp*(1+1e-4));
        $display("  Ext Trig 'reference period' with the external reference");
        wr(20'h0000C, 32'd8);  ntrig = 0; waitclk(20000);
        $display("  trigger pulses %0d, last period %0d clk", ntrig, trig_per);
        check("Ext Trig period = 6250 clk (+-2)", ntrig >= 2 && trig_per >= 6248 && trig_per <= 6252);
        wr(20'h0000C, 32'd0);

        $display("== 6. back to internal, pll_reset");
        f_pin = 0.0;
        wr(20'h00194, 32'd0); wr(20'h0019C, 32'd1); waitclk(10);
        rd(20'h001BC, ftw); $display("  pll_ftw after reset %0d", ftw);
        rd(20'h001B8, st); check("ref_sw = 0: out_ext = 0, loc_ext = 0", st[7] == 1'b0 && st[8] == 1'b0);
        check("pll_reset clears the ADPLL (ftw 0)", ftw == 0);
        wr(20'h0019C, 32'd0);

        $display("== 7. harmonic of the demodulation (lia_harm, v2.1.0), internal reference 49.603 kHz");
        wr(20'h00194, 32'd0); waitclk(100);
        for (kh = 0; kh < 4; kh = kh + 1) begin
            hN = (kh == 3) ? 31 : kh;
            m_tb = hN + 1;
            wr(20'h001D4, hN); waitclk(20);
            mon_start; hmon_run(12600); mon = 1'b0;
            $display("  N = %0d: %0d clocks, hrm_phase != model %0d, fnd_phase != model %0d, x_ref period %0.3f clk (2520/%0d = %0.3f), x != cos %0d, y != sin %0d",
                     hN, hn, hbad, fbad_n, xper(0), hN + 1, 2520.0/(hN + 1), diff_xc, diff_ys);
            check("hrm_phase = ((N+1)*acc)[31:18] and fnd_phase = acc[31:18] (2 clk) on every clock", hbad == 0 && fbad_n == 0 && hn == 12600);
            check("x_ref period = 2520/(N+1) clk", xper(0) > 2520.0/(hN + 1) - 0.05 && xper(0) < 2520.0/(hN + 1) + 0.05);
            check("cos_ref still at the fundamental (2520 clk)", nper > 3 && (1.0*period_sum/nper) > 2519.5 && (1.0*period_sum/nper) < 2520.5);
            if (hN == 0) check("N = 0: x_ref == cos_ref, y_ref == sin_ref (every clock)", diff_xc == 0 && diff_ys == 0);
            else         check("N > 0: x_ref differs from cos_ref", diff_xc > 1000);
        end
        $display("  Ext Trig ref. period with N = 2");
        m_tb = 3; wr(20'h001D4, 32'd2);
        wr(20'h0000C, 32'd8);  ntrig = 0; waitclk(12000);
        check("Ext Trig 'reference period' = 2520 clk (fundamental) with N = 2", ntrig >= 3 && trig_per == 2520);
        wr(20'h0000C, 32'd0);

        // demodulation: in1 = A sin at (k+1) f of the DDS (exact frequency), signal_sw = in1
        fh = 1704352.0 * 125e6 / 4294967296.0;
        wr(20'h0004C, 32'd0);
        for (kh = 1; kh < 3; kh = kh + 1) begin
            f_in1 = (kh + 1) * fh;
            for (hN = 0; hN < 3; hN = hN + 1) begin
                m_tb = hN + 1; wr(20'h001D4, hN);
                waitclk(200000);
                rd(20'h000EC, d); X = s28(d); rd(20'h000F0, d); Y = s28(d);
                Rr = $sqrt(1.0*X*X + 1.0*Y*Y);
                $display("  in1 at %0df, N = %0d (x%0d): X = %0d Y = %0d R = %0.0f (A*4095/2 = %0d)", kh + 1, hN, hN + 1, X, Y, Rr, 4000*4095/2);
                if (hN == kh) check("R = A*4095/2 +- 2 % on the harmonic", Rr > 0.98*8190000 && Rr < 1.02*8190000);
                else          check("R < 2 % of A*4095/2 off the harmonic", Rr < 0.02*8190000);
            end
        end
        f_in1 = 0.0;

        $display("== 7b. harmonic with the external reference IN1 (100 kHz), model of the ADPLL phase");
        f_in1 = 100000.0; wr(20'h00194, 32'd2); waitclk(150000);
        for (kh = 0; kh < 3; kh = kh + 1) begin
            hN = (kh == 2) ? 31 : kh;
            m_tb = hN + 1; wr(20'h001D4, hN); waitclk(20);
            rd(20'h001B8, st);
            mon_start; hmon_run(12600); mon = 1'b0;
            $display("  N = %0d: status %0d, hrm_phase != model %0d, fnd != model %0d, x_ref period %0.3f clk, x != cos %0d",
                     hN, st, hbad, fbad_n, xper(0), diff_xc);
            check("ADPLL locked, model of the phases on every clock", st == 397 && hbad == 0 && fbad_n == 0);
            check("x_ref period = 1250/(N+1) clk", xper(0) > 1250.0/(hN + 1) - 0.1 && xper(0) < 1250.0/(hN + 1) + 0.1);
            if (hN == 0) check("N = 0: x_ref == cos_ref, y_ref == sin_ref on the ADPLL", diff_xc == 0 && diff_ys == 0);
        end
        m_tb = 1; wr(20'h001D4, 32'd0);
        f_in1 = 0.0; wr(20'h00194, 32'd0);

        $display("== 7c. phase of the harmonic to the external reference (pll_phase_off compensation, v2.1.0-rc2)");
        f_in2 = 50000.0; f_in1 = 0.0;
        wr(20'h0004C, 32'd0);                       // signal_sw = in1
        wr(20'h001D4, 32'd0); m_tb = 1;
        wr(20'h00194, 32'd3); waitclk(300000);      // ref_sw = IN2 (same latency as IN1, calibrated by lat_comp), lock
        for (kp = 0; kp < 3; kp = kp + 1) begin
            po_v = (kp == 0) ? -16384 : ((kp == 1) ? 0 : 5000);
            wr(20'h001A8, po_v); waitclk(300000);   // new phase_off: the loop moves the NCO phase (P/I) and locks again (64 edges)
            ph0 = 0.0;
            for (kh = 0; kh < 4; kh = kh + 1) begin
                hN = (kh == 3) ? 31 : kh;
                m_tb = hN + 1; wr(20'h001D4, hN);
                f_in1 = (hN + 1) * f_in2;
                waitclk(20);
                hmon_run(5000);
                waitclk(200000);
                rd(20'h001B8, st);
                rd(20'h000EC, d); X = s28(d); rd(20'h000F0, d); Y = s28(d);
                ph = $atan2(1.0*Y, 1.0*X) * 180.0 / 3.14159265358979;
                if (hN == 0) ph0 = ph;
                $display("  phase_off %0d, N = %0d: status %0d, model mismatches %0d/%0d, X = %0d Y = %0d R = %0.0f, phase %0.2f deg (N = 0: %0.2f)",
                         po_v, hN, st, hbad, hn, X, Y, $sqrt(1.0*X*X + 1.0*Y*Y), ph, ph0);
                check("locked, harmonic phase = (N+1)*acc - N*phase_off on every clock", st == 397 && hbad == 0 && fbad_n == 0);
                check("R = A*4095/2 +- 3 %", $sqrt(1.0*X*X + 1.0*Y*Y) > 0.97*8190000 && $sqrt(1.0*X*X + 1.0*Y*Y) < 1.03*8190000);
                check("demodulated phase = the one of N = 0 (+- 2 deg)", (ph - ph0) < 2.0 && (ph - ph0) > -2.0);
            end
        end
        wr(20'h001A8, 32'hFFFF_C000); m_tb = 1; wr(20'h001D4, 32'd0);
        f_in1 = 0.0; f_in2 = 0.0; wr(20'h00194, 32'd0);

        if (errors == 0) $display("TB RESULT: PASS");
        else             $display("TB RESULT: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
