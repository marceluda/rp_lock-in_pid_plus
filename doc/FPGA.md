# FPGA register map

Register map of the FPGA design of `lock_in+pid_plus` **v2.1.0** (branch `master`, Vivado 2020.1,
RedPitaya-FPGA project `v0.94`, model Z10 / STEMlab 125-14). The map is the one of `lock_in+pid_harmonic` v2.3.30
with the registers of the harmonic generator and of F1..F3 removed (holes that read 0, the other addresses do not
move) and the registers of the new lock-in reference at 0x18C–0x1D4
([Lock-in reference](#lock-in-reference-lock_inpid_plus)).

All registers are 32-bit words on the AXI general purpose bus of the Zynq, accessed from Linux through
`/dev/mem` (the C controller, the `c/lock` and `c/osc` tools, `py/hugo.py`). Every block is acknowledged
on the bus; unused addresses read 0.

- [Memory map of the blocks](#memory-map-of-the-blocks)
- [Number formats](#number-formats)
- [Lock module (0x40600000)](#lock-module-0x40600000)
  - [Bit fields](#bit-fields)
  - [Lock-in reference](#lock-in-reference-lock_inpid_plus) (`lia_*`, `ref_*`, `pll_*`; [`pll_status`](#pll_status-0x1b8))
  - [Selector values](#selector-values)
- [Oscilloscope (0x40100000)](#oscilloscope-0x40100000)
- [Other blocks](#other-blocks)
- [Register description files (`lock.txt`, `osc.txt`)](#register-description-files-locktxt-osctxt)
- [Differences found between the files and the RTL](#differences-found-between-the-files-and-the-rtl)

Related documents: [App.md](App.md) (what each instrument does, with ranges in physical units),
[Structure.md](Structure.md) (how the registers are connected inside the FPGA), [Remote.md](Remote.md)
(how to read and write them over HTTP), and the design notes of the lock control
[`lock_control.md`](../lock_in+pid_plus/doc/lock_control.md) and of the lock capture
[`lock_capture.md`](../lock_in+pid_plus/doc/lock_capture.md).

## Memory map of the blocks

Source: `lock_in+pid_plus/fpga/README.md` and `fpga/prj/v0.94/rtl/red_pitaya_top.sv` (`sys[0..7]`).

| Base address | Size used | Block | Notes |
|---|---|---|---|
| `0x40000000` | — | Housekeeping (`red_pitaya_hk`, 2.0 version) | ID, LEDs, expansion connector, CAN enable. Not used by the App. |
| `0x40100000` | `0x30000` | **Oscilloscope** (`rp_scope_com`, Red Pitaya 2.0 scope with changes of this App) | Inputs = lock `osc1`/`osc2`; external trigger = lock `trigger`. Sample buffers at `+0x10000` (ch A) and `+0x20000` (ch B), 16384 words each. |
| `0x40200000` | — | (ASG removed) | `sys_bus_stub_ok`: acknowledged, no error, reads 0 |
| `0x40300000` | — | (PID removed) | `sys_bus_stub_ok`: acknowledged, no error, reads 0 |
| `0x40400000` | — | AMS / XADC | The PDM registers `0x40400020..2C` are readable but have no effect: the slow outputs are driven by the lock module (`red_pitaya_top.sv` l. 416-428) |
| `0x40500000` | — | Daisy chain | Not used by the App |
| `0x40600000` | `0x18C` (99 words) | **Lock module** (`lock.v`) | This App |

## Number formats

- The Red Pitaya fast ADCs and DACs are 14-bit. Inside the lock module almost every signal is a **14-bit
  two's complement integer**: `-8192 .. 8191`, where **8192 counts = 1 V** at the fast analog outputs and
  at the inputs in LV (±1 V) jumper setting (`index.html` uses `value/8192` V everywhere).
- Signed registers are **sign-extended to 32 bits on read** (e.g. `{ {18{x[13]}}, x }`), so they read as
  normal `int32`. On write, only the low `N` bits are taken (`sys_wdata[N-1:0]`), so writing a negative
  `int32` sets the right two's complement value.
- Unsigned registers read with zero padding.
- Clock: 125 MHz (`adc_clk`, 8 ns per tick). All times below are in ticks of 8 ns.

## Lock module (0x40600000)

Sources: the bus decoder of `fpga/prj/v0.94/rtl/lock.v` (block `[FPGA MEMORY DOCK]`, l. 1014-1315: reset
values l. 1023-1089, writes l. 1091-1191, reads l. 1212-1311; v2.3.24), declarations l. 57-126 (bus-read
copies l. 220-225), and
`lock_in+pid_plus/c/lock.txt`. Absolute address = `0x40600000 + offset`. Index = `offset / 4` (the
index used by `c/lock`, `py/hugo.py` and `lock.txt`).

Column legend: **RW** read/write, **R** read only (writes ignored). **Bits** = width of the FPGA register.
**s/u** = signed / unsigned. **Range** = range of meaningful values (from `lock.txt`, corrected where the
RTL says otherwise, see the notes; since v2.3.15 `lock.txt` agrees with the RTL). **Reset** = value after the
FPGA is loaded (reset of `lock.v`).
"Frozen by `read_ctrl[0]`" means that the value read is a copy that stops updating while
`read_ctrl[0] = 1`, so that several registers can be read at the same instant.

Bus reads (v2.3.17): `sys_rdata` only changes while a read is requested (`sys_ren`) and then holds its
value. The PS side of the bus (`sys_bus_cdc`, clock `fclk[0]`) takes it some cycles after `sys_ack`,
asynchronously to `adc_clk`; up to v2.3.16 `sys_rdata` was reloaded on every cycle, and ~2-3 % of the reads
of a signal that changes on every cycle (`in1`, `oscA` showing `in1`) returned a mix of the bits of two
values (e.g. `0x0118c9c1`). The read-only signals that are wires (`in1`, `in2`, `out1`, `out2`, `oscA`,
`oscB`, `pidA_in`, `pidA_out`, `pidB_in`, `pidB_out`, `ramp_A`, `ramp_B`, `sin_ref`..`cos_3f`, `error_mean`,
`error_std`, `lock_status`) are read from registered copies (`<name>_rd`, not frozen by `read_ctrl[0]`), so
the read multiplexer only has registers at its inputs. The real-time logic does not use them. While a read is
requested (`sys_ren`, 2 clocks with the address already stable) the `_rd` copies and the `_reg` copies of
`read_ctrl[0]` hold their value (the value read is the one of the clock before the request), so every input of
`sys_rdata` is stable for 2 clocks: `prj/v0.94/sdc/red_pitaya.xdc` has a 2-cycle multicycle constraint to
`i_lock/sys_rdata_reg` (l. 82-83). Same kind of fix as the one of the scope `sys_rdata` in v2.3.10. Test:
`test/lock_bus_read_sim.sh` (simulation: 4000/4000 unstable reads with the `lock.v` of v2.3.16, 0 with v2.3.17).
On the board (v2.3.17-34): 0 bad reads of `in1`/`oscA` in 2000 `monitor` reads per condition and in $8\cdot 10^{6}$ dense
reads; out1, ctrl_A, pidA_in/out, ramp_A, error, references, in2, oscB, signal_i consistent; X/Y frozen by
`read_ctrl[0]` identical in 2000 reads (`reportes/lock-in_pid_h.md`, v2.3.17). Before v2.3.17 the only affected
registers seen were `in1` (0xD4) and `oscA` showing `in1` (0xE4); the bus design also changed the timing
report: worst path to `sys_rdata` −10.035 ns → +1.892 ns, design WNS −10.035 → −8.954 ns (CHANGELOG v2.3.17).

### Scope, trigger and outputs

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x000` | 0 | `oscA_sw` | RW | 5 | u | 0..24 | 1 (in1) | Signal sent to oscilloscope channel A (1). See [selector values](#oscilloscope-channels-osca_sw-oscb_sw). |
| `0x004` | 1 | `oscB_sw` | RW | 5 | u | 0..24 | 2 (in2) | Signal sent to oscilloscope channel B (2). |
| `0x008` | 2 | `osc_ctrl` | RW | 2 | u | 0..3 | 3 | `[0]` bypass the equalization ("anti-aliasing") filter of scope ch 1, `[1]` the same for ch 2. |
| `0x00C` | 3 | `trig_sw` | RW | 8 | u | 0..255 (mask) | 0 | Mask of signals that make the **external trigger** of the scope. See [`trig_sw` bits](#trig_sw-0x00c). |
| `0x010` | 4 | `out1_sw` | RW | 4 | u | 0..15 | 0 | Signal sent to fast output OUT1. See [selector values](#fast-outputs-out1_sw-out2_sw). |
| `0x014` | 5 | `out2_sw` | RW | 4 | u | 0..15 | 0 | Signal sent to fast output OUT2. |

### Lock control (auto-lock)

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x018` | 6 | `lock_control` | RW | 11 | u | 0..2047 | 1148 (`0x47C`) | Command + configuration of the lock state machine. Never modified by the FPGA (v2.3.13). See [bit fields](#lock_control-0x018). |
| `0x01C` | 7 | `lock_status` | R | 16 | u | 0..65535 | — | State of the lock (v2.3.13, replaced `lock_feedback`). See [bit fields](#lock_status-0x01c). |
| `0x020` | 8 | `lock_trig_val` | RW | 14 | s | -8192..8191 | 0 | Threshold of the **level** trigger, compared with the signal selected by `lock_trig_sw`. |
| `0x024` | 9 | `lock_trig_time` | RW | 32 | u | 0..$2^{32}-1$ (34.36 s) | 0 | Delay of the **time** trigger, in ticks of 8 ns counted from the last scan floor (`ramp_floor_trig`). See the note below the table. |
| `0x028` | 10 | `lock_trig_sw` | RW | 4 | u | 0..15 | 0 | Signal used by the level trigger. See [selector values](#lock-trigger-signal-lock_trig_sw). |
| `0x02C` | 11 | `rl_error_threshold` | RW | 13 | u | 0..8191 | 0 | Re-lock: out of lock when `|error| > rl_error_threshold`. |
| `0x030` | 12 | `rl_signal_sw` | RW | 3 | u | 0..7 | 0 | Re-lock: signal compared with `rl_signal_threshold` (0 in1, 1 in2, 2 in1−in2, 3 aux_A, 4 aux_B, 5..7 → 0). |
| `0x034` | 13 | `rl_signal_threshold` | RW | 14 | s | -8192..8191 | 0 | Re-lock: out of lock when `signal < rl_signal_threshold`. |
| `0x038` | 14 | `rl_config` | RW | 3 | u | 0..7 | 0 | Re-lock: `[0]` enable error threshold, `[1]` enable signal threshold, `[2]` relock reset. |
| `0x03C` | 15 | `rl_state` | R | 5 | u | 0..0 | — | **Always reads 0** (`lock.v` l. 145, `assign rl_state = 5'b0`; `lock.txt` 0..0 since v2.3.15). Intended: `[state, signal_fail, error_fail, locked]`. |
| `0x040` | 16 | `sf_jumpA` | RW | 14 | s | -8192..8191 | 0 | Step-response measurement: value added to `ctrl_A` during the step. |
| `0x044` | 17 | `sf_jumpB` | RW | 14 | s | -8192..8191 | 0 | Same for `ctrl_B`. |
| `0x048` | 18 | `sf_config` | RW | 5 | u | 0..31 | 0 | Step response: `[0]` start, `[1]` freeze PID A output, `[2]` freeze PID A integrator, `[3]` freeze PID B output, `[4]` freeze PID B integrator (during the step). |

Note on `lock_trig_time` (v2.3.15): the counter and the comparator of `lock/lock_ctrl.v` are 32 bits (l. 87-99,
139, 151); up to v2.3.14 they were 31 bits, so values ≥ $2^{31}$ aliased to `value − 2³¹` and the counter wrapped at
17.2 s. Since v2.3.23 the counter saturates at $2^{32}-1$ instead of wrapping, and the time trigger (and the level
after time) only fires while `cnt_ok` = 1: the counter measures the time from a floor of a ramp that has been
running since then (cleared while the effective ramp enable or the ramp generator, `ramp_run`, is off; set at the
next floor; l. 101-115). A request armed after the ramp was stopped waits for the next floor. Written through the bus (`/lock`, `c/lock`) the value is exact (3000000000 and 4294967295 read back
unchanged on the board). The C controller keeps its parameters as `float` (`src/main.h`), so a value written
from the web page goes through float32: it is converted to the register with saturation
(`lock_float_to_u32()`, `src/lock.c` l. 38 and 243), but above $2^{24}$ ticks (134 ms) it is rounded to the float32
grid (steps of 2 to 256 ticks; error ≤ 128 ticks ≈ 1 µs at 34 s; e.g. "19 s" = 2375000000 → 2375000064). The
read-back to the page is also a float (`src/lock.c` l. 407): 0xFFFFFFFF comes back as $2^{32}$, and the page clamps it
to 4294967295 (v2.3.16). If the page later rewrites the lock registers it writes its rounded copy.

### Lock-in amplifier

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x04C` | 19 | `signal_sw` | RW | 3 | u | 0..7 | 0 (in1) | Input of the lock-in (`signal_i`). See [selector values](#lock-in-input-signal_sw). |
| `0x050` | 20 | `signal_i` | R | 14 | s | -8192..8191 | — | Lock-in input. Frozen by `read_ctrl[0]`. |
| `0x054` | 21 | `sg_amp0` | RW | 5 | u | 0..31 (UI: 0..19) | 0 | Gain of `Xo`, `Yo`: $\times 2^{\mathrm{sg\_amp0}}$. |
| `0x058`..`0x060` | 22..24 | — | | | | | | Hole, reads 0 (`sg_amp1..3`, gains of F1o..F3o of `lock_in+pid_harmonic`). |
| `0x064` | 25 | `lpf_F0` | RW | 6 | u | 0..63 | 32 | Low-pass filter of X and Y: `[3:0]` time constant, `[5:4]` order. See [bit fields](#lpf_f0-0x064). |
| `0x068`..`0x070` | 26..28 | — | | | | | | Hole, reads 0 (`lpf_F1..3` of `lock_in+pid_harmonic`). |
| `0x074` | 29 | `error_sw` | RW | 3 | u | 0..7 | 0 | Signal used as `error`. See [selector values](#error-signal-error_sw). |
| `0x078` | 30 | `error_offset` | RW | 14 | s | -8192..8191 | 0 | Subtracted from the selected signal: `error = sel − error_offset` (no saturation, 14-bit wrap; `lock.v` l. 570-573). |
| `0x07C` | 31 | `error` | R | 14 | s | -8192..8191 | — | Error signal. Frozen by `read_ctrl[0]`. |
| `0x080` | 32 | `error_mean` | R | 32 | s | int32 | — | Sum of `error` over $2^{27}$ ticks (1.074 s) / $2^{9}$. Mean in counts = `error_mean / 2^18` (`src/lock.c` l. 440). |
| `0x084` | 33 | `error_std` | R | 32 | s | int32 | — | Sum of `|error|²` over $2^{27}$ ticks / $2^{22}$. Mean square = `error_std / 32`; std = $\sqrt{\mathrm{mean\ square}-\mathrm{mean}^2}$ (`src/lock.c` l. 441-442). |
| `0x088` | 34 | `mod_out1` | RW | 14 | s | -1..8191 | −1 | Amplitude of the modulation (`cos_ref`) added to OUT1. **Negative = off.** Added amplitude ≈ `mod_out1 / 2` counts (see [App.md](App.md#inputs-and-outputs)). |
| `0x08C` | 35 | `mod_out2` | RW | 14 | s | -1..8191 | −1 | Same for OUT2, also with **`cos_ref`** since 2.1.0 (`sin_ref` up to 2.0.3; `lock.v` l. 443-445). |
| `0x090`, `0x094` | 36, 37 | — | | | | | | Hole, reads 0 (`gen_mod_phase`, `gen_mod_hp` of `lock_in+pid_harmonic`; the frequency is `lia_ftw`, 0x18C). |
| `0x0C0` | 48 | `sin_ref` | R | 14 | s | ±4095 | — | Output reference, sine (quadrature), fundamental. |
| `0x0C4` | 49 | `cos_ref` | R | 14 | s | ±4095 | — | Output reference, cosine (the modulation of out1 / out2), fundamental. |
| `0x0C8`..`0x0D0` | 50..52 | — | | | | | | Hole, reads 0 (`cos_1f`, `cos_2f`, `cos_3f`). |
| `0x0EC` | 59 | `X_28` | R | 28 | s | $\pm 2^{27}$ | — | Demodulated in-phase component (with **`x_ref`**, `lock.v` l. 804-822), before `sg_amp0`. Frozen by `read_ctrl[0]`. |
| `0x0F0` | 60 | `Y_28` | R | 28 | s | $\pm 2^{27}$ | — | Demodulated quadrature component (with **`y_ref`**). Frozen. |
| `0x0F4`..`0x0FC` | 61..63 | — | | | | | | Hole, reads 0 (`F1_28`..`F3_28`). |

The 28-bit outputs scale as `X_28 ≈ A · 2^11`, where `A` is the amplitude (in counts) of the component of
`signal_i` in phase with `x_ref` (references ±4095 ≈ $2^{12}$, products shifted; `lock.v` l. 795-823; the same factor is
used by `control_finn.py` `get_XY()`: `V = X_28 / 2^11 / 8192`). With *Harmonic* N+1 that is the component at
(N+1)·f.

### Lock-in reference (lock_in+pid_plus)

`lock/lia_ref.v` (new in v0.9.0; harmonic and single oscillator selection in v2.1.0). It replaces `gen_mod_h.v` of
`lock_in+pid_harmonic`: the registers `gen_mod_phase` / `gen_mod_hp` (0x90, 0x94), `cos_1f..3f` (0xC8–0xD0),
`sg_amp1..3` (0x58–0x60), `lpf_F1..3` (0x68–0x70) and `F1_28..F3_28` (0xF4–0xFC) no longer exist (holes that read 0).
What each register does, in physical units: [App.md](App.md#lock-in-reference). Writes `lock.v` l. 1198-1216, reads
l. 1323-1341, reset values l. 1099-1110; ranges of `c/lock.txt` (indices 99..117).

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x18C` | 99 | `lia_ftw` | RW | 32 | u | 0..$2^{32}-1$ (page and `control_finn`: 0..$2^{31}$) | 1704352 | Frequency of the internal reference: f = ftw · 125 MHz / $2^{32}$ (0.0291 Hz steps; reset 49603.1716 Hz). The C controller keeps it as two 16-bit parameters `lock_lia_ftw_hi` / `_lo` (its parameters are `float`). |
| `0x190` | 100 | `lia_phase` | RW | 14 | u | 0..16383 | 0 | Phase of `x_ref` / `y_ref` (16384 = 360°), added **after** the multiplication by N+1: it is the phase on the harmonic. Does not move `cos_ref` / `sin_ref`. |
| `0x194` | 101 | `ref_sw` | RW | 2 | u | 0..3 | 0 | Reference: 0 internal DDS, 1 DIO0_P, 2 IN1, 3 IN2 (1..3: through the ADPLL). Any change resets the ADPLL for one clock (2.0.0-rc4). |
| `0x198` | 102 | `ref_hyst` | RW | 13 | u | 0..8191 | 40 | Hysteresis of the IN1 / IN2 comparator: up at x ≥ 0, down at x < −`ref_hyst` (ADC counts). |
| `0x19C` | 103 | `pll_reset` | RW | 1 | u | 0..1 | 0 | ADPLL reset (held while 1; the page writes 1 and, 300 ms later, 0). |
| `0x1A0` | 104 | `pll_kp_sh` | RW | 5 | u | 0..31 | 3 | Proportional gain $k_p = 2^{-\mathrm{kp\_sh}}$. |
| `0x1A4` | 105 | `pll_ki_sh` | RW | 5 | u | 0..31 | 8 | Integral gain $k_i = 2^{-\mathrm{ki\_sh}}$ (critical damping: ki_sh = 2·kp_sh + 2). |
| `0x1A8` | 106 | `pll_phase_off` | RW | 16 | s | −32768..32767 | −16384 | Phase of the references at the rising edge of the reference (65536 = 360°; −90°: `x_ref` follows a sine). Since 2.1.0-rc2 also the phase of the harmonic at the edge, for any N. |
| `0x1AC` | 107 | `pll_lat_comp` | RW | 10 | u | 0..1023 | **184** | Latency compensated, clk with 4 fractional bits (184 = 11.5 clk; **152** = 9.5 clk up to 2.0.3, 2 clk less of latency). Not multiplied by N. |
| `0x1B0` | 108 | `pll_lock_thr` | RW | 15 | u | 0..32767 | 1024 | Locked when \|phase error\| < `pll_lock_thr` for 64 edges in a row (65536 = 360°; 1024 = 5.6°). |
| `0x1B4` | 109 | `pll_blank` | RW | 8 | u | 0..255 | 32 | Changes of the reference ignored for this many clk after each accepted change (must be < half a period). |
| `0x1B8` | 110 | `pll_status` | R | 9 | u | 0..511 | — | State of the ADPLL, see [bit fields](#pll_status-0x1b8). Locked and followed: **397**. |
| `0x1BC` | 111 | `pll_ftw` | R | 32 | u | 0..$2^{32}-1$ | — | Frequency measured by the ADPLL: f = ftw · 125 MHz / $2^{32}$ (in NO REF: the holdover frequency). |
| `0x1C0` | 112 | `pll_err` | R | 16 | s | ±32768 | — | Phase error at the last edge (65536 = 360°). |
| `0x1C4` | 113 | `pll_period` | R | 24 | u | 0..$2^{24}-1$ | — | Measured period of the reference (clk; max 134 ms). |
| `0x1C8` | 114 | `x_ref` | R | 14 | s | ±4095 | — | Local oscillator in phase (demodulation of X). |
| `0x1CC` | 115 | `y_ref` | R | 14 | s | ±4095 | — | Local oscillator in quadrature (demodulation of Y). |
| `0x1D0` | 116 | — | | | | | | **Hole, reads 0** (2.1.0). It was `ref_out_ext` ("Output follows external reference", 2.0.0-rc3 .. 2.0.3), removed: `reserved_1D0[1]` in `lock_reg_t` of `src/`. A write is ignored. |
| `0x1D4` | 117 | `lia_harm` | RW | 5 | u | 0..31 | 0 | **(2.1.0)** N, harmonic of the demodulation: `x_ref` / `y_ref` at (N+1) · f (0 = fundamental … 31 = ×32). The page shows N+1 (*Harmonic*, 1..32). With N = 0, `x_ref` == `cos_ref` and `y_ref` == `sin_ref`. |

Phases (`lia_ref.v` l. 23-37, 190-226), with φ the 32-bit phase of the internal NCO or of the ADPLL (once `loc_ext` = 1):

```
cos_ref = cos(φ),                         sin_ref = sin(φ)                       (fundamental; out1/out2 modulation)
x_ref   = cos((N+1)·φ − N·po + lia_phase), y_ref   = sin((N+1)·φ − N·po + lia_phase)
po      = {pll_phase_off, 16'h0} with the ADPLL (loc_ext = 1), 0 with the internal reference   (2.1.0-rc2)
```

The multiplication by N+1 is done on the 32 bits of the phase (modulo $2^{32}$) and then truncated to the 14 bits of
`DDS_mem`. Latency from the phase to the four references: 6 clk (4 up to 2.0.3); the fundamental is delayed by the same
2 registers as the harmonic, so with N = 0 `x_ref` = `cos_ref` on every clock. `pll_lat_comp` 184 compensates it for
IN1 / IN2; the DIO0_P reference has 1 clk more (4 registers to `ref_bin`), so with the pin 1 clk (8 ns) stays
uncompensated (200 would compensate it; kept at 184 by decision of the user, CHANGELOG v2.1.0 rc2).

#### `pll_status` (0x1B8)

`{loc_ext, loc_ext, n_reacq[2:0], state[1:0], ref_lost, locked}` (`lia_ref.v` l. 185, `adpll.v`).

| Bit | Name | Meaning |
|---|---|---|
| 0 | `locked` | \|phase error\| < `pll_lock_thr` for 64 edges in a row |
| 1 | `ref_lost` | no edge in 2 periods (NO REF): the ADPLL measures again, its NCO keeps the holdover frequency |
| 3:2 | `state` | 0 MEAS, 1 DIV, 2 ALIGN, 3 TRACK |
| 6:4 | `n_reacq` | re-acquisitions (8 edges in a row with a period out of ±1/8), saturates at 7; cleared by a reset / change of `ref_sw` |
| 7 | `loc_ext` | **= bit 8 since 2.1.0** (it was `out_ext`: out1/out2 on the ADPLL, only with `ref_out_ext` = 1) |
| 8 | `loc_ext` | the oscillators (`cos_ref`/`sin_ref` → out1/out2, and `x_ref`/`y_ref`) follow the ADPLL. Set at its first lock after selecting the source; cleared by reset, `pll_reset`, `ref_sw` = 0 or a change of `ref_sw` |

Examples: 397 = 0x18D = followed, TRACK, locked (it was 269 / 397 in 2.0.x with *Output* internal / follows); 2 = NO
REF without a lock yet (internal DDS). `worker.c` uses bit 8 for the Ext Trig "ref. period" of Reset zoom.

Selectors that changed with respect to `lock_in+pid_harmonic` ([tables](#selector-values)): scope 14 `x_ref`, 15 `y_ref`,
16 binary external reference, 19 ADPLL error / 4, 20 ADPLL locked, 21 0; out1_sw / out2_sw 5 `x_ref`, 6 `y_ref`, 7
binary reference; signal_sw 5 `x_ref`; error_sw / pidX_sw / lock_trig_sw 3..5 = 0; trig_sw bit 3 = period of the
fundamental of the reference. Limits of the ADPLL (`pruebas/DDS`): f_ref ≥ ~8.4 Hz, f_ref < 125 MHz/(2·blank) (1.95 MHz
with blank 32), P ≥ ~16 clk.

### Ramp (scan)

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x098` | 38 | `ramp_A` | R | 14 | s | -8192..8191 | — | Ramp output A. |
| `0x09C` | 39 | `ramp_B` | R | 14 | s | -8192..8191 | — | Ramp output B = `ramp_A · ramp_B_factor / 4096`. |
| `0x0A0` | 40 | `ramp_step` | RW | 32 | u | 0..$2^{32}-1$ | 0 | Ticks per ramp step **minus one**: each value of the ramp lasts `ramp_step + 1` ticks. |
| `0x0A4` | 41 | `ramp_low_lim` | RW | 14 | s | -8192..8191 | −5000 | Lower limit of the ramp ("scan floor"). |
| `0x0A8` | 42 | `ramp_hig_lim` | RW | 14 | s | -8192..8191 | 5000 | Upper limit of the ramp ("scan ceil"). |
| `0x0AC` | 43 | `ramp_reset` | RW | 1 | u | 0..1 | 0 | 1 = hold the ramp at 0 (written as `|sys_wdata`: any non-zero value is 1). |
| `0x0B0` | 44 | `ramp_enable` | RW | 1 | u | 0..1 | 0 | Ramp enable ("Scan enable" of the Ramp panel). The ramp runs only if this **and** the effective ramp enable of `lock_control` are 1. |
| `0x0B4` | 45 | `ramp_direction` | RW | 1 | u | 0..1 | 0 | Direction of the sawtooth (1 rising, 0 falling). In a triangle it only reverses the slope at the moment it changes: after each scan floor the triangle always rises (`gen_ramp.v` l. 157; [App.md](App.md#ramp-generator-scan)). |
| `0x0B8` | 46 | `ramp_sawtooth` | RW | 1 | u | 0..1 | 0 | 1 = sawtooth, 0 = triangle. |
| `0x0BC` | 47 | `ramp_B_factor` | RW | 14 | s | -4096..4096 (RTL: -8192..8191) | 4096 | Ratio `ramp_B / ramp_A`, 4096 = 1. |

Ramp period: `T = N · (ramp_step + 1) · 8 ns`, `f = 125 MHz / (N · (ramp_step + 1))`, with N = 2 · (ramp_hig_lim −
ramp_low_lim) for the triangle and N = (ramp_hig_lim − ramp_low_lim) + 1 for the sawtooth (the jump back is one step)
(CHANGELOG v2.2.0, `gen_ramp.v` l. 104-105; `rampPeriodCycles()` in `index.html` l. 3410). Up to 2.1.0 the page and
this page used `(hig − low) · (step + 1) · 8 ns · (2 − sawtooth)`, one step short for the sawtooth. Since 2.2.0 the web
page can also set the ramp by frequency, amplitude and offset, and *Ramp period* takes the whole period with units
(2.2.0-rc2) ([App.md](App.md#ramp-generator-scan)); the registers are the same. The page limits `ramp_step` to
0 … 2147483520 ($2^{31}-128$) because the controller handles it as a float32; through `/lock` the register takes any
32-bit value.

### Inputs, outputs and monitor values

| Offset | Idx | Name | R/W | Bits | s/u | Range | Function |
|---|---|---|---|---|---|---|---|
| `0x0D4` | 53 | `in1` | R | 14 | s | -8192..8191 | Fast input IN1 (ADC, after the 2's complement conversion of the top). |
| `0x0D8` | 54 | `in2` | R | 14 | s | -8192..8191 | Fast input IN2. |
| `0x0DC` | 55 | `out1` | R | 14 | s | -8192..8191 | Fast output OUT1 (after adding the modulation and saturating). |
| `0x0E0` | 56 | `out2` | R | 14 | s | -8192..8191 | Fast output OUT2. |
| `0x0E4` | 57 | `oscA` | R | 14 | s | -8192..8191 | Signal sent to scope channel A. |
| `0x0E8` | 58 | `oscB` | R | 14 | s | -8192..8191 | Signal sent to scope channel B. |
| `0x100` | 64 | `cnt_clk` | R | 32 | u | — | Low 32 bits of a 50-bit tick counter (frozen by `read_ctrl[0]`; counts only while `read_ctrl[1] = 1`, otherwise 0). |
| `0x104` | 65 | `cnt_clk2` | R | 32 | u | 0..$2^{18}-1$ | High 18 bits of the same counter. |
| `0x108` | 66 | `read_ctrl` | RW | 3 | u | 0..7 | `[0]` freeze the copies of `signal_i`, `error`, `X_28`, `Y_28`, `ctrl_A`, `ctrl_B`, `cnt_clk*` (v2.3.17: also held during each bus read); `[1]` run the tick counter; `[2]` unused. Reset 0. |
| `0x174` | 93 | `aux_A` | RW | 14 | s | -8192..8191 | Constant usable as a signal in several selectors (and as a manual offset on an output). Reset 0. |
| `0x178` | 94 | `aux_B` | RW | 14 | s | -8192..8191 | Same. Reset 0. |

### PID A and PID B

PID B is identical to PID A at offset `+0x34` (indices +13).

| Offset A / B | Idx A / B | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x10C` / `0x140` | 67 / 80 | `pidX_sw` | RW | 4 | u | 0..15 | 0 (error) | PID input (4-bit register since v2.3.15, the width of the selector `muxer4`; before it was 5 bits and 16..31 behaved as 0..15). Writing 17 reads back 1. See [selector values](#pid-inputs-pida_sw-pidb_sw). |
| `0x110` / `0x144` | 68 / 81 | `pidX_PSR` | RW | 3 | u | 0..4 | 3 | Proportional divider: 0 /1, 1 /8, 2 /64, 3 /1024, 4 /4096. Others → /1. |
| `0x114` / `0x148` | 69 / 82 | `pidX_ISR` | RW | 4 | u | 0..9 | 8 | Integrator divider $2^n$, n = 0,3,6,10,13,16,20,23,26,30. Others → $2^{0}$. |
| `0x118` / `0x14C` | 70 / 83 | `pidX_DSR` | RW | 3 | u | 0..5 | 0 | Derivative: averages $2^n$ samples, n = 0,3,6,10,13,16. Others → $2^{0}$. |
| `0x11C` / `0x150` | 71 / 84 | `pidX_SAT` | RW | 14 (8 used) | u | 0..13 | 13 | Saturation of the integral term at $\pm 2^{\mathrm{SAT}}$ counts (13 → ±1 V). |
| `0x120` / `0x154` | 72 / 85 | `pidX_sp` | RW | 14 | s | -8192..8191 | 0 | Set point. |
| `0x124` / `0x158` | 73 / 86 | `pidX_kp` | RW | 14 | s | -8192..8191 | 0 | Proportional gain. |
| `0x128` / `0x15C` | 74 / 87 | `pidX_ki` | RW | 14 | s | -8192..8191 | 0 | Integral gain. |
| `0x12C` / `0x160` | 75 / 88 | `pidX_kd` | RW | 14 | s | -8192..8191 | 0 | Derivative gain. |
| `0x130` / `0x164` | 76 / 89 | `pidX_in` | R | 14 | s | -8192..8191 | — | PID input (output of the selector). |
| `0x134` / `0x168` | 77 / 90 | `pidX_out` | R | 14 | s | -8192..8191 | — | PID output **after** the lock enable (0 while the PID is disabled). |
| `0x138` / `0x16C` | 78 / 91 | `pidX_ctrl` | RW | 3 | u | 0..7 | 0 | `[0]` integrator reset, `[1]` freeze output, `[2]` freeze integrator. |
| `0x13C` / `0x170` | 79 / 92 | `ctrl_A` / `ctrl_B` | R | 14 | s | -8192..8191 | — | Control signal: `pidX_out + ramp_X + sf_jumpX` saturated to 14 bits (`lock.v` l. 282-286). Frozen by `read_ctrl[0]`. |

### Streaming

| Offset | Idx | Name | R/W | Bits | s/u | Range | Reset | Function |
|---|---|---|---|---|---|---|---|---|
| `0x17C` | 95 | `stream_ip` | RW | 32 | u | IPv4 | 0 | IP of the computer that receives the stream, little-endian: `a.b.c.d` = `a + b·2⁸ + c·2¹⁶ + d·2²⁴`. |
| `0x180` | 96 | `stream_port` | RW | 32 | u | 0..65535 | 6000 | TCP port of the receiver. |
| `0x184` | 97 | `stream_rate` | RW | 17 | u | 64..65536 | 128 | Decimation of the scope while streaming (the UI offers 64, 128, 256, 512, 1024, 8192, 65536). |
| `0x188` | 98 | `stream_cmd` | RW | 32 | u | 0..1 | 0 | 1 = streaming running. Bit 0 also tells the scope to use `stream_rate` as decimation. |

### Bit fields

#### `lock_control` (0x018)

Design and state machine: [`lock_control.md`](../lock_in+pid_plus/doc/lock_control.md) §2.1-2.2
(`lock/lock_ctrl.v`). Summary:

| Bit | Parameter of the C controller | Meaning |
|---|---|---|
| 0 | `lock_ctrl_aux_lock_now` | Lock request, immediate: a 0→1 edge goes to LOCKED. |
| 1 | `lock_ctrl_aux_launch_lock_trig` | Lock request on trigger: a 0→1 edge arms (ARMED); the trigger locks. |
| 1:0 = 00 | — | Release: back to IDLE. |
| 2 | `lock_ctrl_aux_pidB_enable_ctrl` | Manual enable of PID B (IDLE, ARMED). |
| 3 | `lock_ctrl_aux_pidA_enable_ctrl` | Manual enable of PID A. |
| 4 | `lock_ctrl_aux_ramp_enable_ctrl` | Manual enable of the ramp. |
| 5 | `lock_ctrl_aux_set_pidB_enable` | PID B enable while LOCKED. |
| 6 | `lock_ctrl_aux_set_pidA_enable` | PID A enable while LOCKED. |
| 7 | `lock_ctrl_aux_set_ramp_enable` | Ramp enable while LOCKED. |
| 9:8 | `lock_ctrl_aux_trig_type` | 0 off (only Lock Now), 1 time, 2 level, 3 level after time. |
| 10 | `lock_ctrl_aux_lock_trig_rise` | Level trigger on rising (1) / falling (0) crossing. |

A change of bits `[4:2]` while LOCKED releases the lock. The reset value 1148 (`0x47C`) has the three
manual enables and `set_pidA`/`set_pidB` on, trigger type 0 and rising level.

#### `lock_status` (0x01C)

| Bits | Meaning |
|---|---|
| 0 | armed (state ARMED) |
| 1 | locked (state LOCKED) |
| 2 | effective PID B enable |
| 3 | effective PID A enable |
| 4 | effective ramp enable of the lock control (the ramp also needs `ramp_enable`, 0x0B0) |
| 7:5 | 0 |
| 15:8 | number of entries into LOCKED, modulo 256 |

Example from the board: `0x110A` = locked, PID A on, 17 locks (`reportes/lock-in_pid_h_lock_test/2026-10-08_22:45:40_lock.md` §3).

#### `trig_sw` (0x00C)

`trigger_signals` in `lock.v` l. 367-375. The scope external trigger is a pulse of 8 ticks
(`lock/trigger_input.v`, N = 3) on every rising edge of `|(trigger_signals & trig_sw)`. The UI selects one
bit at a time ("Ext Trig" in the Oscilloscope panel).

| Bit | Value | UI label | Signal |
|---|---|---|---|
| — | 0 | None | — |
| 0 | 1 | Pin | Digital input DIO0_P (`exp_p_io[0]`) of the extension connector |
| 1 | 2 | Scan floor | Ramp reaches `ramp_low_lim` |
| 2 | 4 | Scan ceil | Ramp reaches `ramp_hig_lim` |
| 3 | 8 | ref. period | Start of each period of the **fundamental** of the reference (`ref_trig` of `lia_ref.v`: wrap of the phase of `cos_ref`, before `lia_phase`; not of the harmonic). Was "harmonic mod." in `lock_in+pid_harmonic` |
| 4 | 16 | Square mod. | Not implemented (always 0); not in the web menu since v2.3.25 |
| 5 | 32 | Out of lock | Re-lock condition (debounced) |
| 6 | 64 | Jump trigger | Start of the step of the step-response measurement |
| 7 | 128 | Lock control trig | One-tick pulse when the lock state machine enters LOCKED (used by *Capture Lock*) |

#### `lpf_F0` (0x064)

From `lock.v` l. 777-780 and `lock/LP_filter3.v`. The X & Y line has two cascaded first-order filters A and B;
a filter is bypassed when bits `[5:4]` of its own 6-bit `tau` input are not 00.

| `[5:4]` | Filter A | Filter B | Order (UI) |
|---|---|---|---|
| 00 | bypass | bypass | 0 = OFF |
| 01 | bypass | active | 1 |
| 10 | active | active | 2 |
| 11 | active | bypass | 1 (not offered by the UI) |

`[3:0]` = n: time constant $\tau = 8\ \mathrm{ns}\cdot 2^{14+n}$ (131 µs .. 4.29 s), cut-off $f = 1/(2\pi\tau)$ (1.21 kHz .. 37 mHz).
The C controller writes `order << 4 | tau` (`src/lock.c` l. 276-279). Reset value 32 = order 2, n = 0.

### Selector values

The labels are the ones of the UI (`index.html`) and of `reg_labels` in
`resources/remote_control/http_version/control_finn.py`; the signals come from the muxers of `lock.v`.

#### Oscilloscope channels (`oscA_sw`, `oscB_sw`)

`muxer_reg5` (`lock.v` l. 306-354). 25..31 → 0.

| Value | Signal | Value | Signal | Value | Signal |
|---|---|---|---|---|---|
| 0 | 0 | 9 | pidB_in | 18 | Yo |
| 1 | in1 | 10 | PID A out (before the lock enable) | 19 | PLL error: phase error of the ADPLL / 4 (±8192 = ±180°) |
| 2 | in2 | 11 | PID B out (before the lock enable) | 20 | PLL locked (±8191) |
| 3 | error | 12 | sin_ref | 21 | 0 |
| 4 | ctrl_A | 13 | cos_ref | 22 | signal_i |
| 5 | ctrl_B | 14 | x_ref | 23 | out1 |
| 6 | Ramp A | 15 | y_ref | 24 | out2 |
| 7 | Ramp B | 16 | ext. ref (bin): binary external reference `ref_bin` (±8191) | | |
| 8 | pidA_in | 17 | Xo | | |

#### Fast outputs (`out1_sw`, `out2_sw`)

`muxer4` (`lock.v` l. 392-438). The modulation `mod_outX · cos_ref` is added after the selector.

| Value | Signal | Value | Signal |
|---|---|---|---|
| 0 | 0 | 8 | cos_ref |
| 1 | in1 | 9 | sin_ref |
| 2 | in2 | 10 | PID A out |
| 3 | in1 − in2 | 11 | PID B out |
| 4 | error | 12 | ctrl_A |
| 5 | x_ref | 13 | ctrl_B |
| 6 | y_ref | 14 | aux_A |
| 7 | ext. ref (bin) | 15 | aux_B |

#### Lock-in input (`signal_sw`)

0 in1, 1 in2, 2 in1 − in2, 3 cos_ref, 4 sin_ref, 5 x_ref, 6 aux_A, 7 Ramp A (`lock.v` l. 554-567; 3, 4, 5 through
registered copies, 1 clk later).

#### Error signal (`error_sw`)

0 → 0, 1 Xo, 2 Yo, 3..5 → 0 (F1o..F3o removed), 6 in1, 7 in1 − in2 (`lock.v` l. 571-585).

#### PID inputs (`pidA_sw`, `pidB_sw`)

0 error, 1 Xo, 2 Yo, 3..5 → 0 (F1o..F3o removed), 6 signal_i, 7 Ramp A, 8 in1 − in2, 9 in1, 10 in2, 11 aux_A,
12 aux_B, 13 cos_ref, 14 sin_ref, 15 → 0 (`lock.v` l. 934-947, the same for PID B l. 981-994; 13 and 14 through the
registered copies).

#### Lock trigger signal (`lock_trig_sw`)

0 error, 1 Xo, 2 Yo, 3..5 → 0 (F1o..F3o removed), 6-8 → 0 (square lock-in, not implemented), 9 signal_i,
10 Ramp A, 11 aux_A, 12 in1, 13 in2, 14 in1 − in2, 15 PID A out (before the enable) (`lock.v` l. 693-714).

`in1 − in2` is saturated to 14 bits (`sat14`, `lock.v` l. 552).

## Oscilloscope (0x40100000)

Red Pitaya 2.0 scope (`fpga/rtl/rtl/classic/rp_scope_com.v`, `rp_scope_cfg.v`), with three changes of
this App: decimation widened to 20 bits, `osc_ctrl_i` input from the lock module, and `sys_rdata` held
outside reads (streaming fix, v2.3.10). Registers 0..19 and `TrgUnlock` (index 37, since v2.3.15) are the ones
known by `c/osc` and `c/osc.txt` (0..19 in the same order as the 0.9x scope); the rest come from `rp_scope_cfg.v` (writes l. 350-415, reads l. 440-520)
and `src/fpga.h`.

| Offset | Idx | Name (`osc.txt`) | R/W | Bits | Function |
|---|---|---|---|---|---|
| `0x00` | 0 | `conf` | RW | — | Write: `[0]` arm, `[1]` reset the write state machine, `[3]` arm keep, `[5]` independent mode. Read (`adc_state`): `[2]` trigger received (sticky until arm/reset), `[4]` acquisition done (2.0 only). |
| `0x04` | 1 | `TrgSrc` | RW | 5 | Trigger source: 1 now (manual), 2/3 ch A rising/falling, 4/5 ch B rising/falling, **6/7 external rising/falling** (= lock trigger, `trig_sw`), 8/9 ASG (unused). Reads 0 after the trigger. **2.0: bit 5 reads the trigger lock** (see 0x94). |
| `0x08` | 2 | `ChAth` | RW | 14 | Trigger level of ch A (signed). |
| `0x0C` | 3 | `ChBth` | RW | 14 | Trigger level of ch B (signed). |
| `0x10` | 4 | `TrgDelay` | RW | 32 | Decimated samples written after the trigger. |
| `0x14` | 5 | `Dec` | RW | **20** | Decimation, 1..1048575 (`osc.txt` since v2.3.15). The controller uses 1, 8, 64, 128, 256, 512, 1024, 8192, 65536, 524288 (`src/fpga.c` l. 541-577). RedPitaya: 17 bits. |
| `0x18` | 6 | `CurWpt` | R | 14 | Current write pointer. |
| `0x1C` | 7 | `TrgWpt` | R | 14 | Write pointer at the trigger. |
| `0x20` | 8 | `ChAHys` | RW | 14 | Trigger hysteresis of ch A (the controller writes 0x3F). |
| `0x24` | 9 | `ChBHys` | RW | 14 | Trigger hysteresis of ch B. |
| `0x28` | 10 | `AvgEn` | RW | 1(+1) | `[0]` average inside the decimation (ch A); 2.0 adds `[1]` high resolution and the same bits for other channels at `[8]`, `[16]`, `[24]`. |
| `0x2C` | 11 | `PreTrgCnt` | R | 32 | 2.0: count of samples written since the arm (`adc_we_cnt`). |
| `0x30`..`0x3C` | 12..15 | `ChAEqFil1..4` | RW | 18/25 | Equalization filter of ch A: AA, BB, KK, PP. |
| `0x40`..`0x4C` | 16..19 | `ChBEqFil1..4` | RW | 18/25 | Equalization filter of ch B. |
| `0x94` | 37 | `TrgUnlock` | W | 1 | **2.0 only.** After each trigger the scope locks its trigger (`TrgSrc` bit 5 = 1); writing 1 to bit 0 unlocks it (reads 0). The C controller does it before each acquisition (`src/fpga.c` `osc_fpga_set_trigger()`, `src/fpga.h` `trigger_lock_ctr`). In `c/osc` / `osc.txt` since v2.3.15 (before, an acquisition armed through `/osc` never triggered again; see [Remote.md](Remote.md#osc-oscilloscope-registers-and-memory)). |
| `0x98` | — | filter bypass | RW | 4 | Bypass of the equalization filters (OR-ed with `osc_ctrl[1:0]` of the lock). |
| `0x10000` | — | ch A buffer | R | 16 × 16384 | Samples of ch A, 16-bit sign-extended in 2.0 (14 valid bits). |
| `0x20000` | — | ch B buffer | R | 16 × 16384 | Samples of ch B. |

Maximum time span of an acquisition: 16384 · 8 ns · Dec (0.131 ms at Dec 1, 68.7 s at Dec 524288).

Lock `osc_ctrl_w` → scope `osc_ctrl_i` (`lock.v` l. 275, `rp_scope_com.v` l. 194-207):
`[1:0]` = `osc_ctrl` (filter bypass), `[2]` = `stream_cmd[0]` (use the streaming decimation),
`[19:3]` = `stream_rate`, `[20]` = end of streaming pulse.

## Other blocks

- **Slow analog outputs (AO0-AO3):** the classic 250 MHz PWM is driven by `pwm_cfg_a..d` of the lock module
  (`red_pitaya_top.sv` l. 416-428), but in `lock.v` `slow_out1/2` are tied to mid-scale and the selectors
  `slow_out3_sw`/`slow_out4_sw` are not registers (undeclared nets). There are no slow-output registers in
  the map. See the differences below.
- **Extension connector:** DIO0_P = external trigger input (bit 0 of `trig_sw`), DIO6_N = ramp direction
  output, DIO7_N = digital modulation output (always 0, `lock.v` l. 656). If CAN is enabled in the
  housekeeping, DIO6_N/DIO7_N go back to CAN TX (`red_pitaya_top.sv` l. 539-546).

## Register description files (`lock.txt`, `osc.txt`)

`lock_in+pid_plus/c/lock.txt` and `c/osc.txt` are CSV files `name,index,signed,read_only,min,max`
generated by `resources/config_tool.py` from the same table that generates the register blocks of
`lock.v`, `c/lock.c`, `c/osc.c` and `src/`. They are installed with the App and served by nginx at
`http://rp-XXXXXX.local/lock_in+pid_plus/c/lock.txt` and `.../c/osc.txt`; `control_finn.py` reads them
to know the names. `c/lock` and `c/osc` have the same tables compiled in. Since v2.3.15 the ranges follow the
RTL (`osc_ctrl` 0..3, `pidA_sw`/`pidB_sw` 0..15, `rl_state` 0..0, `Dec` 0..1048575, `TrgUnlock` 0..1), and
`c/osc` addresses each register by its `index` column (not by its position in the table).

The previous `doc/README.md` (a copy of `lock.txt` as a table) was replaced by this page.

## Differences found between the files and the RTL

Checked against `lock.v`, `lock/*.v`, `red_pitaya_top.sv`, `rp_scope_cfg.v`, `rp_scope_com.v`,
`src/fpga.h`, `src/fpga_lock.h`. The tables above follow the RTL. Reported to devAgent (see
`docAgent.md`); rows 1-6 and 8 were fixed in v2.3.15 and rows 9-11 in v2.3.18 (kept here as history). Row 12 is of
`lock_in+pid_plus` 2.1.0 (fixed in 2.1.0-rc3).

| # | File | Item | File says | RTL does |
|---|---|---|---|---|
| 1 | `c/osc.txt`, `c/osc.c` | `Dec` max | 131071 (17 bits) | 20 bits; the App uses up to 524288. **Fixed in v2.3.15** (1048575). |
| 2 | `c/osc.txt`, `c/osc.c` | trigger unlock 0x94 | not present (20 registers, up to 0x4C) | needed on the 2.0 scope to re-arm the trigger. **Fixed in v2.3.15** (`TrgUnlock`, index 37) |
| 3 | `c/lock.txt` | `osc_ctrl` max | 4294967295 | 2-bit register (0..3). **Fixed in v2.3.15** |
| 4 | `c/lock.txt` | `pidA_sw`, `pidB_sw` max | 31 | only bits `[3:0]` are used (0..15). **Fixed in v2.3.15** (4-bit registers, max 15) |
| 5 | `c/lock.txt` | `rl_state` | read-only 0..31 | constant 0 (`lock.v` l. 133 at the time; l. 145 now). **Fixed in v2.3.15** (0..0) |
| 6 | `c/lock.txt` | `lock_trig_time` max | 4294967295 | only bits `[30:0]` were compared (`lock_ctrl.v`). **Fixed in v2.3.15**: 32-bit counter and comparator |
| 7 | `c/lock.txt` | `pidX_SAT` | 0..13 | 14-bit register, only `[7:0]` used; consistent in practice |
| 8 | `lock.v` / `src/fpga_lock.h` comments | `X_28` / `Y_28` | "from sin_ref" / "from cos_ref" | X from `cos_ref`, Y from `sin_ref` (`lock.v` l. 790-791). **Fixed in v2.3.15** |
| 9 | `lock.v` / `fpga_lock.h` comments | `ctrl_B` | "pidA_out + ramp_B" | `pidB_out + ramp_B + sf_jumpB`. **Fixed in v2.3.18** (`lock.v` l. 1184, 1304 and `fpga_lock.h` l. 769 say `pidB_out + ramp_B`) |
| 10 | `src/fpga.h` comment | `data_dec` | "bits [16:0]" | 20 bits. **Fixed in v2.3.18** (`src/fpga.h` l. 113: bits [19:0]) |
| 11 | `fpga/README.md` | scope decimation | "17-bit decimation (max 64k)" | 20 bits (max 512k), as said in the CHANGELOG of v2.3.10. **Fixed in v2.3.18** (`fpga/README.md` l. 66-67: 20 bits; 0.9x: 17 bits, max 64k) |
| 12 | `index.html` (field `lock_pll_lat_comp`, ADPLL settings) | default of `pll_lat_comp` | `value="152"` and tooltip "152 = 9.5 clk: x_ref in phase with IN1" | reset 184 (11.5 clk) since 2.1.0 (`lock.v` l. 1107, `src/main.c` l. 362, `config_tool.py`). The value shown is overwritten by the parameters of the controller (184), so only the tooltip was wrong. **Fixed in 2.1.0-rc3** (`index.html` l. 8481: `value="184"`, tooltip "184 = 11.5 clk (default since 2.1.0, 152 before)") |
