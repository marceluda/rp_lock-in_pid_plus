# Using the App from the web interface

How to use `lock_in+pid_plus` **v2.2.1** from the browser, panel by panel, and the usual procedures:
scan, see a peak, get an error signal with the lock-in, close a lock and check it. Technical data of each
instrument is in [App.md](App.md); registers in [FPGA.md](FPGA.md).

- [Opening the App](#opening-the-app)
- [Layout of the page](#layout-of-the-page)
- [Panels](#panels)
  - [Toolbar](#toolbar) ([Reset zoom: whole period / rising half](#reset-zoom-whole-period--rising-half)) · [Oscilloscope](#oscilloscope) · [Outputs](#outputs) ·
    [Lock-in modules](#lock-in-modules) ([Lock-in reference](#lock-in-reference)) · [Ramp Controller](#ramp-controller)
    ([Tabs period and freq](#tabs-period-and-freq), [Lock osc. screen](#lock-osc-screen)) ·
    [PIDs modules](#pids-modules) · [Lock Control](#lock-control) · [Streaming](#streaming) ·
    [Right panels and displays](#right-panels-and-displays) · [Slow scans](#slow-scans)
- [Volts in the display: calibration (2.2.2)](#volts-in-the-display-calibration-222)
- [Typing values with units](#typing-values-with-units)
- [Procedures](#procedures)
  1. [Scan and see the response of the system](#1-scan-and-see-the-response-of-the-system)
  2. [Configure the lock-in to get an error signal](#2-configure-the-lock-in-to-get-an-error-signal)
  3. [Close the lock (Trigger Lock / Lock Now)](#3-close-the-lock)
  4. [Check the lock and release it](#4-check-the-lock-and-release-it)
- [Saving and loading configurations](#saving-and-loading-configurations)
- [Saving data](#saving-data)
- [Several clients and Restart](#several-clients-and-restart)
- [Known limitations of the interface](#known-limitations-of-the-interface)

The screenshots of the *Lock-in reference* panel and of the harmonic were taken on RP2 (RedPitaya_OS 2.04-35) with
`lock_in+pid_plus` 2.1.0-rc1 (`reportes/lock-in_pid_plus/2026-11-12_1203_v210rc1.md`), and those of the *Ramp
Controller*, *Lock osc. screen* and *Reset zoom* with 2.2.0-rc1 … rc3 (`reportes/lock-in_pid_plus/2026-11-12_1600_v220rc1.md`,
`2026-11-13_0747_v220rc2.md`, `2026-11-13_1116_v220rc3.md`; the web page of rc3 is that of 2.2.0 except the two fixes of
rc4, which do not change what the screenshots show). **The other screenshots are of
the base App** `lock_in+pid_harmonic` v2.3.24 (the panels, the lock captures, the GIF and the Config dialog) and
v2.3.14-v2.3.17 (the two Time trigger fields, the config load window, the Choose from graph warning and the Restart
dialog): those panels are the same in this App, except the *Ramp Controller* (tabs and *Lock osc. screen* since
2.2.0, see its own screenshots), the title ("Harmonic lock-in+PID"), the *Harmonic Lock-in*
display (here *Lock-in*, without F1..F3) and the Ext Trig label "harmonic mod." (here "ref. period"). They were taken
against a simulated peak made by `dummy_simulator` on a second board, with the test configurations
`test_files/lock_in+pid_harmonic__lock_mode.json` / `__scan_mode.json` (Apps root); the one of this App is
`test_files/lock_in+pid_plus__lock_mode.json` (see [Procedures](#procedures)). Some
screenshots taller than the browser window are two screenshots of the same page joined.

## Opening the App

Install the App (see the [README](../README.md#installation)) and open
`http://rp-XXXXXX.local/lock_in+pid_plus/` (or choose it in the main menu of the Red Pitaya). The page
starts the App (loads the FPGA and the C controller) and, with **Load last config on init** checked (default,
Config dialog, since v2.3.27), restores the last settings used in this browser (any tab); unchecked, the App starts
with its default parameters (see [Saving and loading configurations](#saving-and-loading-configurations)). If the
App is already running (e.g. another tab), the page shows its current state. Use a single tab per board (see [Several clients and Restart](#several-clients-and-restart)).

## Layout of the page

![Layout: scan with Normal trigger on Scan floor (ctrl_A and error), Lock Control open](.Usage/scan_mode_peak_normal_scan_floor.jpg)

- **Top toolbar**: zoom and acquisition buttons.
- **Left column**: the instruments (Oscilloscope, Outputs, Lock Control, Lock-in modules, Ramp Controller, PIDs
  modules, Streaming; Lock Control is below Outputs since v2.3.27). Each title opens or closes its panel.
- **Centre**: the plot (two Y axes, Channel 1 blue and Channel 2 red), the mouse position, and the
  *Lock-in* display (X, Y, R, φ).
- **Right column**: the original scope controls (Trigger, Range, Measure, Gain settings) and the Monitor.

Every change is sent to the board when the field loses focus or Enter is pressed (Escape cancels the edit).
Only changed values are sent. A field left empty (e.g. after Backspace) or with an invalid text is **not** sent:
the last value comes back (up to v2.3.15 an emptied field sent 0).

## Panels

### Toolbar

| Button | Action |
|---|---|
| Autoscale | Rescales the **Y axis** to the data on screen, only in the page. Does not end a lock capture. |
| Reset zoom, zoom in/out, pan | Plot navigation. A zoom selects the time window of the acquisition (the decimation is chosen from it). Reset zoom (v2.3.21) sets the window from t = 0 to one period of the ramp (Ext Trig = Scan floor / Scan ceil; with Scan floor and a triangle, a second click gives the rising half, [below](#reset-zoom-whole-period--rising-half); with *Lock osc. screen* on, its window), one period of the reference (Ext Trig = ref. period: $2^{32}$/ftw clock cycles, with the ftw of the internal DDS or, once the ADPLL has locked, the measured one) or one whole memory at the current decimation (otherwise); for periods of 1.5 s or more (v2.3.23) the window is 0 … 0.98 × the period, so that every scan is acquired ([Slow scans](#slow-scans)); and Y to −1 … 1 V (raw mode −8192 … 8192); during a lock capture it first ends it, as AUTO, and uses the restored Ext Trig. The Raw Mode button rescales Y the same way. |
| Mouse wheel on the plot (v2.3.22) | Zoom centred on the mouse, 1.5× per step. **No key:** both axes (time and the two Y axes). **SHIFT** held: time axis only (the cursor becomes a horizontal double arrow ↔). **ALT** held: Y axes only (vertical double arrow ↕; in raw mode the Y range is in counts). The time window is sent to the controller once the wheel stops (250 ms), which chooses the decimation as for any zoom; it stays between 20 ns and 68.7 s (one memory at the largest decimation). The Y zoom is only in the page (range 1/2048 … 1000 × full scale). During a lock capture (Capture Lock) the wheel zoom is only in the page and does not touch the scope; ending the capture restores the window saved before it. The wheel on the number fields is not affected (SHIFT ×10, CTRL ×100). With *Lock osc. screen* on (2.2.0) the wheel without keys zooms Y only and the time zoom (SHIFT, box, X±) changes the ramp limits instead ([Lock osc. screen](#lock-osc-screen)). |
| Channel 1 / Channel 2 | Show or hide each channel. |
| Stop | Stops the acquisition. |
| Save Data | Plot data as Python/Numpy, Matlab/Octave or CSV ([Saving data](#saving-data)). |
| Config | Save / load configurations ([below](#saving-and-loading-configurations)). |
| Raw Mode | Values in counts (`int`) instead of volts. Also the *Level* of the scope trigger (field, slider and line; −8192 … 8191, unit `counts`): switching Raw Mode converts it (counts = V × 8192 / full scale) and sets Y to −8192 … 8192 / −1 … 1 V. Before v2.3.29 the level in Raw Mode was taken as volts by the controller (Normal / Single did not trigger). **Since 2.2.2 Raw Mode shows the plain integers of the FPGA everywhere, without calibration offset or scale**: traces, the Measure table (Min / Max / Avg added the calibration offset of the input up to 2.2.1), the mV labels of the ramp, set points, level trigger and *Ref. hysteresis* (they show `counts`), the lock-in displays (X, Y, R are the 28-bit registers; they were divided by 2048) and the Y range of the plot (`counts`). See [Volts in the display: calibration](#volts-in-the-display-calibration-222). |
| Averaging | Average inside the decimation. |
| **AUTO** | Auto-set of the scope in the controller (time range, trigger, Y range). Ends a lock capture. Not the same as *Autoscale*. The trigger level is set to the middle of the signal (since v2.3.30 also with a calibration offset of the input; whole counts in Raw Mode). |

#### Reset zoom: whole period / rising half

Since 2.2.0-rc3, with *Source* = External, *Ext Trig* = **Scan floor** and a **triangle** ramp (and *Lock osc. screen*
off), **each click of Reset zoom alternates** between the whole period and the rising half
(`resetZoomCycleNext()`, `index.html` l. 3693, used by `resetZoom()`, l. 6655):

1. first click: 0 … T (one whole period, as before; 0 … 0.98 T for T ≥ 1.5 s, see [Slow scans](#slow-scans));
2. next click: **0 … T/2**, the rise from the scan floor to the top (a triangle always rises after the floor);
3. next click: whole period again, and so on, while the zoom is not touched.

Anything else in between starts the cycle again, so the next click gives the whole period: a zoom by hand (box, wheel
with or without SHIFT / ALT, pan, X± / Y±, Autoscale, the scope presets), a change of the trigger (*Source*, *Mode*,
*Ext Trig*, *Edge*) or of the ramp (any tab, the checkboxes, the zoom of *Lock osc. screen*, another client, a config
load: the parameters are compared too), or a window on the plot different from the one of the last click.

With *Scan ceil* (its first half after the trigger is the fall), a **sawtooth**, another *Ext Trig* or *Source*,
Reset zoom gives one period / one memory on every click, as before; with *Lock osc. screen* on, it gives the window of
Lock osc. screen. Measured on the board (2.2.0-rc3): ±4000 at 100 Hz, 0 … 9.984 ms (Dec 128) → 0 … 4.992 ms (Dec 64)
→ 9.984 → 4.992; ±3000 step 155, 14.976 → 7.488 ms; Scan ceil and sawtooth always the whole period.

![Reset zoom, first click: whole period 0 … 14.976 ms](.Usage/reset_zoom_click1_whole_period.jpg) ![Second click: the rising half 0 … 7.488 ms](.Usage/reset_zoom_click2_rising_half.jpg)

When a click changes the time units (e.g. from a window in seconds to ms) the server repeats the new window in every
`GET /data` until the next POST; since 2.2.0-rc4 the page applies that once and never over a window that it has just
set itself ([Structure.md](Structure.md#time-window-of-the-plot-and-force-x)). Before, the second click could
show the rising half on a whole-period axis (2 of 4 tries in the rc3 test).

### Oscilloscope

![Oscilloscope panel](.Usage/panel_oscilloscope_scan.jpg)

- **OscA / OscB**: signal shown on Channel 1 / Channel 2 (any of 24 internal signals:
  in1, in2, error, ctrl_A, ctrl_B, Ramp A/B, PID inputs/outputs, `sin_ref`, `cos_ref`, `x_ref`, `y_ref`, the binary
  external reference *ext. ref (bin)*, Xo, Yo, *PLL error* (phase error of the ADPLL), *PLL locked*, signal_i, out1,
  out2; [values](FPGA.md#oscilloscope-channels-osca_sw-oscb_sw)). The fast inputs are seen with `in1`/`in2`.
- **Ext Trig**: event used when the scope trigger *Source* is *External*: None, Pin (DIO0_P), Scan floor,
  Scan ceil, ref. period (start of each period of the reference, at the fundamental), Out of lock, Jump trigger, Lock control trig
  (the lock event; used by Capture Lock). *Square mod.* is not implemented (always 0 in the FPGA) and is not in the
  menu since v2.3.25.
  Since v2.3.24, picking an Ext Trig other than the current one and not *None* also sets the *Trigger* panel to
  *Source* = External and *Mode* = Normal (one POST). *None* changes nothing else; *Config load*, the end of a
  Capture Lock, *Reset zoom* and *AUTO* keep their own trigger settings.
- **Presets** (v2.3.24): small buttons below Ext Trig that set OscA|OscB in one click: `in1|in2`, `in1|ctrl`
  (in1, ctrl_A), `X|Y` (Xo, Yo) in blue; `in1|err` (in1, error), `ctrl|err` (ctrl_A, error) and `usr` in green.
  They change only the two signals: not the zoom, not the trigger, not a lock capture. `usr` is a pair of your
  own: **double click** on it (or a click while it is not configured; dashed border) opens a dialog with the two
  signals; *Accept* saves it in the browser and shows it. The pair is also saved in the configs (*Config*: save and
  download; older configs without it keep the current one). The tooltip of each button names its two signals.
- **More options**: *R|Phase Mode* (disabled in this version) and *Disable anti-aliasing filter* for each
  channel.

![More options](.Usage/panel_oscilloscope_more_options.jpg)

### Outputs

![Outputs and Streaming panels](.Usage/panel_outputs_streaming.jpg)

- **Out1 / Out2**: signal sent to each fast output (±1 V): 0, in1, in2, in1−in2, error, x_ref, y_ref,
  ext. ref (bin), cos_ref, sin_ref, PID A out, PID B out, ctrl_A, ctrl_B, aux_A, aux_B. For a lock, Out1 = ctrl_A
  (ramp + PID A) is the usual choice. The modulation (*A Out1* / *A Out2*, [Lock-in modules](#lock-in-modules)) is
  added on top.
- **Slow outputs**: four selectors. **They have no effect in this version** (the slow outputs are not
  driven by the FPGA, see [App.md](App.md#inputs-and-outputs)).

### Lock-in modules

From top to bottom: *Lock-in input*, the collapsible **Lock-in reference** (open it with its title), **Demodulation
(X & Y)** and **Auxiliar**.

- **Lock-in input**: signal to demodulate (in1, in2, in1−in2, cos_ref, sin_ref, x_ref, aux_A, Ramp A).
- **Lock-in reference**: frequency, source, harmonic and phase of the references ([below](#lock-in-reference)).
- **Demodulation (X & Y)**: low-pass filter (*cut* = τ | f, *order* OFF/1/2) and *Amplification* ($\times 2^{n}$) of X and Y.
  There are no F1 / F2 / F3 tabs in this App: to demodulate a harmonic set *Harmonic*.
- **Auxiliar**: *Aux A*, *Aux B* constants, and **Modulation Amplitude** *A Out1* / *A Out2*: amplitude of
  the reference `cos_ref` added to OUT1 / OUT2 (**both `cos_ref`** since 2.1.0; OUT2 got `sin_ref` up to 2.0.3);
  −1 = off, 0..8191 (≈ value/16384 V). Always at the fundamental frequency.

#### Lock-in reference

![Lock-in reference panel (2.1.0-rc1): Frequency 20 kHz, internal reference, Harmonic 1](.Usage/panel_lockin_reference_harmonic.png)

| Field | What it does | Register |
|---|---|---|
| **Frequency** | Frequency of the reference (of `cos_ref` on the outputs and of the internal oscillator). In Hz or with a unit: `49.6 kHz`, `1 MHz`, `100 mHz`, `2k`, `1e6`; 0 … 62.5 MHz. Enter / leaving the field applies it. Below: the real frequency of the 32-bit word (`f real`, steps of 0.0291 Hz), the tuning word `ftw` and the period T. **Mouse wheel** (2.0.2): ±1 Hz per step, SHIFT ×10, CTRL ×100, SHIFT+CTRL ×1000, sent at once; the steps add to the nominal value of the previous step, so the rounding to the ftw does not accumulate (+1 Hz ×3 from 49603.1716 Hz gives 49606.1716 Hz) | `lia_ftw` |
| **Reference** | *internal (DDS)*, *external: DIO0_P (trigger pin)*, *external: IN1*, *external: IN2*. Below: the state of the ADPLL ([below](#external-reference)) | `ref_sw` |
| **Harmonic** (2.1.0) | Multiplier of the demodulation frequency: X and Y demodulate at *Harmonic* × f. Integer 1 … 32 (default 1 = the fundamental). Enter / leaving the field applies it; a value that is not valid (not an integer, 0, negative, > 32, empty) is rejected, the field shows the current value again and, while typing, "(not valid: integer 1 .. 32)" appears below. **Mouse wheel**: ±1 (SHIFT ±10, CTRL ±100), without wrap: a step that leaves 1 … 32 does nothing. Below: "N = *Harmonic* − 1 \| demod. f = *Harmonic* × f = …" (with an external reference locked, f of the ADPLL, marked "(ADPLL)"). The output reference (*A Out1/2*) and the Ext Trig *ref. period* stay on the fundamental | `lia_harm` = *Harmonic* − 1 |
| **Demod. phase** | Phase of `x_ref` / `y_ref`, on the harmonic: counts (16384 = 360°) or with a unit (`90 deg`); the degrees are shown below. **Mouse wheel** (2.0.2): ±1 count (SHIFT ×10, CTRL ×100, both ×1000), wrapping around 0 / 16383. Does not move the output reference | `lia_phase` |
| **Ref. hysteresis** | Hysteresis of the comparator of an IN1 / IN2 reference, in ADC counts (mV below; since 2.2.2 with the full scale of IN2 for *Reference* IN2, of IN1 otherwise, no offset; counts in Raw Mode) | `ref_hyst` |
| **ADPLL settings** (collapsible) | *kp_sh*, *ki_sh*, *Phase offset* (degrees below), *Latency comp.* (clk below), *Lock threshold*, *Blanking*, and the **Reset ADPLL** button | `pll_*` ([FPGA.md](FPGA.md#lock-in-reference-lock_inpid_plus)) |

With *Harmonic* = 1 and *Demod. phase* 0, `x_ref` is exactly `cos_ref`. With *Harmonic* N+1 it oscillates N+1 times
faster, in phase with `cos_ref` at the start of each period of the reference:

![Frequency 20 kHz, Harmonic 3: cos_ref (Channel 1) and x_ref (Channel 2, 60 kHz) (2.1.0-rc1)](.Usage/scope_cos_ref_x_ref_harmonic3.png)

#### External reference

With *Reference* = DIO0_P, IN1 or IN2 the ADPLL locks to the rising edges of that signal (IN1 / IN2: the signal
crosses 0 going up, with the hysteresis). The text below *Reference* shows:

- the state: **LOCKED** (green), **NO REF** (red: no edges), or MEAS / DIV / ALIGN / TRACK (orange) while it acquires;
- `f_meas` (measured frequency) and `err` (phase error of the last edge); dimmed and marked "(holdover)" when they are
  old values (NO REF or not in TRACK);
- the re-acquisitions (`re-acq n`, up to 7) and **oscillators**: "internal DDS until lock" or "**external ref**".

Until the ADPLL locks for the first time after choosing the source, everything (outputs and X / Y) keeps running on the
internal DDS at *Frequency*. After that lock, **the modulation on out1 / out2 and the local oscillators follow the
external reference** (with *Phase offset* at its rising edge, not moved by *Demod. phase*); without the reference
they keep the last frequency (holdover). Choosing another source starts again from the internal DDS. The option
*Output follows external reference* of 2.0.x was removed in 2.1.0: the output always follows after the lock. Configs
saved with it (`lock_ref_out_ext`) load without errors, the key is ignored.

With *Harmonic* > 1 the phase of the harmonic at the edge of the reference is also *Phase offset* (2.1.0-rc2): a signal
in phase with the reference (e.g. sin((N+1)·θ) for a reference sin(θ)) gives the same demodulated phase with any
*Harmonic*.

A red warning **"external reference not locking: it may depend on own output (use the internal reference or a
reference independent of out1 / out2)"** appears when the oscillators already follow the ADPLL and it is not locked,
or when the re-acquisitions saturate (7). The usual cause is a reference that comes back from the App's own output
(e.g. IN1 measures the system driven by OUT1): after the first lock the output follows the ADPLL, which then
follows itself and drifts. Use the internal reference, or an external reference independent of out1 / out2. Since
2.1.0-rc2 the warning wraps inside the panel.

*Latency comp.* is 184 (11.5 clk) since 2.1.0: it compensates the latencies so that `x_ref` is in phase with IN1 / IN2
at the multipliers. Configs saved with 2.0.x keep their value (152 = 9.5 clk): with them X lags 2 clk (8 ns each;
−0.58° at 100 kHz, × *Harmonic*); set 184 by hand. With DIO0_P 1 clk stays uncompensated (−0.14° at 50 kHz).

### Ramp Controller

Since **2.2.0** the panel has two tabs, *period* and *freq*, and a *Lock osc. screen* option (web page only: the
ramp of the FPGA, `gen_ramp.v`, and its registers are the same as before; CHANGELOG v2.2.0). The relation between
the registers and the physical ramp (period, frequency, amplitude, offset) is in
[App.md](App.md#ramp-generator-scan).

![Tab period (left) and tab freq (right), each inside its box: 0.2 Hz triangle, Amp. p-p 4792, Offset −809 (2.2.0-rc3)](.Usage/panel_ramp_controller_tab_period_box.png) ![Tab freq](.Usage/panel_ramp_controller_tab_freq_box.png)

Layout of the panel (top to bottom, `index.html` l. 8875-9066):

- the tabs **period | freq**; the fields of the active tab are inside a box closed by the grey line of the tabs
  (1 px `#dddddd`, CSS `.ramp-tab-pane`, l. 37-46; since 2.2.0-rc3), so it is clear which controls belong to the tab;
- **Ramp B factor** (4096 = 1: ratio of Ramp B to Ramp A; outside the tabs, as before);
- **Lock osc. screen** (checkbox, between two separators, with a short status text below);
- the amplitude (mVpp) and centre (mVdc) of the ramp;
- the four checkboxes in **two columns**: *Scan reset* / *Scan enable* on the left, *Scan direction* / *Sawtooth* on
  the right. *Scan reset* holds the ramp at 0; *Scan enable* runs it (the *Scan enable* button of Lock Control must
  also be on); *Scan direction* is the direction of the sawtooth (a triangle always rises after the scan floor, see
  [App.md](App.md#ramp-generator-scan)); *Sawtooth* unchecked = triangle.

Labels in mV that round to zero show "0 mV", never "-0 mV" (`toFixedNz()`, l. 2131; since 2.2.0-rc2).

#### Tabs period and freq

Only the active tab is visible, so there is only one way of editing the ramp at a time. Clicking the other tab
first applies the edit in progress (as leaving the field) and then **loads the fields of the new tab from the
parameters of the board** (including changes made by another client or a config load); `rampTabSet()`,
`index.html` l. 3980. The last tab used is kept in the browser (`localStorage`, key `lock_in_pid_plus_ramp_tab`)
and comes back after a reload.

**Tab period**:

| Field | Units | What it does |
|---|---|---|
| **Ramp period** | `ramp_step` (clock ticks per step − 1), or **the whole period** with a unit: `s`, `seg`, `ms`, `us` (`10 ms`, `0.5 s`, `10ms`; decimal point or comma) | A number alone is the step. A period is converted to the step whose whole period *T* (below) is the nearest one (`rampParseStep()` / `rampStepForPeriod()`, l. 3753-3774) |
| **Ramp hig lim**, **Ramp low lim** | counts (8192 = 1 V) | Limits of the ramp. Below each field: the limit in mV. They do not accept `mV` / `V` from the page (see [Known limitations](#known-limitations-of-the-interface)); the *freq* tab does |

The period of *Ramp period* is that of the whole ramp, from scan floor to scan floor:

$$
T = N\,(\mathrm{step}+1)\cdot 8\ \mathrm{ns},\qquad N = \begin{cases} 2\,(\mathrm{hig}-\mathrm{low}) & \text{triangle}\\ (\mathrm{hig}-\mathrm{low})+1 & \text{sawtooth} \end{cases}
$$

so it depends on the limits and on the waveform.

- **Enter or leaving the field** sends the value (one POST) and rewrites the field in steps (`77`, `3905`…). While
  typing nothing is sent; the text below already shows the τ / f of what is typed (a preview). Escape restores the
  previous value.
- A text that is not valid (`10 kg`, `abc`, a negative value), or a period with *Ramp hig lim* = *Ramp low lim*, is
  not sent: a red hint appears below ("? steps, or a period with units: s, ms, us" or "? a period needs Ramp hig
  lim &gt; Ramp low lim") and the last value comes back.
- The step is limited to **0 … 2147483520** ($2^{31}-128$, `ramp_step_max`, l. 3731) and rounded as the float32
  parameter of the controller (above $2^{24}$ only every 2nd, 4th … 128th integer exists): `3000000000` or `1e6 s`
  give 2147483520.
- Mouse wheel ±1, SHIFT ×10, CTRL ×100, both ×1000 (above $2^{24}$ the wheel ±1 does not move the step, see
  [Known limitations](#known-limitations-of-the-interface)).
- Below the field: τ (the whole period) and f of the ramp.
- Checking or unchecking *Sawtooth* with the *period* tab active keeps the step, so the period changes (77 with ±4000:
  9.98 ms in triangle, 4.99 ms in sawtooth).
- No tooltip on the label nor the input (since 2.2.0-rc3); a click on the label "Ramp period" opens the help.

Up to 2.2.0-rc1 the field was an `<input type="number">` and a period with units never reached the page; the old
conversion also took (hig − low) steps, half the period of a triangle (CHANGELOG v2.2.0 rc2).

![Tab period, triangle ±4000: "10 ms" + Enter → step 77, τ = 9.98 ms; 10 periods in 100 ms on the scope (2.2.0-rc2)](.Usage/ramp_period_10ms_triangle.jpg)

Measured on the board (report `2026-11-13_0747_v220rc2`, period measured on the scope trace):

| Waveform, limits (N) | Typed | Step | T | T measured |
|---|---|---|---|---|
| triangle ±4000 (16000) | `10 ms` | 77 | 9.984 ms | 9.98396 ms |
| triangle ±4000 | `0.5 s` | 3905 | 499.968 ms | 0.49998 s |
| sawtooth ±4000 (8001) | `10 ms` | 155 | 9.9852 ms | 9.98526 ms |
| sawtooth ±4000 | `0.5 s` | 7811 | 500.03 ms | 0.49999 s |
| triangle 1000 / −3000 (8000) | `10 ms` | 155 | 9.984 ms | 9.98399 ms |
| sawtooth 1000 / −3000 (4001) | `10 ms` | 311 | 9.9865 ms | 9.98672 ms |

**Tab freq**:

| Field | Units | What it does |
|---|---|---|
| **Frequency** | Hz, or with units: `2.5 kHz`, `10 Hz`, `500 mHz`, `1e3`, `1.5M` (`parseRampFreq()`, l. 3827; `abc`, `-5` are rejected) | Enter (or leaving the field) sets the `ramp_step` whose frequency is the **nearest one** to the value typed, for the current amplitude and waveform (`rampStepForFreq()`, l. 3779). The field then shows the **real** frequency; the text below shows f, τ, the step, the waveform and, if it differs, the value set ("set 100.0000 Hz"). No tooltip (since 2.2.0-rc3). |
| **Amp. p-p** | counts (8192 = 1 V), or `500 mV`, `0.5 V` (`parseRampCounts()`, l. 3818) | Peak-to-peak amplitude = hig − low. Changing it **keeps the frequency** set by the user: the step is recomputed. Text below: mVpp and the two limits in mV. |
| **Offset** | counts, or `mV` / `V` | Centre of the ramp, floor((hig + low)/2). Changing it does not change the frequency. Text below: mVdc. |

- Step, low and high limits go to the board in one POST (`rampSetRegs()`, l. 4054).
- If the amplitude does not fit with the offset (limits −8192 … 8191), the amplitude is reduced (editing the
  Offset, the offset is limited for the amplitude). Example (test report): Offset 4802, Amp. p-p 8000 → 6778.
- **Mouse wheel on Frequency**: ±1 Hz, SHIFT ±10 Hz, CTRL ±100 Hz, both ±1000 Hz, counted from the **nominal**
  frequency (the one set by the user, not the rounded real one: no drift). Where the integer step can not move
  that little (high frequencies, large amplitudes), or f − 1 Hz would be ≤ 0, the wheel moves the register by
  **one step** in the direction asked (the minimum move of the instrument; it never stays still), and the real
  frequency becomes the new nominal one. At step 0 (the highest frequency for that amplitude) it does not move
  further (`rampFreqWheelTarget()`, l. 3855).
- **Mouse wheel on Amp. p-p / Offset**: ±1, SHIFT ×10, CTRL ×100, both ×1000 counts.
- **Sawtooth** checked or unchecked while the *freq* tab is active (or *Lock osc. screen* is on): the frequency is
  kept and the step is recomputed for the new number of steps (`rampSawtoothKeep()`, l. 4099). With the *period* tab
  active the step is kept, so the frequency changes (triangle → sawtooth roughly doubles it).

Examples measured on the board (Amp. p-p 8000, Offset 0, triangle; report `2026-11-12_1600_v220rc1`):

| Typed | Step | Real frequency |
|---|---|---|
| `100` | 77 | 100.1603 Hz (text "set 100.0000 Hz") |
| `2.5 kHz` | 2 | 2604.167 Hz |
| `500 mHz` | 15624 | 0.5 Hz exactly |
| `1e3` | 7 | 976.56 Hz |

From 100 Hz, changing *Amp. p-p* to 6000 / 1000 / `500 mV` gave steps 103 / 624 / 152 and 100.16 / 100.000 /
99.73 Hz; ~280 consecutive amplitude changes left the frequency at 99.8-100.0 Hz (nominal 100 Hz). The resolution
of the frequency depends on the step: $f = 125\ \mathrm{MHz}/(N\,(\mathrm{step}+1))$, so near step 0 the reachable
frequencies are far apart (e.g. 2604 → 3906 → 7812 Hz for steps 2, 1, 0 with Amp. 8000).

#### Lock osc. screen

A checkbox below *Ramp B factor* (off by default) that locks the scope screen to the ramp and turns the **time zoom
of the plot into a change of the ramp limits**: zooming on a part of the scan (e.g. around a peak) makes the ramp scan
only that zone, at the same frequency, and the screen shows it over the whole window.

**The window** (`rampLockScreenWindow()`, l. 4149, which uses `resetZoomWindow(.., half)`, l. 3651):

| Waveform | Window | Why |
|---|---|---|
| **Triangle** | **0 … T/2**: the rising half, from the scan floor (t = 0) to the top (since 2.2.0-rc3) | in `gen_ramp.v` a triangle always rises after the floor (`floor ? ramp_signal + 1`, l. 157), whatever *Scan direction*: the first half after the trigger is always the rise, so each value of the ramp appears once on the screen |
| **Sawtooth** | **0 … T**: one whole period | the sawtooth goes through each value once per period |
| Sawtooth, T ≥ 1.5 s | 0 … 0.98 T | as *Reset zoom* since 2.3.23, so that the scope is armed again before the next floor ([Slow scans](#slow-scans)). The rising half of a triangle already ends T/2 before the next floor: no 0.98 |

The status text below the checkbox shows the window ("window 0 .. 4.992 ms (rising half: T/2)", "(slow scan: 0.98 T)",
or "(longest memory, the half period is …)" when the window is longer than 68.7 s and is clamped). The axis is set
to that window whenever it differs from it by more than $10^{-4}$ of the window (`ramp_ls_tol`, l. 3960; since
2.2.0-rc4, before 0.1 % / 0.5 %, which could leave the axis at 0 … 5.011 ms for a window of 4.992 ms).

![Lock osc. screen on: 100 Hz triangle (OscA = Ramp A), Scan floor, window 0 … 4.992 ms = T/2: the rise from −488 mV to +488 mV (2.2.0-rc3)](.Usage/lock_osc_screen_triangle_rising_half_100Hz.jpg)

**Turning it on** (`rampLockScreenOn()`, l. 4206):

- the scope trigger becomes *Ext Trig* = **Scan floor**, *Source* = **External**, *Mode* = **Normal** (as when
  choosing an Ext Trig); *Single* is disabled while Mode is Normal;
- the time window becomes the window of the table above, so t = 0 is the scan floor;
- a *Capture Lock* in progress ends first;
- the text below the checkbox shows the window and "Time zoom (SHIFT+wheel, box, X±) → ramp limits".

**Zoom while it is on** (`rampLockScreenFromX()`, l. 4241, and `rampZoomToLims()`, l. 3916):

| Action on the plot | Effect |
|---|---|
| **SHIFT + wheel**, a **box selection**, the **X− / X+** buttons of *Range* (time zoom) | New `ramp_low_lim` / `ramp_hig_lim`: the values that the ramp has at the two ends of the window zoomed. **Triangle**: the straight line of the rise, $v(t) = \mathrm{low} + \mathrm{amp}\cdot t/(T/2)$, also outside 0 … T/2 (zoom out, pan). **Sawtooth**: the straight line of the sawtooth, extended outside 0 … T. The **frequency of the whole period is kept** (step recomputed with the new N) and the window goes back to the new T/2 (triangle) or T (sawtooth), so the zone chosen fills the screen. |
| The Y part of a box selection | Zooms Y (only in the page), as usual. |
| A box over the **whole width** of the view (within 2 % at each end) | No time zoom: the ramp does not change, only Y is zoomed (`rampZoomIsView()`, l. 3941). |
| **Wheel without keys** | Y only (normally it zooms both axes); **ALT + wheel**: Y only, as before. The registers do not change. |
| **Reset zoom** | Gives the window of Lock osc. screen again. |

The result is limited to −8192 … 8191 with at least 1 count of amplitude.

Examples on the board (triangle ±4000 at 100 Hz, OscA = Ramp A; reports `2026-11-13_1116_v220rc3` and
`2026-11-13_1157_v220rc4`; the model is $v(t)$ above):

| Action | Window zoomed | low / hig (model) | step, f | New window |
|---|---|---|---|---|
| Box | 0.3075 … 2.504 ms | −3507 / 13 (−3507.2 / 12.8) | 177, 99.751 Hz | 0 … 5.0125 ms |
| SHIFT + wheel in (×1.5) at 1 ms | 0.3323 … 3.674 ms | −3274 / −927 (−3272.9 / −926.2) | 265, 100.112 Hz | 0 … 4.994 ms |
| SHIFT + wheel out at the centre | −1.245 … 6.247 ms | −3859 / −338 (centre kept) | 177, 99.723 Hz | 0 … 5.014 ms |
| X+ | −2.493 … 7.507 ms | −5610 / 1413 (amplitude ×2, same centre) | 88, 99.992 Hz | 0 … 5.000 ms |
| X− | 1.5 … 3.5 ms | −3503 / −694 (amplitude ÷ 2.5, same centre) | 222, 99.775 Hz | 0 … 5.011 ms |

![After the box, SHIFT + wheel and X±: low −3503, high −694 (Amp. 2809, Offset −2099), step 222, 99.775 Hz; window 0 … 5.011 ms = T/2 (2.2.0-rc3)](.Usage/lock_osc_screen_after_zoom_X_minus.jpg)

With a **sawtooth** the window is one whole period (with the freq tab or Lock osc. screen on, checking *Sawtooth*
keeps the frequency: 100 Hz ±4000 → step 155, window 0 … 9.985 ms; unchecking it → step 77, 0 … 4.992 ms). With
the sawtooth falling (Scan direction 0), a box 0.2-5.0 ms gave low −6, hig 2171: the upper half, which is the one
visible in that part of the period (2.2.0-rc1).

![Sawtooth with Lock osc. screen: whole period 0 … 9.985 ms (2.2.0-rc3)](.Usage/lock_osc_screen_sawtooth_whole_period.jpg)

![Sawtooth falling: box 0.2 … 5 ms → upper half of the ramp (2.2.0-rc1)](.Usage/lock_osc_screen_sawtooth_zoom_box.jpg)

**The window follows the ramp**: any change of step, limits or waveform (either tab, the wheel on the fields,
another client, a config load) sets the window again (only when the ramp changed; `rampLockScreenSync()`, l. 4171).
The trace is cleared only if the window really changes: a zoom that keeps the frequency keeps the acquisition in
progress. Windows longer than 68.7 s are clamped to the longest memory (shown in the text).

**Slow scans / continuous update** (acquisition windows ≥ 1.5 s, the `long_acq` regime of `src/worker.c` in which
the trace is published while it is acquired, see [Slow scans](#slow-scans)):

- armed in Normal on the scan floor, the trace always starts at the floor and **grows to the right**; with a
  triangle it reaches the top at T/2, stays still for the other half period and starts again from the floor;
- the time zoom uses the model of the ramp, not the samples, so it works with an incomplete trace; after a zoom the
  acquisition in progress (old limits) ends and the next one starts at the next floor of the new ramp.

Example (0.2 Hz triangle, Amp. 8000, T = 5 s, report `2026-11-13_1116_v220rc3`): window 0 … 2.5 s; a box
0.4971 … 1.496 s gave −2409 / 786 (model −2409.3 / 786.6), step 97808, f 200.0002 mHz, window still 0 … 2.5 s;
SHIFT + wheel out at 1.25 s: −3205 / 1587 (amplitude ×1.5, centre kept).

![0.2 Hz triangle: window 0 … 2.5 s (T/2), rising half (2.2.0-rc3)](.Usage/lock_osc_screen_slow_0.2Hz_rising_half.jpg)

**Turning it off** (`rampLockScreenOff()`, l. 4228):

- unchecking it: the trigger (External / Normal / Scan floor) and the time window **stay as they are**; only the
  normal time zoom of the plot comes back (SHIFT + wheel zooms the view again, without touching the ramp);
- choosing another *Source*, *Ext Trig* or *Mode* in the page (also *Mode* = Single), pressing **AUTO**, or pressing
  **Single** (`singleUpdate()`, l. 6563; since 2.2.0-rc2: Single is enabled after a change of Mode made by another
  client, or at the end of a capture) also turns it off, with the same rule (trigger and window kept, the choice of
  the user applied);
- it is **not saved** in the configs (it is a state of the page: after a reload it is off).

![Unchecked: trigger and window kept, SHIFT + wheel zooms the view (2.2.0-rc1, when the window of a triangle was a whole period)](.Usage/lock_osc_screen_off_kept_trigger.jpg)

**With Capture Lock** ([Lock Control](#lock-control)): during a capture *Lock osc. screen* is suspended (the
capture uses its own trigger and window; the wheel zoom is only in the page, as for any capture) and when the
capture ends it comes back with its window; ending the capture with **Single** turns it off (above). Tested on the
board with LOCK MODE (Trigger Lock → LOCKED, 2.2.0-rc1) and Lock Now (2.2.0-rc2).

The old screenshot of the panel (`lock_in+pid_harmonic` v2.3.24, before the tabs; `__scan_mode.json`, OscA = Ramp
A, OscB = in1, ±5000 counts, period 400, triangle → τ = 64.16 ms, f = 15.59 Hz, the two peaks of in1 seen on the
way up and down):

![Ramp Controller panel of the base App (no tabs)](.Usage/panel_ramp_controller.jpg)

### PIDs modules

![PIDs modules panel](.Usage/panel_pids_error_selector.jpg)

- **Error signal selector**: *Error signal* (0, Xo, Yo, in1, in1−in2) and its *offset*.
- **PID A / PID B**: *input* (error by default), *reset integral*, *freeze out*, *freeze integral*, and
  the gains *kp*, *ki*, *kd* with the effective value written below (kp as a factor, ki and kd as τ and f).
- **More Options** shows the set point *sp*, the scale selectors of kp (/1../4096), ki (8 ns..9 s) and kd
  (7.5 ns..491.5 µs), and *SAT lim* (saturation of the integral term, ±122 µV..±1 V). The ki option 4 is
  labelled "65 us" since v2.3.15 ($2^{13}$ · 8 ns = 65.5 µs; it said "6 us"):

![PID A with ki scale 65 us: ki = −20 gives τ = 3.28 µs](.Usage/panel_pidA_isr_65us.jpg)

![PID A with More Options](.Usage/panel_pidA_more_options.jpg)

In the example (`lock_mode`) kp = −250 with /1024 gives −0.244, and ki = −20 with 537 ms gives τ = 26.8 ms
(f = 37.3 Hz); kd = 0 (OFF), SAT ±1 V.

### Lock Control

![Lock Control panel](.Usage/panel_lock_control.jpg)

The main part of the panel (from top to bottom):

- **Scan enable / PID A enable / PID B enable**: buttons with the **effective** state of the ramp and the
  PIDs (dark = on). When nothing is locked a click toggles the manual enable; while LOCKED a click
  releases the lock keeping the other enables.
- **Trigger Lock**: arms the lock; it closes when the trigger of the *config* section happens (time,
  level or level+time). **Lock Now**: closes the lock at once. Both stay pressed while requested; a second
  click releases the lock.
- **time / level / time+level** (the three small colored buttons between Trigger Lock and Lock Now; since
  v2.3.28): a shortcut for *Trigger type* + *Choose from graph* + *Fire on click*. Click one (it stays filled while
  it waits, the cursor over the plot is a crosshair and a short note covers the state label and the checkboxes
  below), then click on the plot: the trigger type is set, the time
  and / or level are taken from the click, and *Trigger Lock* fires at once (with *Capture Lock* if checked, even if
  *Fire on click* is unchecked). An active lock is kept until that click, then released and armed again. Esc or a
  second click on the same button cancels.
- **State label**: OFF / ARMED / LOCKED and the number of locks since the FPGA was loaded.
- **Capture Lock** (on by default): every lock request from the page captures the closing of the loop in
  the scope and freezes the trace. **Fire on click** (on by default): with *Choose from graph*, a click on
  the plot sets the trigger value and fires *Trigger Lock*. Design: [`lock_capture.md`](../lock_in+pid_plus/doc/lock_capture.md).
- **config** (open it with its title):

![Lock Control config](.Usage/panel_lock_control_config.jpg)

  - *Scan enable*, *PID A enable*, *PID B enable*: what is on **while LOCKED** (usually: scan off, PID A on).
  - *Trigger type*: OFF (only Lock Now), Time trigger, Level Trigger, Level+time Trigger.
  - *Time trigger*: delay after the scan floor, in ticks of 8 ns or with units (`16.58 ms`, `20 s`; see
    [below](#typing-values-with-units)); shown as T below (typing `16.58 ms` gives 2072500, T = 16.580 ms, as in
    the screenshot; the test configuration uses 2072622). 0 = OFF, up to 4294967295 =
    34.36 s (32 bits since v2.3.15; it was limited to 17.18 s).
  - *Signal for trigger*, *Level trigger* (counts or `V`/`mV`, shown in mV below), *trig upward?*: for the level trigger.
  - **Choose from graph**: the next click on the plot sets the time (and/or level) of the trigger. A second
    click on the button (*Cancel*) or Esc cancels it. A red warning appears if the scope is not in
    Normal/Single + External + Scan floor (the only setup where t = 0 of the plot is the scan floor).

- **Re-lock system** and **Step Responce Measurement** (open them with their titles):

![Re-lock, step response and Monitor](.Usage/panel_relock_monitor.jpg)

  - Re-lock: *Error Enable* with `|error| >` threshold, *Signal Enable* with a signal `<` threshold,
    *RL reset*. Not tested on this version (see [App.md](App.md#re-lock-and-step-response)).
  - Step response: *Jump ctrl_A*, *Jump ctrl_B*, *Freeze during step* (A/B out, A/B int), *Start Step Responce*.

How the lock control works inside: [`lock_control.md`](../lock_in+pid_plus/doc/lock_control.md).

### Streaming

See the Outputs screenshot above.

- **IP** (the *IP* button fills in the address of the computer running the browser), **Port** (6000 for
  the server of `resources/streaming`), **Streaming Rate** (1.95 MS/s .. 1.9 kS/s; 0.98 MS/s is the fastest
  continuous rate).
- **Prepare Streaming** starts `c/streaming` on the board; **Start** / **Stop** send the data.
- Start the receiver on the computer first (`resources/streaming/server`, or `nc -l <port>`); details in
  `resources/README.md`.

### Right panels and displays

![Lock-in display and Monitor, with the loop closed (base App v2.3.24: the display is called "Harmonic Lock-in" and also shows F1..F3)](.Usage/panel_harmonic_lockin_display_locked.jpg)

- **Trigger**: *Source* (Channel 1, Channel 2, External), *Mode* (Auto, Normal, Single), *Edge*, *Level* (in V, or in
  ADC counts in Raw Mode, −8192 … 8191, since v2.3.29), and the *Single* button. External uses the *Ext Trig* of the Oscilloscope panel.
  **Auto** (since v2.3.26) waits for the trigger as *Normal* does (the *Level* of the source channel, or the
  *Ext Trig* with Source = External) and forces an acquisition only when no trigger comes within a time limit:
  the largest of 0.25 s, 1.1 × the window + 50 ms and, when the period of the Ext Trig is known (Scan floor /
  Scan ceil with the scan running, ref. period), 1.1 × that period + 50 ms; at most 80 s. So with Ext Trig = Scan
  floor, t = 0 is the scan floor in Auto too (a 30 s scan in a 0…29.4 s window waits up to 33 s and every scan is
  acquired from its floor), and without a trigger (scan stopped or locked with the ramp off, Ext Trig None, a level
  the signal never crosses) the traces keep coming: every 0.25 s plus the acquisition for short windows. As before,
  an Auto acquisition starts at the trigger (no negative times). Up to v2.3.25 Auto triggered at once, at any phase
  of the scan (Scan floor seemed to trigger at the ceiling). The *Level* field and line work in Auto too.
- **Range**: buttons for the X and Y scales and offsets.
- **Measure**: min, max, amplitude, average, frequency and period of each channel.
- **Gain settings**: probe attenuation (1x/10x) and LV/HV jumper setting of each input (scale of the display).
- **Lock-in** (below the plot): X, Y, R, φ in volts (demodulated at *Harmonic* × f; since 2.2.2 with the input
  calibration of the *Lock-in input*, see [Volts in the display](#volts-in-the-display-calibration-222)). Raw Mode:
  `X [int]` … and the 28-bit integers (the titles come back to `X` … with Raw Mode off since 2.2.2).
- **Monitor**: mean and standard deviation of the error over ~1 s, in counts.

In the screenshot the loop is closed (LOCKED, Mode Auto), so X, Y, R, φ and the Monitor are steady (error std
26.87 counts). During a scan these values change all the time and a reading is only an instant of the sweep.

### Slow scans

With windows of 1.5 s or more (e.g. a 30 s ramp) the scope reads its memory while the FPGA is still writing it.
Since v2.3.23 (CHANGELOG v2.3.23):

- **Reset zoom** on a scan of period T ≥ 1.5 s (Ext Trig = Scan floor / Scan ceil / ref. period) sets the window
  to 0 … 0.98 × T (at least 50 ms before the next trigger), so that the scope is armed again in time and every scan
  is acquired. Shorter periods keep one whole period. The rising half of a triangle (second click with Scan floor,
  2.2.0) is 0 … T/2: it already ends half a period before the next floor, so no 0.98.
- **Lock osc. screen** (2.2.0) uses 0 … T/2 with a triangle and the same window as Reset zoom (0 … 0.98 × T) with a
  sawtooth, and keeps it when the ramp changes; its time zoom works on an incomplete trace
  ([Lock osc. screen](#lock-osc-screen)).
- The trace is drawn **while it is acquired**, only with valid points of the current acquisition (it starts and
  ends at the valid ones, never mixed with an older lap of the memory, and the previous trace is not left to the
  right). In Normal mode the **whole trace is only seen near the end of each scan**: between the end of the
  window (0.98 × T) and the next scan floor.
- **Capture Lock** works with slow scans (Time trigger, Level trigger and Lock Now): the lock request is held until
  the scope has loaded its **history before the lock** (the part of the window before t = 0; banner "loading the
  scope history before the lock (x s)"), then the lock is applied and the capture is drawn as it is acquired
  ("lock captured, acquiring the trace..."). Lock Now on a slow window therefore locks after that history (e.g.
  9 s for a 30 s window), on purpose.
- (FPGA) A time trigger armed after the ramp was stopped (e.g. right after releasing a lock) waits for the next
  scan floor instead of firing in the middle of the scan.

![Slow scan: 30 s triangle, Reset zoom 0 … 29.4 s (0.98 × T), whole trace](.Usage/slow_scan_30s.jpg)

In the screenshot: `lock_mode` with *Ramp period* 187499 (τ = 30.00 s, f = 33.33 mHz), ±5000, Trigger External /
Normal / Scan floor, Reset zoom → 0 … 29.4 s; ctrl_A and error complete up to 29.45 s (1024 points), with the
zero crossings of the error at ≈ 7.8 s and ≈ 22.3 s.

## Volts in the display: calibration (2.2.2)

Port of lock_in+pid 2.2.17 (same rules, adapted to the signals of this App). The FPGA works with integers (14-bit
counts, $-8192 \ldots 8191$). What one count is in volts depends on the board: the gain of each input (LV / HV
jumpers), its offset and the full scale of each DAC are stored in the EEPROM. Since 2.2.2 the controller reads every
format of that EEPROM (the old format 1 and the universal format 5 / 6 of the STEMlab 125-14 **Gen2** boards and of
Gen1 boards recalibrated with the OS 2.x calibration App; before, IN1 read a constant > 30 V and IN2 ~0 V on those
boards), subtracts the ADC offset as the official library (it was added) with the LV offset in LV, and on Gen2 takes
a DAC full scale of 2 V. The user zone is used and, if it is not valid, the factory zone; out-of-range values give
nominal values and a warning next to the title of the page (read-only parameter `calib_status`: 0 user zone, 1
factory zone, 2 nominal). The page and the scope use that calibration **only for what they show** (and for the integer
that a voltage typed with units gives): the FPGA gets exactly the same integers as before for the same settings.

A value $n$ of a signal is shown as

$$
V = (n + c)\,\frac{k}{8192}
$$

with $k$ the voltage of 8192 counts and $c$ a correction in counts, chosen by the kind of signal (same rules in the
controller, `src/sig_scale.h`, for the traces, the Measure table and the scope trigger, and in the page, block
`[CALIB DISPLAY]` of `index.html`, for the labels; the 12 read-only parameters `calib_*` give the page the values of
the EEPROM). Raw Mode off:

| Signal | $k$ | $c$ |
|---|---|---|
| in1, in2 (scope traces, Measure, trigger, labels) | full scale of that input in its range (*Gain settings*: Channel 1 = IN1, Channel 2 = IN2) × probe attenuation | ADC offset of that input and range |
| in1-in2 (*Signal for trigger* 14) | mean of the IN1 and IN2 full scales of the range in use (× probe). IN1 and IN2 with different range or probe: mean of the LV full scales (approximate) | 0 |
| Lock-in displays under the scope (X, Y, R; labels only) | input calibration of the *Lock-in input*: in1 → IN1 full scale (range × probe), in2 → IN2, in1-in2 → the mean above; other inputs (cos_ref, sin_ref, x_ref, aux_A, Ramp A): nominal 1 V | 0 (demodulated values) |
| pidA_in / pidB_in and the PID set points | **nominal** 1 V for every input of the PID, also in1 (9) / in2 (10) / in1-in2 (8) (decision of the user, 2026-11-27; see below) | 0 |
| ctrl_A, ctrl_B (what an output gives) | full scale of the DAC of the output they go to (*Out1* / *Out2*); not routed: the DAC where another signal of its chain (PID A out, aux_A) is routed, else OUT1 for ctrl_A and OUT2 for ctrl_B | −DAC offset when routed directly to that output (volts at the connector), else 0 |
| out1, out2 (scope signals 23 / 24: the integers that the DACs get, modulation included) | full scale of that DAC | −DAC offset |
| Everything else: error, Xo, Yo, signal_i, PLL error / locked, Ramp A / B, PID A / B out, aux_A / aux_B, cos_ref, sin_ref, x_ref, y_ref, ext. ref (bin), routed to an output or not | **nominal** 1 V (8192 counts = 1 V, the factory conversion, the same on every board) | 0 |

- **ctrl = ramp + PID out** holds in counts, not exactly in volts: ctrl_A / ctrl_B are shown with the DAC full scale
  and offset, the ramp and the PID output with 8192 counts = 1 V. E.g. Gen2 with ctrl_A on Out1, ramp 5000 counts and
  PID out 0: Ramp A reads 610 mV and ctrl_A $(5000 - 290)\cdot 2.321/8192$ = 1334 mV; RP2 (Gen1, DAC 1.0489 V):
  610 mV and 640 mV.
- **PID inputs in1 / in2 / in1-in2** (PID input 9 / 10 / 8): **nominal**, 8192 counts = 1 V, offset 0, as every other
  PID input and as in all the lock-in Apps (**decision of the user, 2026-11-27**; 2.2.2, 3rd commit). E.g. RP2: set
  point 1000 counts with PID input in1 → `122.07 mV`. Up to the 2nd commit of 2.2.2 they took the input calibration
  (in1 / in2 with their ADC offset, the mean for in1-in2: `147.71 mV` on RP2). Kept as a one-line switch:
  `RP_SIG_PID_IN_CALIB` (0) in `src/sig_scale.h` and `calib_pid_in_calib` (`false`) in `[CALIB DISPLAY]` of
  `index.html`, changed together (1 / `true` gives back the input calibration).
- **Number format of the lock-in displays** (2.2.2, 2nd commit): plain decimals with an SI prefix, with at least the digits of the
  integer part (`116 uV`); never exponential notation (bug 11: with in2 in HV a display read `1.2e+2 uV`).
- **Labels of the page:** Ramp hig / low lim, mVpp and mVdc, the *freq* tab (Amp. p-p, Offset, low, high): nominal;
  PID A / B set point: nominal (any PID input); $V_\mathrm{trg}$ of the level trigger: scale of its *Signal for trigger*
  (in1 / in2 / in1-in2 calibrated, the others nominal); the lock-in displays: scale of the *Lock-in input*; *Ref.
  hysteresis*: full scale of IN1 (IN2 with *Reference* IN2), no offset.
- **Typed voltages** (*Level trigger*, *Amp. p-p*, *Offset*, click on the plot for the level trigger) are converted with
  the same scale: $n = \mathrm{round}(V \cdot 8192 / k - c)$ (without $c$ for an amplitude), so the integer that the
  FPGA gets is the one that gives the voltage typed (within half a count). Plain numbers are counts as always. Also in
  Raw Mode.
- **Raw Mode:** no scale and no offset anywhere: the labels show the integers (`counts`; `3124 counts pp`,
  `0 counts dc`), and the titles of the lock-in displays say `X [int]`, `ϕ [deg]` … (back to `X`, `ϕ` … with Raw Mode
  off: up to 2.2.1 they stayed `X [int]`).
- **Gen1 boards (format 1, e.g. RP2):** inputs 1.0000 V / 20 V as before, LV offsets of the EEPROM (RP2: IN1 +210,
  IN2 −20 counts, +25.6 / −2.4 mV) subtracted in LV; **ctrl_A / ctrl_B / out1 / out2: the DAC full scale of the
  EEPROM, 1.0489 V on RP2, so their traces show 4.9 % more than up to 2.2.1**. Ramp, PID out, aux and references:
  8192 counts = 1 V as before. On a board without calibration: nominal values (1 V / 20 V, DAC 1 V; 2 V on Gen2), the
  same labels as before.
- **Gen2 (STEMlab 125-14 v2.0, format 5 / 6):** LV ≈ 1.15 V, HV ≈ 28.9 V and DAC ≈ 2.32 V (Hi-Z) per 8192 counts, DAC
  offsets of ≈ 300 counts (≈ 82 mV).
- **Configs and Python:** the parameters of the lock-in, ramp, PIDs and level trigger are integers in the configs and
  in the registers, so a config saved on one board loads the same integers on another (the volts shown differ by the
  calibration of each board). The scope *Level* (volts mode) and the Y zoom are saved in volts. The Python client
  still uses its own conversion ([Remote.md](Remote.md)).
- The scope channel that shows in2 uses the range of IN2 (*Channel 2*) since 2.2.2; it used the settings of its own
  channel (*Channel 1* for OscA). The scale of a scope channel follows Out1 / Out2 and the PID input switches too.
- The scope *Level* field shows the volts rounded to one decimal more than one ADC count needs (5 decimals at
  $\pm 1.08$ V, 4 with a probe ×10 or HV); the level itself is not rounded.

## Typing values with units

Since v2.3.16 the **Time trigger** and **Level trigger** fields of *Lock Control → config* are text fields that
accept a number with a unit (`index.html` l. 2809-2838: `parseTrigTime()`, `parseTrigLevel()`, `input_unit_parsers`):

| Field | Without unit | Units | Range | Examples |
|---|---|---|---|---|
| Time trigger | ticks of 8 ns | `s` (`seg`), `ms`, `us` (`µs`), `ns`, `tick(s)` | 0 .. 4294967295 (34.36 s); larger values are clamped; a nonzero time below one tick is 1 tick | `16.58 ms` → 2072500, `20 s` → 2500000000, `16,58ms` → 2072500 |
| Level trigger | counts | `V`, `mV`, `count(s)` | −8192 .. 8191 (clamped) | `0.1 V` → 819, `-50 mV` → −410 (2.2.2: volts with the calibration of the trigger signal, see [above](#volts-in-the-display-calibration-222); the examples are for 1 V / 8192 counts) |

**Rule of the lock-in fields (2.2.2):** a value **with units** (`V`, `mV`) is converted with the scale of its signal
([above](#volts-in-the-display-calibration-222): calibrated for in1 / in2, in1-in2 and ctrl_A / B; nominal 8192 counts =
1 V for the rest); a value **without units** is the integer of the FPGA, unchanged. The same with Raw Mode on and off.

- Decimal point or comma; the space between number and unit is optional; units are not case sensitive.
- The value is sent when the edit ends (Enter or leaving the field); then the field is rewritten in ticks /
  counts and T / V_trg below it are updated. Escape restores the previous value.
- An empty or invalid text (`abc`, `-5 ms`) is not sent: a red hint appears below the field and the last value
  comes back. The mouse wheel changes the value by one tick / count.
- Values above $2^{24}$ ticks (134 ms) go through the float parameters of the C controller and are rounded to a
  multiple of 2 to 256 ticks (e.g. `19 s` = 2375000000 is written as 2375000064, 0.5 µs more); see
  [FPGA.md](FPGA.md#lock-control-auto-lock).

Tested on the board (v2.3.16): `20 s`, a pasted `19 s`, `16.58 ms`, `16,58ms`, empty / `abc` / `-5 ms` (nothing
sent), `0` (OFF), `40 s` (→ 4294967295), wheel, Escape; `0.1 V`, `-50 mV`, empty (`reportes/lock-in_pid_h.md`).

![Time trigger typed as "20 s"](.Usage/time_trigger_units_20s.png) ![Time trigger "40 s", clamped to 34.36 s](.Usage/time_trigger_max_34s.png)

Since 2.2.0-rc2 **Ramp period** (tab *period* of the Ramp Controller) is also a text field with units: steps, or the
whole period of the ramp in `s`, `seg`, `ms`, `us` (`rampStepParseField()` in `input_unit_parsers`), sent with Enter or
when leaving the field and rewritten in steps ([Tabs period and freq](#tabs-period-and-freq)). The fields of the
*freq* tab accept units too (*Frequency* in Hz / kHz / mHz…, *Amp. p-p* and *Offset* in counts or `mV` / `V`).

Other fields still have older unit conversions in the JavaScript, but they are `<input type="number">` fields: the
browser does not give a text with letters to the page (`.val()` is empty), so those conversions can not be reached from
the UI (the same was found for *Ramp period* in 2.2.0-rc2, CHANGELOG):

| Field | Conversion in the code | Usable from the page |
|---|---|---|
| Ramp hig / low lim | `V`, `mV` → counts (`lock_ramp_step_update()`, l. 2163-2180) | no (use *Amp. p-p* / *Offset* of the *freq* tab) |
| PID A / B sp | `V`, `mV` → counts (l. 2302, 2417) | no (not tested on the board) |

The fields of the *Lock-in reference* are text fields and accept units: *Frequency* (`Hz`, `kHz`, `k`, `MHz`, `M`,
`mHz`, exponents: `parseLiaFreq()`) and *Demod. phase* (counts, or `deg` / `°`: `parseLiaPhase()`); *Harmonic* only
an integer 1 … 32 (`parseLiaHarm()`), see [Lock-in reference](#lock-in-reference).

## Procedures

These procedures follow `test_files/lock_test.md`, the procedure used to test every version on the board.
The example numbers are those of the test configuration `test_files/lock_in+pid_plus__lock_mode.json` (the same
lock-in, ramp and PID values as `lock_in+pid_harmonic__lock_mode.json`, with the reference of this App: internal,
`lia_ftw` = 26·65536 + 416 = 1704352 → 49603.1716 Hz, *Harmonic* 1, `pll_lat_comp` 184) and of
`lock_in+pid_harmonic__scan_mode.json`: a system with a resonance (a peak) whose control input is OUT1 and whose
response is measured on IN1.

### 1. Scan and see the response of the system

1. **Outputs**: Out1 = `ctrl_A`.
2. **Ramp Controller**: limits ±5000 (±610 mV), period 400 (triangle: 64.16 ms; typing `64.16 ms` gives the same
   step), *Scan enable* checked.
3. **Lock Control**: *Scan enable* button on, *PID A enable* off.
4. **Oscilloscope**: OscA = `Ramp A` (or `ctrl_A`), OscB = `in1`; Ext Trig = *Scan floor*.
5. **Trigger**: Source *External*, Mode *Normal* (picking an Ext Trig already sets them, v2.3.24). Press
   **Reset zoom**: the window goes from 0 to one period of the ramp (0 … 64.16 ms) and t = 0 is the scan floor.
   The preset `in1|ctrl` sets the same pair in one click (with in1 on Channel 1 and ctrl_A on Channel 2).

The response of the system (the peak) appears on Channel 2 at the same position in every sweep.

Alternatives since 2.2.0: in step 2 use the **freq** tab (e.g. Frequency `15.59 Hz`, Amp. p-p 10000, Offset 0), and
instead of step 5 check **Lock osc. screen**, which sets the trigger and the window of the rising half of the
triangle (0 … 32.08 ms: each peak of the response appears once) in one click. Then a **box selection** (or SHIFT +
wheel) around the peak narrows the scan to that zone at the same frequency: the peak gets wider on the screen, which
is a quick way to find the limits of a scan for the lock ([Lock osc. screen](#lock-osc-screen)). Without Lock osc.
screen, a second click of *Reset zoom* also shows the rising half
([Reset zoom](#reset-zoom-whole-period--rising-half)).

### 2. Configure the lock-in to get an error signal

The lock-in, with a small modulation added to the control signal, gives a signal proportional to the
derivative of the response with respect to the scan: it crosses zero at the maximum of the peak, which is
the error signal for the PID.

1. **Lock-in modules**: Lock-in input = `in1`; *Lock-in reference*: Frequency 49603.1716 Hz (`49.6 kHz` gives
   49599.9993 Hz, also fine), Reference internal, Harmonic 1, Demod. phase 0; *A Out1* = 100 (modulation of ≈ 6 mV
   added to OUT1); X & Y filter 262 µs | 607 Hz, order 2; Amplification ×32.
2. Look at `Xo` and `Yo` (OscA/OscB) during the scan: change *Demod. phase* (the wheel is handy) or choose the
   component (X or Y) that gives a clean dispersive curve with a zero crossing at the peak. With *Harmonic* 2 the
   lock-in gives the curvature of the peak instead (extreme at the top, no zero crossing there; seen on the board in
   2.1.0-rc1): useful to look at,
   not as the error of this procedure.
3. **PIDs modules**: Error signal = that component (`Yo` in the test configuration), offset 0.
4. OscA = `ctrl_A`, OscB = `error` (preset `ctrl|err`):

![Scan: ctrl_A and error](.Usage/scan_mode_peak_normal_scan_floor.jpg)

### 3. Close the lock

1. **PID A**: input = error, kp = −250 (/1024, −0.244), ki = −20 (537 ms, τ = 26.8 ms). The sign of the gains has to give
   negative feedback around the zero crossing (try the other sign if the lock runs away).
2. **Lock Control → config**: while locked, *PID A enable* on and *Scan enable* off.
3. Choose the trigger:
   - **Time trigger**: press *Choose from graph* and click on the zero crossing of the error (16.58 ms in
     the example). With *Fire on click* on, the click also fires *Trigger Lock*.
   - Shortcut: press the small **time** (or **level**, **time+level**) button between *Trigger Lock* and
     *Lock Now* and click on the plot: type, value and *Trigger Lock* in one go (steps 3 and 4).
   - **Level trigger**: Signal for trigger = error, Level = a value the error reaches just before the
     crossing (5085 counts, V_trg = 621 mV, in the test), *trig upward?* according to the slope.
   - **Lock Now**: locks immediately wherever the ramp is (useful only when the system is already near the
     point).
4. Press **Trigger Lock**. The state goes OFF → ARMED → LOCKED in the next sweep; with *Capture Lock* the
   scope shows the closing of the loop (t = 0 is the lock) and keeps it frozen:

![Lock captured with the time trigger](.Usage/capture_lock_time_trigger.jpg)

With the level trigger the lock is placed at 30 % of the window:

![Lock captured with the level trigger](.Usage/capture_lock_level_trigger.jpg)

Fire on click on a frozen capture moves the lock point and locks again (GIF):

![Fire on click](.Usage/fire_on_click.gif)

If *Choose from graph* shows the red warning, t = 0 of the plot is not the scan floor and the time taken
from the click would be wrong:

![Choose from graph warning](.Usage/choose_from_graph_warning.jpg)

The frozen capture ends (and the scope settings saved before the capture are restored) with trigger mode
Auto/Normal, *Single*, **AUTO**, a change of source or Ext Trig, unchecking *Capture Lock*, or a release
while waiting. *Autoscale* keeps it.

### 4. Check the lock and release it

1. Set the trigger Mode to **Auto**: the ramp has stopped and the error stays at 0 (OscA = `ctrl_A`,
   OscB = `error`):

![Locked: ctrl_A and error](.Usage/locked_auto_ctrlA_error.jpg)

2. With OscA = `in1` (preset `in1|err`) the signal stays at the top of the peak (1.01–1.03 × the peak in the tests):

![Locked: in1 and error](.Usage/locked_auto_in1_error.jpg)

3. The **Monitor** panel shows the mean (≈ 0) and the std of the error: ≈ 27 counts ≈ 3.3 mV with kp = −250
   (26.85 counts in the [screenshot](#lock-control) of the Monitor; `test_files/lock_test.md`). With the kp = −500 of
   the configurations before 2026-10-12 it was ≈ 60 counts ≈ 7–8 mV.
4. **Release**: a second click on *Trigger Lock* (or *Lock Now*), or a click on *Scan enable* (restarts the
   scan with the PIDs as they were).

A lock can also be closed and checked without the web page, with `py/lock_from_registers.py` on the board
or over HTTP (see [Remote.md](Remote.md)); the page follows the state without sending anything.

## Saving and loading configurations

**Config** opens the configuration dialog:

![Configuration dialog](.Usage/config_modal.jpg)

- *Save in browser* stores all the parameters (and the Capture Lock / Fire on click preferences) under the
  *Config Name* in the browser (`localStorage`, key specific of this App). *Save as file* downloads a JSON.
- The list shows the saved configs with *del*, *download* and *load*. *Load file* adds a JSON file to the list
  (then press its *load*).
- **Don't turn on PIDs and Ramp on config loading**: **unchecked by default** (since v2.3.26; up to 2.3.25 it was
  checked). Unchecked, *load* (also of a *Load file*) sets the ramp (*Scan enable* and the Lock Control ramp
  enable) and the PIDs as they are in the config: a config saved while scanning loads scanning. Checked, a loaded
  config never turns them on (useful when the outputs are connected to an experiment). The same option applies to
  the restore of the last config / tab state after a start / *Restart*. A lock request (*Lock Now*, *Trigger Lock*) is never
  loaded. The option is not saved: every page load starts with it unchecked.
- Configs are per browser, not stored on the board.
- **Load last config on init** (since v2.3.27): **checked by default**; the choice is kept in the browser
  (`localStorage`, key of this App). The page saves the current settings automatically every ~2 s (the *last
  config*, also in `localStorage`). Checked, each time the page starts the App (main menu, new tab, F5) it restores
  the last config; unchecked, the App starts with its defaults. The ramp / PIDs of the restored config follow the
  option above; a lock request is never restored.
- **Load last config** / **Reset to defaults** (since v2.3.27): close the dialog and restart the App (the page reloads,
  the FPGA is reloaded: outputs and lock are reset) with the last config / with the default parameters of the App (as
  a fresh start: lock open, ramp stopped, PID gains 0), whatever the checkbox says. After *Reset to defaults* (or an
  open with the box unchecked) the last config is kept until a parameter is changed, so *Load last config* brings it
  back.
- **Time window** (v2.3.17): *load* applies the time window of the config in the units it was saved with.
  The config keeps `xmin`/`xmax` in the time units of the moment it was saved (µs, ms or s); the page converts
  them to seconds, sets the window in the current units and then takes the window and units that the server
  ends with (the answer of the last of the 5-9 POSTs of a load), so page, axes and server agree. The scale values
  that the server derives (`time_units`, `time_range`, `gui_xmin`, `gui_xmax`, `forcex_flag`) are not loaded nor
  sent. Up to v2.3.16 the window was taken in the units of the server (`lock_mode`, saved in ms, loaded with the
  scope in µs gave −2…33 **µs**) or not applied at all. Tested on the board: 14/14 loads (from 0-131 µs,
  10-120 µs, 0-10 ms, 0-2 s, and a config in µs loaded with the page in ms).
- A load ends a frozen lock capture (the config brings its own scope settings).
- *Lock osc. screen* and the active tab of the Ramp Controller are not saved in the configs (2.2.0). A load changes the
  ramp, so with *Lock osc. screen* on the window follows it.

![lock_mode loaded with the scope in µs: window −2.07…33.49 ms (v2.3.17)](.Usage/config_load_lock_mode_window.jpg)

## Saving data

*Save Data* gives the data of the plot as Python/Numpy vectors, Matlab/Octave vectors or CSV (save as a
file, copy or show).

## Several clients and Restart

Only one browser tab should control the board. When another client (another tab, the main menu, another
App) takes the board, the page stops polling and shows a dialog:

![Another client took control](.Usage/restart_modal.jpg)

*Restart* restarts the App and restores the state of this tab (if the other client loaded the same App,
the FPGA is not reloaded), with *Load last config on init* checked or not. On Ecosystem 2.0 the page also enters a "cautious mode" when the board answers
slowly, and waits until it answers fast again.

## Known limitations of the interface

- The **Slow outputs** selectors have no effect; the **R|Phase Mode** button is disabled.
- *Time trigger* values above $2^{24}$ ticks (134 ms) set from the page are rounded to the float32 grid (≤ 1 µs).
- *Ramp hig lim* / *Ramp low lim* (tab *period*) and the *PID set points* do not accept `mV` / `V`: they are
  `<input type="number">` fields ([Typing values with units](#typing-values-with-units)); use *Amp. p-p* / *Offset* of
  the *freq* tab. Decision of the user (2026-11-27): these fields stay as they are.
- In Raw Mode the units of the Measure table are `int` / `intpp` (the labels of the page say `counts`); decision of the
  user (2026-11-27): they stay as they are.
- The mouse wheel over *Ramp period* does not move the step above $2^{24}$ (16777216 steps; with N = 16000 a period of
  ≈ 2147 s): the parameter travels as a float32, and ±1 rounds back to the same value (granularity 2 … 128 there). At
  the maximum 2147483520, wheel −1 sends 2147483519 and 2147483520 comes back (board test 2.2.0-rc2). Typing a value
  or a period works. (The wheel of the *freq* tab already moves to the next float32 step.)
- After a **reload of the page with a slow scan running** (windows ≥ 1.5 s, continuous update), the X axis follows the
  trace while it grows (0 … 0.2 → 0 … 4.2 s) instead of staying on the window; *Reset zoom* fixes it (board test
  2.2.0-rc2, observation 2; probably older than 2.2.0).
- `loadParams()` keeps the window of the plot in the parameters only when its minimum is not 0
  (`if(options.xaxes[0].min && options.xaxes[0].max)`, `index.html` l. 5734): with a window that starts at t = 0 the
  parameters take the `xmin` / `xmax` of the server instead of those of the plot. Up to 2.2.0-rc3 this let a repeated
  *Force X* undo a wheel / box zoom made from t = 0 before its POST; since rc4 the *Force X* is filtered
  ([Structure.md](Structure.md#time-window-of-the-plot-and-force-x)), but the rule of `loadParams()` is unchanged
  (pending for devAgent).
- The labels of *Signal for trigger* 6-8 show code text (`/*sqXo */ 14'b0`): those options are 0.
- Each change made in the page is a `POST /data`, and on Ecosystem 2.0 each one leaves an open connection in the
  nginx of the board; after ~1000 the board stops answering until nginx is restarted
  ([Remote.md](Remote.md#known-issue-of-the-ecosystem-post-data-leaves-connections-open)).
- Level+time with the time after the level crossing stays ARMED (the level crossing has to happen after
  the time).

These items are listed for devAgent in `docAgent.md`.
