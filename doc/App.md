# The App: instruments and specifications

`lock_in+pid_plus` ("Lock-in+PID plus") **v2.2.1** for the Red Pitaya STEMlab 125-14,
Ecosystem 2.0 (tested on RedPitaya_OS 2.04-35). Branch `master`. It is `lock_in+pid_harmonic` v2.3.30 with a new
lock-in reference (32-bit DDS set by frequency, external reference through an ADPLL, demodulation on a harmonic) and
without the harmonic channels F1..F3; the other instruments are the ones of the base App (see the
[README](../README.md)).

This page describes what the App contains and its technical data. How to use it from the web page is in
[Usage.md](Usage.md); how the parts are connected in [Structure.md](Structure.md); the registers in
[FPGA.md](FPGA.md).

- [The instruments](#the-instruments)
- [General data](#general-data)
- [Oscilloscope](#oscilloscope)
- [Inputs and outputs](#inputs-and-outputs)
- [Lock-in reference](#lock-in-reference)
  - [External reference (ADPLL)](#external-reference-adpll)
- [Lock-in amplifier (X & Y)](#lock-in-amplifier-x--y)
- [Ramp generator (scan)](#ramp-generator-scan)
- [Error signal and PIDs](#error-signal-and-pids)
- [Lock control (auto-lock)](#lock-control-auto-lock)
- [Re-lock and step response](#re-lock-and-step-response)
- [Monitor](#monitor)
- [Streaming](#streaming)
- [Remote control](#remote-control)

## The instruments

Like the [Lock-in+PID](https://marceluda.github.io/rp_lock-in_pid/TheApp/instruments/instruments_01_intro/)
App it comes from, this App is a set of "instruments" built inside the FPGA. They are not isolated
blocks: they are a logical division of one circuit (`lock.v`), whose signals can be routed to each other
with selectors, so that a measurement or a feedback loop is configured instead of wired.

| Instrument | What it does | Main registers |
|---|---|---|
| **Oscilloscope** | Two channels, any of 25 internal signals, 16384 samples, time spans from 131 µs to 68.7 s, external trigger from internal events | scope block 0x40100000, `oscA_sw`, `oscB_sw`, `trig_sw` |
| **Inputs / outputs** | Routing of 16 signals to the fast outputs OUT1/OUT2, with optional modulation added | `out1_sw`, `out2_sw`, `mod_out1`, `mod_out2` |
| **Lock-in reference** | 32-bit DDS set by frequency (0.0291 Hz steps): output reference `cos_ref`/`sin_ref` and local oscillators `x_ref`/`y_ref` at the fundamental or at a harmonic (×1 … ×32) with a demodulation phase; or an external reference (DIO0_P, IN1, IN2) followed by an ADPLL | `lia_ftw`, `lia_phase`, `lia_harm`, `ref_sw`, `pll_*` |
| **Lock-in amplifier** | Demodulation of one input with `x_ref` (X) and `y_ref` (Y), 1st/2nd order low-pass filter and gain | `signal_sw`, `lpf_F0`, `sg_amp0` |
| **Ramp generator** | Triangle or sawtooth scan on two outputs with a fixed ratio (A and B); set from the page by period or by frequency, amplitude and offset (2.2.0) | `ramp_*` |
| **Two PIDs** | PID A and PID B, wide range of gains and time constants, integrator saturation, freeze and reset | `pidA_*`, `pidB_*`, `error_sw`, `error_offset` |
| **Lock control** | Automatic transition from scan (open loop) to lock (closed loop) at a time, a level or immediately, executed by the FPGA in one clock | `lock_control`, `lock_status`, `lock_trig_*` |
| **Re-lock / step response** | Out-of-lock detection; a step added to the control signals to measure the loop response | `rl_*`, `sf_*` |
| **Monitor** | Mean and standard deviation of the error over ~1 s | `error_mean`, `error_std` |
| **Streaming** | Continuous transfer of the two scope channels to a computer over TCP | `stream_*` |
| **Remote control** | HTTP API to read and write all the registers, make scope acquisitions and run the lock (Python client `control_finn.py`) | `/lock`, `/osc`, `/data` |

The two control signals of the App are:

```
ctrl_A = PID A out + Ramp A (+ jump A)     → usually sent to OUT1
ctrl_B = PID B out + Ramp B (+ jump B)     → usually sent to OUT2
```

## General data

| Item | Value | Source |
|---|---|---|
| Board | STEMlab 125-14 (Zynq 7010, model Z10) | `fpga/README.md` |
| Ecosystem | 2.0 (RedPitaya_OS 2.04-35 tested); FPGA loaded by `fpga.sh` with `fpgautil` | `fpga.sh`, test reports |
| FPGA clock | 125 MHz (8 ns) | `src/fpga.c` l. 50, top |
| ADC / DAC | 14 bit, 125 MS/s; signals are 14-bit signed, 8192 counts = 1 V (nominal; since 2.2.2 the display uses the calibration of the EEPROM for in1 / in2, the lock-in displays, ctrl_A / ctrl_B and out1 / out2, see [Usage.md](Usage.md#volts-in-the-display-calibration-222)) | `lock.v`, `index.html`, `src/calib.c`, `src/sig_scale.h` |
| FPGA timing | 2.1.0-rc2: WNS −0.816 ns (544 endpoints), all in paths inherited from the base App (PID A/B, LPF X/Y, scope decimator); the new logic (`lia_ref`, ADPLL, harmonic multiplier) has no negative slack. Works in practice (as the base App, whose WNS was −0.888 ns in v2.3.20). LUT 71.9 %, DSP 35/80, BRAM 20/60. Bus reads of the lock module are exact since v2.3.17 ([FPGA.md](FPGA.md#lock-module-0x40600000)) | CHANGELOG v2.1.0 (rc1, rc2) |

## Oscilloscope

The Red Pitaya 2.0 scope, fed by two internal signals chosen with `oscA_sw`/`oscB_sw` (not directly by
the ADCs). See [FPGA.md](FPGA.md#oscilloscope-0x40100000).

| Item | Value |
|---|---|
| Channels | 2 (any of: 0, in1, in2, error, ctrl_A, ctrl_B, Ramp A/B, pidA/B_in, PID A/B out, sin_ref, cos_ref, x_ref, y_ref, ext. ref (bin), Xo, Yo, PLL error, PLL locked, signal_i, out1, out2; [values](FPGA.md#oscilloscope-channels-osca_sw-oscb_sw)) |
| Memory | 16384 samples per channel; the web page gets 1024 points (`SIGNAL_LENGTH`, `src/main.h`) |
| Decimations (time range) | 1 (131 µs), 8 (1.05 ms), 64 (8.4 ms), 128 (16.8 ms), 256 (33.6 ms), 512 (67.1 ms), 1024 (134 ms), 8192 (1.07 s), 65536 (8.6 s), 524288 (68.7 s) — `src/fpga.c` l. 541-577; 20-bit decimation in the FPGA of this App |
| Trigger sources | Channel 1, Channel 2, External; modes Auto, Normal, Single; edge rising/falling |
| External trigger | Any of: pin DIO0_P, scan floor, scan ceil, start of each period of the reference ("ref. period", fundamental), out of lock, jump (step response), lock event ("Lock control trig") — `trig_sw` |
| Other | Averaging at decimation, anti-aliasing (equalization) filter bypass per channel, Raw mode (values in counts), save data as Python / Matlab / CSV |
| Web page tools | Reset zoom to the period of the trigger source (v2.3.21; 0.98 × T for T ≥ 1.5 s, v2.3.23; with Scan floor and a triangle each click alternates the whole period and the rising half 0 … T/2, 2.2.0), mouse wheel zoom on both axes / time only (SHIFT) / Y only (ALT) (v2.3.22), OscA\|OscB presets (v2.3.24): [Usage.md](Usage.md#toolbar) |
| Slow windows (≥ 1.5 s) | read while the FPGA writes them; only samples of the current acquisition are shown, never an older lap of the memory (v2.3.23, `src/worker.c`): [Usage.md](Usage.md#slow-scans) |

The time span of the 68.7 s range was verified on the board (v2.3.10, `reportes/lock-in_pid_h.md`).

## Inputs and outputs

| Item | Value |
|---|---|
| Fast inputs IN1, IN2 | 14 bit; ±1 V (LV jumper) or ±20 V (HV); the gain setting of the UI only changes the scale of the display |
| Fast outputs OUT1, OUT2 | 14 bit, ±1 V, 8192 counts = 1 V; any of 0, in1, in2, in1−in2, error, x_ref, y_ref, ext. ref (bin), cos_ref, sin_ref, PID A out, PID B out, ctrl_A, ctrl_B, aux_A, aux_B |
| Modulation added to the outputs | OUT1 + `cos_ref · mod_out1 / 2^13`, OUT2 + `cos_ref · mod_out2 / 2^13` (**both `cos_ref`** since 2.1.0; OUT2 got `sin_ref` up to 2.0.3), saturated to 14 bits; off with a negative `mod_out*` (`lock.v` l. 443-461). Amplitude ≈ `mod_out / 2` counts = `mod_out / 16384` V; max 8191 → ≈ 0.5 V. Always at the fundamental; with an external reference, after the lock of the ADPLL, it is the external reference regenerated ([below](#external-reference-adpll)) |
| `in1 − in2` | difference saturated to 14 bits |
| `aux_A`, `aux_B` | two constants (−8192..8191) usable as signals |
| Slow outputs AO0-AO3 | **not driven by the lock module in this version** (the UI shows four selectors that have no effect). See [FPGA.md](FPGA.md#other-blocks) |
| Digital I/O | DIO0_P: trigger input; DIO6_N: ramp direction output; DIO7_N: digital modulation (always 0) |

## Lock-in reference

`lock/lia_ref.v` (new in this App; it replaces `gen_mod_h.v` of `lock_in+pid_harmonic`). One 32-bit phase drives
four DDS tables (`DDS_mem.v`, 14-bit phase): the **output reference** `cos_ref` / `sin_ref` and the **local
oscillators** of the demodulation `x_ref` (in phase, X) / `y_ref` (quadrature, Y). The phase comes from the internal
NCO (`nco32.v`) or, with an external reference, from the ADPLL (`adpll*.v`) once it has locked.

```mermaid
flowchart LR
  FTW["lia_ftw"] --> NCO["NCO 32 bit<br/>(internal)"]
  EXT["DIO0_P / IN1 / IN2<br/>[ref_sw], ref_hyst"] --> BIN["ref_bin<br/>(comparator)"] --> PLL["ADPLL<br/>pll_* registers"]
  NCO --> SEL{"loc_ext?<br/>(first lock of<br/>the ADPLL)"}
  PLL --> SEL
  SEL -- "φ (32 bit)" --> FND["fundamental φ"] --> CS["cos_ref, sin_ref<br/>(out1/out2 modulation,<br/>Ext Trig ref. period)"]
  SEL -- "φ (32 bit)" --> HRM["(N+1)·φ − N·po<br/>N = lia_harm"] --> XY["x_ref = cos(… + lia_phase)<br/>y_ref = sin(… + lia_phase)"]
```

| Item | Value | Source |
|---|---|---|
| Frequency (internal) | f = `lia_ftw` · 125 MHz / $2^{32}$, steps of **0.0291 Hz**; the page accepts 0 … 62.5 MHz (`liaHzToFtw()` limits ftw to $2^{31}$), default `lia_ftw` = 1704352 → **49603.1716 Hz** (the 49.603 kHz of `lock_in+pid_harmonic`) | `lia_ref.v` header, `index.html` `[LIA REF]`, `lock.v` reset values |
| Amplitude of the references | ±4095 counts (`DDS_mem` ±8191 >>> 1), the amplitude of the tables of `gen_mod_h.v` (±4094): same modulation amplitude and same scale of X / Y as the base App | `lia_ref.v` l. 244-248 |
| Output reference | `cos_ref` (added to **out1 and out2** with *Modulation*, see [Inputs and outputs](#inputs-and-outputs)) and `sin_ref` (quadrature; only a signal for the selectors). Always at the **fundamental** f, phase not moved by the demodulation phase | `lia_ref.v`, `lock.v` l. 443-445 |
| Local oscillators | `x_ref = cos((N+1)·φ − N·po + lia_phase)`, `y_ref = sin(…)`; N = `lia_harm` (0 … 31), the *Harmonic* of the page is N+1 (1 … 32, default 1) | `lia_ref.v` l. 23-37, 190-226 |
| Harmonic (2.1.0) | the multiplication by N+1 is made on the **full 32-bit phase** (modulo $2^{32}$, shift-and-add in two registered stages) and only then truncated to the 14 bits of the tables, so the phase resolution of the harmonic is not (N+1)/16384 of a cycle. With N = 0, `x_ref == cos_ref` and `y_ref == sin_ref` on every clock (lia_phase 0). (N+1)·f above 62.5 MHz aliases (the phase is modulo $2^{32}$) | `lia_ref.v` l. 190-226; CHANGELOG v2.1.0 |
| Demodulation phase | `lia_phase` 0 … 16383 (16384 = 360°, 0.022° steps), added **after** the multiplication: it is the phase on the harmonic | `lia_ref.v` l. 235-242 |
| Ext Trig "ref. period" | one pulse per period of the **fundamental** (wrap of the phase of `cos_ref`, before `lia_phase`), not of the harmonic | `lia_ref.v` l. 228-233, `lock.v` l. 367-375 |
| Latency phase → references | 6 clk (2 of the harmonic multiplier + 4 of `DDS_mem`; 4 clk up to 2.0.3). The fundamental is delayed by the same 2 registers, so all references keep their relative timing | `lia_ref.v` header |

### External reference (ADPLL)

| Item | Value | Source |
|---|---|---|
| Sources (`ref_sw`) | 0 internal (NCO), 1 DIO0_P (2-FF synchronizer), 2 IN1, 3 IN2 (comparator with hysteresis: up at x ≥ 0, down at x < −`ref_hyst`, default 40 counts ≈ 4.9 mV) | `lia_ref.v` l. 93-120 |
| ADPLL | type II, locks an NCO of 32 bits to the **rising edges** of the binary reference; acquisition by measuring 16 periods (no pull-in, no lock on harmonics); PI with `pll_kp_sh` / `pll_ki_sh` (default 3 / 8, critical damping ki_sh = 2·kp_sh + 2); locked after 64 edges in a row with \|phase error\| < `pll_lock_thr`; holdover frequency without reference | `adpll.v` header, `adpll_lock.v` |
| Limits | f_ref ≥ ~8.4 Hz, f_ref < 125 MHz / (2·`pll_blank`) (1.95 MHz with blank 32), period ≥ ~16 clk | [FPGA.md](FPGA.md#lock-in-reference-lock_inpid_plus) (from `pruebas/DDS`) |
| Who follows the ADPLL | **all the oscillators** (`cos_ref`/`sin_ref` → out1/out2, and `x_ref`/`y_ref`), but only after the **first lock** after selecting the source (`loc_ext`, bit 8 of `pll_status`). Until then everything runs on the internal DDS (no DC step on the outputs, and the modulation keeps going out). `loc_ext` is cleared by reset, `pll_reset`, `ref_sw` = 0 or **any change** of `ref_sw` (which also resets the ADPLL, 2.0.0-rc4); it stays 1 through NO REF / re-acquisition (holdover frequency, phase jump at the next acquisition) | `lia_ref.v` l. 136-185 |
| Since 2.1.0 | the option *Output follows external reference* (`ref_out_ext`, 0x1D0) was **removed**: in 2.0.x the output could stay on the internal DDS while X / Y followed the ADPLL; now the output always follows it after the lock. `pll_status` bit 7 = bit 8; locked = **397** | CHANGELOG v2.1.0 rc1 |
| Phase at the edge | `pll_phase_off` (65536 = 360°, default −16384 = −90°): phase of the references at the rising edge of the reference, after the latencies compensated by `pll_lat_comp`. With −90°, `x_ref` (a cosine) crosses zero going up at the edge: it follows a sine on the reference input | `lia_ref.v` header, l. 196-205 |
| Phase on the harmonic (2.1.0-rc2) | the term −N·`pll_phase_off` keeps the phase of the harmonic at the edge equal to `pll_phase_off` for **any N**: with a reference sin(θ) and −90°, `x_ref` follows sin((N+1)·θ), as with N = 0 it follows sin(θ). A signal in phase with the reference gives the same demodulated phase with any *Harmonic* (simulation: within 0.01°) | `lia_ref.v` l. 196-205; CHANGELOG v2.1.0 rc2 |
| Latency compensation | `pll_lat_comp` default **184** = 11.5 clk (4 fractional bits) = 3 (`ref_bin`) + 1 (ADPLL input) + 0.5 (quantization) + 2 (harmonic multiplier, 2.1.0) + 4 (`DDS_mem`) + 1 (register before the multipliers). It was 152 (9.5 clk) up to 2.0.3; a saved config with 152 lags 2 clk (−0.58° at 100 kHz, ×(N+1) on the harmonic). It is **not** multiplied by N: it is a delay in time, whose phase scales with N+1 as the one of the signal | `lia_ref.v` header, `lock.v` l. 1107 |
| DIO0_P | 1 clk more of latency than IN1 / IN2 (4 registers to `ref_bin` instead of 3): with 184 the pin reference leaves −1 clk uncompensated (8 ns: −0.14° at 50 kHz, ×(N+1) on the harmonic); 200 would compensate it. Kept as is (decision of the user) | CHANGELOG v2.1.0 rc2 |
| Self-reference | if the external reference comes back from the App's own output (e.g. IN1 = OUT1 through the system), after the first lock the output follows the ADPLL and the loop references itself and drifts. The page then shows a red warning (see [Usage.md](Usage.md#lock-in-reference)) | `index.html` `liaPllText()`; testAgent 2.0.0-rc2 |

## Lock-in amplifier (X & Y)

`lock.v` l. 795-840 (multipliers, `LP_filter3`, gain), `lock/LP_filter3.v`. The harmonic channels F1, F2, F3 of
`lock_in+pid_harmonic` (`cos_1f/2f/3f`, `lpf_F1..3`, `sg_amp1..3`, `F1_28..F3_28`) were removed; the same can be
done by setting *Harmonic* on X & Y.

```
signal_i ─┬─ × x_ref ─ LPF A ─ LPF B (lpf_F0) ─ X_28 ─ ×2^sg_amp0 ─ sat ─ Xo
          └─ × y_ref ─ LPF A ─ LPF B (lpf_F0) ─ Y_28 ─ ×2^sg_amp0 ─ sat ─ Yo
```

| Item | Value |
|---|---|
| Input `signal_i` | in1, in2, in1−in2, cos_ref, sin_ref, x_ref, aux_A, Ramp A (cos_ref, sin_ref, x_ref through registered copies, 1 clk later, `lock.v` l. 560-562) |
| Demodulation frequency | (N+1) · f: the fundamental with *Harmonic* = 1, the harmonic N+1 otherwise (2.1.0) |
| Outputs | `Xo` (in phase with `x_ref`), `Yo` (with `y_ref`); 14-bit, saturated |
| Scale | with gain ×1 the outputs read the **amplitude** (in counts) of the component of the input in phase with each local oscillator: an input `A·x_ref/4095` gives `Xo ≈ A`, `Yo ≈ 0`. Times $2^{\mathrm{sg\_amp0}}$. Same scale as `lock_in+pid_harmonic` (references ±4095 instead of ±4094). With *Harmonic* N+1 a sine at (N+1)·f gives the same R as a sine at f with *Harmonic* 1 (`lia_ref_sim`: ±0.02 %, < 0.07 % with the other N); on the board (2.1.0-rc1) the frequencies of `x_ref` / `y_ref` with *Harmonic* 1, 2, 3, 32 and the demodulation of real 2f / 3f components of a peak were checked (`reportes/lock-in_pid_plus/2026-11-12_1203_v210rc1.md`) |
| Gain | `sg_amp0` ×1 .. ×512k (UI; register up to $2^{31}$) |
| Low-pass filter | X and Y share `lpf_F0`. Order 0 (off), 1 or 2 (cascade of identical 1st-order stages) |
| Time constants | $\tau = 8\ \mathrm{ns}\cdot 2^{14+n}$, n = 0..15 (table below) |
| R and φ | computed in the web page from X and Y: R = $\sqrt{X^2+Y^2}$, φ = atan2(Y, X) |
| Registers with more resolution | `X_28`, `Y_28` (28 bit, before the gain): `X_28 ≈ A·cos φ · 2^11` |

Low-pass filter table (`LP_filter3.v`, also the labels of the UI):

| n | τ | f = 1/(2πτ) | n | τ | f = 1/(2πτ) |
|---|---|---|---|---|---|
| 0 | 131 µs | 1.21 kHz | 8 | 33.6 ms | 4.74 Hz |
| 1 | 262 µs | 607 Hz | 9 | 67.1 ms | 2.37 Hz |
| 2 | 524 µs | 304 Hz | 10 | 134 ms | 1.19 Hz |
| 3 | 1.05 ms | 152 Hz | 11 | 268 ms | 593 mHz |
| 4 | 2.10 ms | 75.9 Hz | 12 | 537 ms | 296 mHz |
| 5 | 4.19 ms | 37.9 Hz | 13 | 1.07 s | 148 mHz |
| 6 | 8.39 ms | 19.0 Hz | 14 | 2.15 s | 74.1 mHz |
| 7 | 16.8 ms | 9.49 Hz | 15 | 4.29 s | 37.1 mHz |

To reject the modulation the cut-off frequency has to be well below the demodulation frequency (twice it is the
main component of the product; with *Harmonic* > 1 the other harmonics of the input also give products at multiples
of f, so the cut-off has to be well below f). Example: modulation at 49.6 kHz and n = 1 (607 Hz), order 2 (the test
configuration `lock_mode`).

## Ramp generator (scan)

`lock/gen_ramp.v`. The ramp is the same as in the base App; 2.2.0 only adds ways of setting it from the web page
(tabs *period* / *freq*, *Lock osc. screen*: [Usage.md](Usage.md#ramp-controller)). The relations below are those of
CHANGELOG v2.2.0, checked against a cycle model of `gen_ramp.v` (`test/ramp_ui_sim.js`) and on the RTL
(`test/ramp_mod_period_sim.sh`); in the page they are the `[RAMP CALC]` block of `index.html` (l. 3719-3945; the period, `rampPeriodCycles()`, l. 3517).

| Item | Value |
|---|---|
| Shape | triangle (`ramp_sawtooth` = 0) or sawtooth (1). `ramp_direction`: direction of the sawtooth (1: rises from low and jumps back to low; 0: jumps from low to high and falls to low). A **triangle always rises after the scan floor** (`gen_ramp.v` l. 157: `floor ? ramp_signal + 1`), whatever `ramp_direction`, which only reverses the slope at the moment it is changed (checked with the cycle model of `test/ramp_ui_sim.js` 7.1 and on the board, 2.2.0-rc3): the first half period after the Scan floor trigger is always the rise |
| Limits | `ramp_low_lim` .. `ramp_hig_lim`, −8192..8191 (±1 V, 8192 counts = 1 V); default ±5000 (±610 mV) |
| Step | the output moves one count every `ramp_step + 1` clock cycles of 8 ns (`gen_ramp.v` l. 104-105: `go` when the counter reaches `ramp_step`; step 0: every cycle) |
| Steps per period N | triangle **N = 2 · (hig − low)**; sawtooth **N = (hig − low) + 1** (the jump back is one step). One period goes from scan floor to scan floor |
| Period, frequency | **T = N · (`ramp_step` + 1) · 8 ns**, **f = 125 MHz / (N · (`ramp_step` + 1))**. E.g. ±5000, `ramp_step` = 400, triangle → 64.16 ms (test configurations, [panel](Usage.md#ramp-controller)); `ramp_step` = 187499 triangle → 30.00 s ([slow scans](Usage.md#slow-scans)); Amp. 8000 triangle, step 77 → 100.1603 Hz (board test 2.2.0-rc1) |
| Frequency range | from 125 MHz / (N · $2^{31}$) (largest step used by the page) to 125 MHz / N (step 0): for ±5000 (N = 20000, triangle) 2.9 µHz … 6.25 kHz. The resolution is that of the integer step: coarse near step 0 (e.g. Amp. 8000: 7812.5, 3906, 2604 Hz for steps 0, 1, 2) |
| Amplitude, offset (tab *freq*) | Amp. p-p = hig − low (counts; mVpp = Amp · 1000 / 8192); Offset = floor((hig + low) / 2). Inverse: low = Offset − floor(Amp / 2), hig = low + Amp (exact round trip, odd amplitudes too) (`rampAmpOffOf()` / `rampLimsOf()`, `index.html` l. 3994-4002) |
| `ramp_step` as a parameter | the C controller keeps it as a float32 (`src/main.c` l. 372) and `lock.c` writes `(int)value` (l. 285): above $2^{24}$ only the integers of a float32 reach the register (2, 4 … 128 apart). The *freq* tab only uses such steps, at most $2^{31}-128$ = 2147483520 (`ramp_step_max`, `index.html` l. 3731); since 2.2.0-rc2 the *period* tab clamps and rounds the same way. The register itself is 32 bits (`lock.v` l. 61) |
| Second output | `ramp_B = ramp_A · ramp_B_factor / 4096` (factor −4096..4096 in the UI, i.e. −1..1) |
| Triggers | "Scan floor" (low limit reached) and "Scan ceil" (high limit), for the scope and for the time trigger of the lock (`gen_ramp.v` l. 173-174) |
| Enable | runs while `ramp_enable` (Ramp panel, "Scan enable" checkbox) **and** the ramp enable of the lock control ("Scan enable" button) are on; `ramp_reset` holds it at 0 |
| Digital output | ramp direction on DIO6_N |

Web page tools of the ramp (2.2.0; details in [Usage.md](Usage.md#ramp-controller)):

| Tool | What it does |
|---|---|
| Tab *period* | `ramp_step`, hig / low limits in machine units (wheel ±1, SHIFT ×10, CTRL ×100, both ×1000); τ / f of the whole period shown below. *Ramp period* also takes the whole period with a unit (`10 ms`, `0.5 s`; `s`, `seg`, `ms`, `us`): the step of the nearest T = N · (step + 1) · 8 ns, sent with Enter / leaving the field, 0 … 2147483520 (2.2.0-rc2) |
| Tab *freq* | **Frequency** (Hz, or `2.5 kHz`, `500 mHz`, `1e3`): the step of the nearest reachable frequency; wheel ±1 / 10 / 100 / 1000 Hz (none / SHIFT / CTRL / both) from the nominal frequency, or one step of the register where the step can not move that little. **Amp. p-p**, **Offset**: counts or `mV` / `V`; changing the amplitude (or the waveform) keeps the nominal frequency |
| *Lock osc. screen* | scope on Scan floor (External, Normal); window 0 … T/2 (the rise) with a triangle, 0 … T (0.98 T for T ≥ 1.5 s) with a sawtooth; a time zoom of the plot sets new ramp limits (the values of the rise / of the sawtooth at the ends of the zoomed window) at the same frequency of the whole period. Not saved in the configs |

## Error signal and PIDs

`lock.v` l. 570-591 and 930-1025, `lock/lock_pid_block.v`.

The **error** is one of 0, Xo, Yo, in1, in1−in2, minus `error_offset` (the old F1o..F3o selections, 3..5, give 0).
Each PID can take the error or one of the other signals of `pidX_sw` (Xo, Yo, signal_i, Ramp A, in1−in2, in1, in2,
aux_A, aux_B, cos_ref, sin_ref; [values](FPGA.md#selector-values)).

PID equation, with e = `sp − in` (the sign of the gains selects the sign of the feedback):

```
out = kp·e / 2^P  +  Σ(ki·e) / 2^I  +  kd·(slope of e) / 2^6
```

| Item | Value | Notes |
|---|---|---|
| `kp`, `ki`, `kd`, `sp` | −8192..8191 | 14-bit signed |
| Proportional divider P (PSR) | /1, /8, /64, /1024, /4096 | default /1024 (`kp` = 1024 → gain 1) |
| Integrator (ISR) | $2^I$, I = 0,3,6,10,13,16,20,23,26,30 → UI labels 8 ns, 64 ns, 512 ns, 8 us, 65 us, 524 us, 8 ms, 67 ms, 537 ms, 9 s (the "65 us" label said "6 us" up to v2.3.14) | characteristic time $\tau_i = 8\ \mathrm{ns}\cdot 2^I/\lvert k_i\rvert$; default I = 26 (537 ms) |
| Derivative (DSR) | slope over averages of $2^D$ samples, D = 0,3,6,10,13,16 → UI 7.5 ns .. 491.5 µs | $\tau_d = 7.5\ \mathrm{ns}\cdot 2^D\cdot\lvert k_d\rvert$ (UI formula) |
| Integrator saturation (SAT) | integral term limited to $\pm 2^{\mathrm{SAT}}$ counts: ±122 µV (0) .. ±1 V (13) | default 13 |
| Output | sum saturated to 14 bits (±1 V) | |
| Controls | integrator reset, freeze output, freeze integrator (`pidX_ctrl`) | also frozen during a step (`sf_config`) |
| Enable | the output is forced to 0 and the integrator reset while the PID is disabled by the lock control | `lock.v` l. 973 |

Example (test configuration `lock_mode`): PID A, kp = −250 with /1024 → −0.244; ki = −20 with 537 ms →
τ_i = 26.8 ms (seen in the [PID panel](Usage.md#pids-modules)).

## Lock control (auto-lock)

The lock sequence runs in the FPGA (`lock/lock_ctrl.v`, since v2.3.13). Full design:
[`lock_control.md`](../lock_in+pid_plus/doc/lock_control.md).

| Item | Value |
|---|---|
| States | OFF (IDLE) → ARMED → LOCKED |
| In IDLE / ARMED | ramp, PID A, PID B follow the manual enables ("Scan enable", "PID A enable", "PID B enable") |
| In LOCKED | they follow the "config" enables (usually: ramp off, PID A on) |
| Requests | Lock Now (immediate), Trigger Lock (arm, lock on the trigger) |
| Triggers | **Time**: `lock_trig_time` ticks (8 ns) after the scan floor, 0..$2^{32}-1$ (up to 34.36 s; 32-bit counter since v2.3.15, it was 17.18 s; since v2.3.23 the counter saturates and the time trigger only fires after a floor of a running ramp, [FPGA.md](FPGA.md#lock-control-auto-lock)); **Level**: a signal crosses `lock_trig_val` upwards or downwards; **Level+time**: level crossing after the time |
| Latency | the change happens in the same clock tick as the trigger (8 ns); since v2.3.19 a lock-in output used as signal for trigger is itself 16 ns later than before ([`lock_latency.md`](../lock_in+pid_plus/doc/lock_latency.md)) |
| Status | `lock_status`: armed, locked, effective enables, count of locks |
| Capture | the lock event is a scope trigger source ("Lock control trig"); the web page uses it to capture the closing of the loop ([`lock_capture.md`](../lock_in+pid_plus/doc/lock_capture.md)) |

Measured on the board with the base App `lock_in+pid_harmonic` against a simulated peak (`dummy_simulator` on a
second Red Pitaya, LOCK MODE procedure of `test_files/lock_test.md`, v2.3.11 to v2.3.17;
`reportes/lock-in_pid_h_lock_test/`). The lock control is the same in this App; with `lock_in+pid_plus` the LOCK MODE
test gave LOCKED with error 0.4 ± 29.2 counts (3.6 mV rms, 2.0.0-rc4) and −1.5 ± 26.6 counts (3.2 mV rms, 2.1.0-rc1,
with Demod. phase 90° to compensate a change of the bench) (`reportes/lock-in_pid_plus/`):

| Metric | Value |
|---|---|
| Time from the request (POST) to ARMED | 17 ms (the controller waits for the scope to be armed) |
| ARMED → LOCKED | 5-47 ms (first sweep after arming, time trigger at 16.58 ms; 16.9 ms in v2.3.14, 26 / 47 ms in v2.3.17) |
| Captures of the lock in the scope with Capture Lock | 16/16 |
| Signal at the lock point | IN1 = 1.01–1.03 × the peak |
| Error while locked | mean ≈ 0, std ≈ 27 counts ≈ 3.3 mV with kp = −250 (v2.3.24, [Monitor](Usage.md#lock-control)); ≈ 7–8 mV with the kp = −500 used up to 2026-10-12 |
| Longest lock observed | 4 h 10 min without losses (level trigger) |

## Re-lock and step response

- **Re-lock** (`rl_*`): "out of lock" = `|error| > rl_error_threshold` and/or `signal < rl_signal_threshold`
  (signal: in1, in2, in1−in2, aux_A, aux_B), debounced (`lock/lock_debounce.v`). It is a scope trigger
  source, and with re-lock enabled the ramp generator switches to a search around the current point
  (`lock/gen_ramp_relock.v`). `rl_state` is not implemented (reads 0). The behaviour of the search has not
  been tested on the 2.0 version: **a confirmar**.
- **Step response** (`sf_*`): "Start Step Responce" adds `sf_jumpA`/`sf_jumpB` to `ctrl_A`/`ctrl_B`
  $2^{16}$ ticks (524 µs) after the start (`jump_control`, N = 16), and can freeze the outputs or integrators
  of the PIDs during the step. "Jump trigger" is a scope trigger source. Not tested on 2.0: **a confirmar**.

## Monitor

`error_mean` and `error_std` are computed in the FPGA over $2^{27}$ ticks (1.074 s) and shown in the Monitor
panel in counts (`src/lock.c` l. 440-442).

## Streaming

`c/streaming` (started by the "Prepare Streaming" button) waits for `stream_cmd = 1` and then runs
`c/stream_tcp_osc_cmd`, which reads the scope memory continuously and sends both channels to
`stream_ip:stream_port` over TCP. A receiver is in `resources/streaming/` (instructions in
`resources/README.md`).

| Rate (`stream_rate` = decimation) | Result on the board (v2.3.10) |
|---|---|
| 64 (1.95 MS/s) | not sustainable: 1.63 MS/s, ~17 % of the samples lost (counted) |
| 128 (0.98 MS/s) | 976.5 kS/s, 0 duplicates in 311 M samples (318 s) |
| 256 .. 65536 | sustainable |

## Remote control

- **HTTP** (recommended): `http://rp-XXXXXX.local/lock_in+pid_plus/lock` and `.../osc` read and write
  the registers of the lock module and of the scope, and read the scope memory; `POST /data` stops or restarts
  the scope of the C controller. Python client `resources/remote_control/http_version/control_finn.py`
  (triggered acquisitions on the 2.0 scope, PID / ramp / lock-in / lock helpers, host name resolved once, minimal
  `POST /data`; for this App also `set_freq_hz()`, `set_phase()`, `set_reference()`, `get_pll()` and, since 2.1.0,
  `set_harmonic()` / `get_harmonic()`). See [Remote.md](Remote.md).
- **On the board**: `c/lock`, `c/osc` and the Python scripts of `py/` (e.g. `lock_from_registers.py`).
- **SSH** version (`resources/remote_control/shh_version`): deprecated, kept for specific cases.
