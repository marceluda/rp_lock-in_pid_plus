# lock_in+pid_plus

## v2.2.4 (2026-12-03)
  - FIXED icon of the App in the App menu of Red Pitaya OS 2.07: the menu loads `<App>/info/icon/128.png` (2.04 read
    `info/icon.png`), so the App was shown without its icon. ADDED `lock_in+pid_plus/info/icon/128.png`, `256.png` and `512.png`,
    rendered from `resources/logo2.svg` with Inkscape (`--export-area-page`); `info/icon.png` kept for OS 2.04 and older.
    Only the icon and the version changed. Checked in the App menu of RP2 (OS 2.07).

## v2.2.3 (2026-11-29)

**POST `<App>/data`: the fd leak of POST /data in nginx fixed.** Every `POST /data` (the params sent by the page, its probe of the loaded App, `scope_stop()` / `scope_mode()` /
`scope_auto()` of `control_finn.py`) left its connection open in the nginx worker of the board until the
worker died (1 fd per POST, also on OS 2.07; after ~1000 the web server stops answering; `reportes/nginx_close_wait.md`,
Apps folder). The `rp_module` of the Ecosystem never finalizes those requests. Fix: **port of `lock_in+pid_harmonic`
2.3.34** (commits `3a5f7c1` + `02423fe` of `rp_lock-in_pid_h`, board test PASS on OS 2.07 and 2.04-35 for build 77),
variant **L** of `reportes/portar_fix_nginx_masters.md`: a Lua endpoint of the App, no websocket. GET /data (polling) does
not leak and is unchanged; the App keeps running when the tab is closed. C controller + web page + nginx.conf +
`control_finn.py`; **FPGA unchanged** (`fpga.bit.bin` `f4a55f64…`, `red_pitaya.bit` `018efaa1…`).

- ADDED `location = /lock_in+pid_plus/data` in `nginx.conf` -> `lua/data.lua` (LuaJIT FFI, in the nginx worker): reads the body
  with `ngx.req.read_body()` (the request is finalized: no fd left), checks in `rp_module_ctx` of the rp_module that
  this App is the running one and that the resident `controllerhf.so` (`dlopen(RTLD_NOW | RTLD_NOLOAD)`) is the instance
  the module loaded, then calls `rp_lua_data()`. Same JSON in and out as POST /data; another App running: status ERROR
  and its id ('' if none); a body that is not JSON: status ERROR; more than `PARAMS_NUM` (228) params: status ERROR
  "Too many parameters"; no `rp_module_ctx`: 404 (the clients use POST /data).
- ADDED the App-generic sources **common to the lock-in Apps** (`lockin-transport-common v1`, canonical copy in
  `rp_lock-in_pid_h`, copied with its `resources/sync_transport.sh --apply`, md5 identical): `src/lua_data.c` (frozen
  FFI contract `const char *rp_lua_data(const char *body, int len)`), `src/lua_json.c` / `.h`, `lua/data.lua` (rev 1.1,
  App id from the URI) and the `[LUA DATA]` block of `index.html`. App id of the C answers: `-DLUA_DATA_APP_ID` = the
  App folder (`src/Makefile`); `rpld_*` symbols hidden (only `rp_lua_data` added to the exports).
- CHANGED page: `probeApp()` and `postParamsChunks()` POST through `appDataPost()` to `/lock_in+pid_plus/data`; on **404/405**
  (App installed and nginx not restarted, or an older install) the same body goes to `/data` as before, and the next
  POSTs too, until the next `probeApp()` (page load, Retry, Restart). Timeouts / 500 are not a fallback. Probe timeout
  6 s. Force X, claim / cautious mode, chunks of 600 B, deferred sends: unchanged.
- CHANGED `control_finn.py` (http_version): `_data_url()` / `_data_post()` of `lock_in+pid_harmonic` 2.3.34:
  `<App URL>/data`, `/data` from the first 404/405 (or non JSON) answer on (`rp.osc.data_endpoint` 'app' / 'root');
  "Application not loaded" is not a fallback. Old `control_finn.py` <-> new App: works through `/data` (leaks as before).
- The wheel on *Frequency* / *phase* of the lock-in (one POST per step) and the other wheels of the page were the
  biggest source of the leak in this App (50 steps = 50 fds, `reportes/nginx_close_wait_faseB.md` B2e): now 0.
- Packaging (`Makefile`, as `lock_in+pid_harmonic` 2.3.34 2nd build): `lua/` in `target/`, `make upload` and
  `upload_app.sh`; the zip / tar.gz take only the App entries of `target/` (`PKG_TOP`), `pkg_check` stops the build on
  anything else, and `make tar` writes `archive/<package>.md5` (md5 of every file of the package).
  **After installing, restart nginx** (`systemctl restart redpitaya_nginx`) so that it reads the new location; until
  then the page and the script use `/data` (and leak) but work.
- Tests: `test/lua_data_test.py` (the pilot's, 47 checks),
  `test/lua_data_page_sim.js` (26 checks; the page of 2.2.2 fails 22), `test/rp_module_mock.c`, `test/lua_api_mock.c`;
  the harnesses of `lock_capture_ui_sim`, `lock_ctrl_ui_sim`, `osc_presets_sim`, `config_load_window_sim` load the
  `[LUA DATA]` block; `auto_set_c_sim/run.sh` defines `LUA_DATA_APP_ID`. All the other tests unchanged and passing.
- `controllerhf.so` rebuilt (0 warnings). Package `lock_in+pid_plus-2.2.3-23-devbuild`. Not tested on a board yet (guide:
  `reportes/lock-in_pid_plus/2026-11-29_v223_guia_prueba_fugas.md`, Apps folder).

## v2.2.2 (2026-11-26)

**Calibration of the EEPROM in every format and in the display**: port of lock_in+pid **2.2.17** (released, board test
PASS on RP2; commits `55b76ab`, `32e016f`, `4563c72`, `bfb70d5` of `rp_lock-in_pid`, see its CHANGELOG for the
diagnosis of the Gen2 bug and the history of the rule), adapted to the signals of this App. C controller and web page;
**FPGA unchanged** (`fpga.bit.bin` `f4a55f64…`, `red_pitaya.bit` `018efaa1…`). Package **2.2.2-20-devbuild**.

- FIXED **`src/calib.c` / `calib.h`: the file of lock_in+pid 2.2.17, identical** (md5 `797d4a32…` / `045a9bde…`). The
  EEPROM is decoded by its format (byte 0): universal 5 / 6 (every STEMlab 125-14 **Gen2**, and Gen1 boards recalibrated
  with the calibration App of OS 2.x; before, IN1 read a constant > 30 V and IN2 ~0 V on them) and the old format 1
  (LV offset at `0x34` / `0x38` when the magic is valid). User zone, else the factory zone (`0x1c00`), else nominal
  values (1 V / 20 V, offsets 0, DAC 1 V; 2 V on Gen2); sanity limits LV 0.5-2 V, HV 10-40 V, DAC 0.5-3 V, offsets
  ±1000. `hw_rev` `…_v2.0` → DAC chip full scale 2 V. One line `Calibration: …` in the log. **ADC offset subtracted** as
  the official library (it was added) and the LV offset in LV (`rp_calib_adc_offs()`). On RP2 (Gen1, format 1): full
  scales and DAC as before, LV corrections IN1 +210 / IN2 −20 counts (+25.6 / −2.4 mV).
- ADDED read-only `calib_status` (0 user zone, 1 factory zone, 2 nominal) and a warning next to the page title
  (`calibWarn()`), and 12 read-only `calib_*` params (full scales of IN1 / IN2 in LV / HV, their ADC corrections, DAC
  full scales and offsets) for the page. **Adaptation:** this App numbers the last params from `PARAMS_NUM`
  (`config_tool.py` regenerates the lock params): new `PARAMS_TAIL_NUM` 17 in `src/main.h` (`scope_gen` …
  `sig_gen`, `calib_status`, the 12 `calib_*`, all `PARAMS_NUM - k`), `PARAMS_NUM` 215 → 228, and
  `resources/config_tool.py` writes `PARAMS_NUM` = lock params + 17.
- ADDED **`src/sig_scale.h`** (controller: traces, Measure, scope trigger, `scale_ch1/2`) and the **`[CALIB DISPLAY]`**
  block of `index.html` (labels, typed voltages), same rules, $V = (n + c)\,k/8192$, Raw Mode off only:

| Signal | $k$ (V of 8192 counts) | $c$ (counts) |
|---|---|---|
| in1, in2 | that input, its range × probe | its ADC correction |
| in1-in2 (trigger 14, out_sw 3, PID input 8) | mean of IN1 / IN2 of the range in use (mixed ranges / probe: mean of LV) | 0 |
| lock-in displays X, Y, R | input calibration of the *Lock-in input* (`lock_signal_sw` in1 / in2 / in1-in2; other sources nominal) | 0 |
| pidA_in / pidB_in, PID set points (**plus**) | the PID input: in1 (9) / in2 (10) / in1-in2 (8) as above; any other input nominal (**3rd commit: all nominal, user decision**) | as the input (3rd commit: 0) |
| ctrl_A, ctrl_B | DAC of the output they go to (not routed: the DAC of another signal of the chain, else OUT1 / OUT2) | −DAC offset when routed directly |
| out1, out2 (scope 23 / 24, **plus**) | that DAC | −DAC offset |
| everything else (error, Xo, Yo, signal_i, PLL error / locked, Ramp, PID out, aux, cos_ref, sin_ref, x_ref, y_ref, ext. ref (bin)) | nominal 1 V | 0 |

  Selector tables of this App (`lock.v`): scope 14 x_ref, 15 y_ref, 16 ext. ref (bin), 17 Xo, 18 Yo, 19 PLL error,
  20 PLL locked, 22 signal_i, 23 out1, 24 out2; out_sw 5 x_ref, 6 y_ref, 7 ext. ref, 8 cos_ref, 9 sin_ref, 10 PID A out,
  11 PID B out, 14 aux_A, 15 aux_B (the same for Out1 and Out2); PID input 7 Ramp A, 8 in1-in2, 9 in1, 10 in2, 11 aux_A,
  12 aux_B, 13 cos_ref, 14 sin_ref; lock-in input 0 in1, 1 in2, 2 in1-in2, 3 cos_ref, 4 sin_ref, 5 x_ref, 6 aux_A,
  7 Ramp A.
- CHANGED scope: each channel takes the scale and correction of the signal it shows (it was the IN1 / IN2 full scale of
  channel A / B for any signal, and the HV offset added only for in1 / in2); a change of `lock_out1_sw` /
  `lock_out2_sw` / `lock_pidA_sw` / `lock_pidB_sw` updates the worker. Labels of the page (Raw Mode off): Ramp lim,
  mVpp / mVdc, *freq* tab, PID set points, $V_\mathrm{trg}$, lock-in displays, and (**plus**) *Ref. hysteresis* (IN1
  full scale, IN2 with *Reference* IN2, no offset). Voltages typed with units (*Level trigger*, *Amp. p-p*, *Offset*,
  click on the plot) → $n = \mathrm{round}(V\cdot 8192/k - c)$; plain numbers are counts, in both modes.
- FIXED **Raw Mode = plain integers everywhere**: Measure table without the calibration correction
  (`rp_osc_meas_convert()`), labels in `counts` (`3124 counts pp`, `0 counts dc`), lock-in displays the 28-bit
  registers (they were / 2048), Y range of the plot in `counts`.
- FIXED **titles of the lock-in displays after Raw Mode on → off** (they stayed `X [int]` …: `last_disp_units` read the
  non-existent `#btn_disp_units`), and the scope **Level** field rounded to `trigLevelDecimals()` (it showed
  `0,249999689324`; the level itself is not rounded).
- Tests (new: `test/calib_test.c` 38/38, `test/calib_display_sim.js` 49/49 with 800 cases page = `sig_scale.h` through
  `test/sig_scale_dump.c` and plus checks 1.14c, 1.15b, 1.15c, 4.8c, 4.13, 5.4, `test/disp_labels_sim.js` 7/7, 2.2.1
  fails 4); `raw_trigger_sim` 58/58 (was 53), `auto_set_c_sim` 72 OK (was 64: EEPROM image with the old defaults via
  `fake_fopen()`, 11.17-11.22 of lock_in+pid, 11.23-11.24 plus: pidA_in with input in1, out1), `trig_level_test` PASS,
  the other 15 node sims with the counts of 2.2.1, also on the `index.html` of the package; `node --check` OK. RTL
  testbenches not run (FPGA unchanged).
- Docs: [Usage.md](doc/Usage.md#volts-in-the-display-calibration-222), [Devel.md](doc/Devel.md),
  [Remote.md](doc/Remote.md) (the Python client still parses `calib -rv` with format-1 names, unchanged).
- Board test pending (guide `reportes/lock-in_pid_plus/2026-11-26_v222_guia_prueba_calib.md` of the Apps folder).

### 2.2.2, 3rd commit (2026-11-27) - PID inputs in1 / in2 / in1-in2 nominal (user decision)

- CHANGED **PID inputs fed directly by in1 / in2 / in1-in2** (`lock_pidA_sw` / `lock_pidB_sw` 9 / 10 / 8): shown with
  the **nominal** scale, 8192 counts = 1 V, offset 0, as every other PID input. **Decision of the user (2026-11-27), the
  same in all the lock-in Apps.** The one-line switch of the 2nd commit is now **0 / `false`**: `RP_SIG_PID_IN_CALIB` 0
  in `src/sig_scale.h` (controller: scope traces of pidA_in / pidB_in, Measure, `scale_ch1/2`) and
  `calib_pid_in_calib = false` in `[CALIB DISPLAY]` of `index.html` (PID set point labels and voltages typed with units).
  E.g. RP2 (Gen1, IN1 LV correction +210): PID input in1, set point 1000 counts → `122.07 mV` (it was `147.71 mV`), in2
  `122.07 mV` (it was `119.63 mV`); `0 V` typed → 0 counts (it was −210). The other position (1 / `true`, the input
  calibration of the first commit) is still tested against the C. The FPGA gets the same integers as before.
- Other decisions of the user (2026-11-27), no change: the *PID set point* and *Ramp hig / low lim* fields stay as they
  are (`<input type="number">`, no input with units; use *Amp. p-p* / *Offset* of the *freq* tab for the ramp in volts);
  the units of the Measure table in Raw Mode stay `int` / `intpp`.
- Tests: `calib_display_sim` 52/52 and `auto_set_c_sim` 72 OK (1.14c, 1.14e, 1.15b, 2.2, 2.3, 4.8c and 11.23 follow the switch; 11.23 checked in both positions,
  page = C in both: 800 cases each); the other tests unchanged and passing, also on the `index.html` of the package.
- `controllerhf.so` rebuilt; FPGA unchanged. Package `lock_in+pid_plus-2.2.2-22-devbuild`. Not tested on a board.

### 2.2.2, 2nd commit (2026-11-26) - bug 11: no exponential notation in the lock-in displays; switch of the PID inputs in1 / in2 / in1-in2

- FIXED **bug 11** (found by testAgent in the board test of `lock_in+pid_harmonic` 2.3.33-75): with *Lock-in input*
  in2 and *Channel 2* HV the display F2 = 97 counts read `1.2e+2 uV`. `display_update()` gives `format_oom()` the
  number of digits of the integer of the FPGA (`String(lock_F2).length`) as the precision of `toPrecision()`; with the
  scale of HV ($\times 20$), of a probe ($\times 10$) or after the change of prefix, the value has more digits in its
  integer part than that and `toPrecision()` switched to exponential notation (also at a decade: 99.96 with precision 2
  gave `1.0e+2`). `format_oom()` now uses at least the digits of the integer part (115.7 µV → `116 uV`), also when the
  rounding reaches the next decade (99.96 → `100`) or 1000 (next prefix: 999.96 µV → `1.00 mV`), shows `---` for a value
  that is not finite and keeps the prefixes in p … T. The same function serves every lock-in display of the page
  (X, Y, R, ϕ; also the period T of the reference panel) and the times of the lock capture: no label uses exponential notation any more. Web page only.
- ADDED the **one-line switch of the PID inputs fed directly by in1 / in2 / in1-in2** (`lock_pidA_sw` / `lock_pidB_sw` 9 / 10 / 8), as
  `lock_in+pid_harmonic2` 2.4.16, `_hf` 2.3.23 and `_sq` 2.0.12: `RP_SIG_PID_IN_CALIB` in `src/sig_scale.h` (controller:
  scope traces, Measure, trigger) and `calib_pid_in_calib` in the `[CALIB DISPLAY]` block of `index.html` (labels of the
  page), **default 1 / `true`** (the input calibration of IN1 / IN2 with its ADC offset, the mean for in1-in2, the rule of the first commit of 2.2.2: no change of behaviour; the other lock-in Apps use 0, nominal). Pending decision of the user then (decided on 2026-11-27: 0, nominal, 3rd commit), so that all
  the lock-in Apps match; change both lines together (`test/calib_display_sim.js` checks that they agree and tests
  both positions against the C).
- Tests: `disp_labels_sim` 10/10 (new 11.1-11.3: the real `format_oom()` of the page, the case of the board, a sweep of 331 integers × 2 signs × 12 scales through the real `display_update()`; the page before this fix fails 3 of them), `calib_display_sim` 52/52 (new 1.14e, 2.2, 2.3: the other position of the switch, page = C in both), the other tests unchanged and passing.
- `controllerhf.so` rebuilt; FPGA unchanged. Package `lock_in+pid_plus-2.2.2-21-devbuild`. Not tested on a board.

## v2.2.1 (2026-11-13)

Bug fix of *Force X* (web page only, `index.html`; FPGA `fpga.bit.bin` `f4a55f64…` and C controller the same as 2.2.0 /
2.1.0). Package **2.2.1-19-devbuild**. Bug found by testAgent in lock_in+pid 2.2.16 (Force X 19 of 21) and in h2 2.4.14
(27 of 28), same code as here: `reportes/lock-in_pid/2026-11-13_1806_v2216.md`.
- **Fixed — the 2nd click of Reset Zoom lost when the POST of the 1st one is retried.** nginx hangs ~2 s every ~3 min
  ("Cautious mode ON"). If the POST of the 1st click (0 … T) falls in one of those hangs it gets no answer in
  `post_chunk_timeout` (2 s) and `postParamsChunks()` sends the same body again; the 2nd click (0 … T/2) comes
  meanwhile and its POST waits. The answer of the retry (`forcex_flag` 1 with 0 … T in the new units) was applied by
  `sendParams()` as any forceX: the axis went back to 0 … T, `loadParams()` (it does not keep a window from t = 0) gave
  the window of the server to `params.local`, and the waiting POST sent 0 … T again: T/2 never reached the server.
  Now (`[FORCEX]` block):
  - the answer of a POST during which the page set the X window itself (`xwin_gen` moved since that POST started) does
    not set the window: `forceXStaleKeep()` keeps the window of the page, converted to the time units of the answer
    (the server is in them already), and `xwin_resend` makes the next POST send it (even with no other change; the
    anti-loop guard lets it through);
  - while the page has a window that no POST has sent yet (`xwin_pending`) no forceX of a GET /data is applied (a GET
    started after the 2nd click and answered before the retry did the same), and a forceX of a GET that is not applied
    does not change the time units of the page (`forceXUnitsKeep()`), so the axis is always in `params.local.time_units`.
  - (First round; superseded by the second round below.) The retry kept the same body on purpose (not rebuilt from `params.local`): the timed-out POST may have been
    served and the server may be in other units already (a newer `xmin`/`xmax` in the old units would be read in the
    new ones); `src/main.c` answers the same `xmin`/`xmax` with the forced window while `forcex_state` is 1.
- **Fixed — a parameter changed back to its previous value during a POST in flight was lost.** The retry (or any slow
  POST) carries e.g. kp 150 while the server still has 100; the user sets 100 again; a GET /data answered meanwhile
  (with 100) made it look already on the server, and the answer of the POST put 150 back. Now `post_sent` (the params of
  the POST in flight): for those keys a GET answer does not replace `params.local` and `unsent_base` keeps the sent
  value, so the change is still unsent when the POST is answered. A different new value was already kept before.
- Tests: `test/forcex_race_sim.js` case 5 (POST that times out + retry + 2nd click during the wait, 12 runs: timed-out
  POST lost / served at the end of the hang / plus a GET with the new units before the answer of the retry; kp changed
  during the wait, also back to the old value): 12/12 (`--old` on 2.2.0 fails 5c 12/12 and 5e).

#### Second round (same tag, moved): the timed-out POST that the server did serve

Board test of testAgent with the first round (`reportes/lock-in_pid/2026-11-13_1848_forcex_retry.md`): it worked when the
timed-out POST never reached the server (32/32), but failed always when it did (hook `__serve = true`, the realistic case:
nginx hangs ~2 s and then serves it; pid 0/6, h2 0/2, also _h and sq). `src/main.c` reads `xmin`/`xmax` in its current
units (`time_units` is read-only) and protects a forced window only for `FORCEX_STALE_MS` (1.5 s): the retry with the same
body (0 … 9984 in µs) was read in ms and sent the server to s, and the window the page sent next was ignored (while
`forcex_state` is 1 a window more than 33× away from the forced one is not taken). No C change; in `index.html`
(marked `v2.2.1`):
- `postParamsChunks(.., post_info)`: the retry of a timed-out chunk goes **without `xmin`/`xmax`** (all the other values
  are absolute; a chunk left empty carries `auto_flag` 0, a no-op), and `post_info.window_unsure` makes `sendParams()`
  treat the answer as stale: the window of the page is sent again in the units of that answer (the units of the server).
- Every POST that sends a window checks that the answer has it (`xWindowTaken()`: same window in seconds, tolerance
  $10^{-4}$ of its width). An answer with `forcex_flag` 1 and another window (the server kept its forced one) is also
  stale: the page keeps its window and sends it again after `forcex_hold_ms` = 1.7 s (> `FORCEX_STALE_MS`), up to 3
  times in a row (then it takes the window of the server). While that resend waits, POSTs for other changes go without
  `xmin`/`xmax` and their answers do not set the window either. AUTO cancels a pending resend.
- GET /data: a GET whose forceX is not applied never changes the time units of the page (also with `forcex_flag` 0:
  the server may have ended the forceX while the page still had its window in the old units); the forceX of a GET is
  put on the axis before `loadParams()`.
- Tests: `test/forcex_race_sim.js` with a server model that follows `src/main.c` (forcex_state, ratio 0.03,
  FORCEX_STALE_MS, `GUI_XMIN`/`GUI_XMAX` in float32), new cases 6 (POST served at once with its answer lost, retry; from s
  and from µs; 2nd click before and during the retry, 1 or 2 lost answers; also not served: 16 runs) and 7 (a zoom the
  server ignores in forcex_state, sent again later): 19/19. With the first round (`--old`) 6b, 6c and 7b fail.
- Board test (testAgent, RP2, 2026-11-13; reports in `reportes/lock-in_pid_plus/` of the Apps folder, hook `__hold` /
  `__serve` that holds the answer of the next POST(s) for 2 s): first round (`2026-11-13_1848_forcex_retry.md`, package
  of `a8d4b0b`): PASS with the held POST not served (3/3, variant at 1 s, kp 0 → 150 → 0 = 0); `__serve = true` not run
  here (it failed in pid, h2 and _h, same code). Second round (`2026-11-13_2312_forcex_retry2.md`, `c6a5471`, package
  2.2.1-19, tar.gz md5 `366737f3…`): **PASS** — `__serve = true` with the 2nd click at 0.3 s 3/3 and at 1.9 s 3/3 (from
  µs and from s), two held answers (click at 2.3 s) 1/1, `__serve = false` 1/1, zoom right after the change of units 1/1;
  without hook Reset zoom alternates 9.984 / 4.992 ms, AUTO as before, no POST bursts, no console errors. The hangs of
  nginx that trigger the retry: `reportes/nginx_close_wait.md` (§1 item 6, §2.5).
- Documentation (`doc/Structure.md`: section *A POST retried after a timeout…*; `doc/Devel.md`, READMEs, line numbers
  of `index.html` in `doc/*.md`) updated for 2.2.1 in the commit that carries the tag `v2.2.1`.

## v2.2.0 (2026-11-13)

Release: the code of **rc4** (`b263479`), package **2.2.0-18-devbuild**, tested on RP2
(`reportes/lock-in_pid_plus/2026-11-13_1157_v220rc4.md`: PASS). Web page only (`index.html`): the FPGA (`fpga.bit.bin`
`f4a55f64…`) and the sources of the C controller are those of 2.1.0 (`controllerhf.so` only rebuilt); no new register, the remote control is unchanged. The sections
rc1 … rc4 below are the history of the release candidates. Documentation: `doc/Usage.md` (Ramp Controller, Reset zoom),
`doc/App.md` (ramp), `doc/Structure.md` (Force X).

Summary:
- **Added** — Ramp Controller tabs *period* / *freq* (rc1); *Lock osc. screen* (rc1; rising half of a triangle since
  rc3); *Ramp period* with units `s`, `seg`, `ms`, `us`, the whole period T = N·(step+1)·8 ns (rc2); Reset Zoom
  alternating whole period / rising half with Scan floor and a triangle (rc3); `test/ramp_ui_sim.js`,
  `test/forcex_race_sim.js`, cases C1–C15 of `test/reset_zoom_sim.js`.
- **Changed** — no tooltips on *Ramp period* / *Frequency* (rc3); content of the tabs in a box (rc3); Single turns *Lock
  osc. screen* off (rc2); the step of *Ramp period* is limited to 0 … 2147483520 (rc2).
- **Fixed** — sawtooth period one step short in the τ / f text (rc1); "-0 mV" labels (rc2); implicit global loop
  variables (rc2); stale *Force X* of `GET /data` (rc4); tolerance of the *Lock osc. screen* window $10^{-4}$ (rc4).
- **Notes (pending)** — *Ramp hig / low lim* do not accept mV / V (`<input type="number">`); the wheel over *Ramp period*
  does not move the step above $2^{24}$ (float32); after a reload with a slow scan the X axis follows the growing trace
  (*Reset zoom* fixes it); `loadParams()` does not keep a plot window with min = 0; CLOSE-WAIT connections of nginx
  (Ecosystem); the external reference functions of 2.1.0 are still not verified on a board.


### rc4 (2026-11-13): fixes of the test of rc3 (web page only)
Only `index.html` (and its tests); FPGA and controller the same as rc3 / 2.1.0 (`fpga.bit.bin` `f4a55f64…`). Package
2.2.0-18. Test report: `reportes/lock-in_pid_plus/2026-11-13_1116_v220rc3.md`.
- **Stale "Force X" of GET /data** (testAgent, intermittent, 2 of 4 times). After a POST that changes the time units
  (e.g. a Reset Zoom s → ms) the server answers `forcex_flag` 1 in that POST answer and in every GET /data until the next
  POST. A GET in flight when the 2nd Reset Zoom set 0 … T/2 brought ~70 ms later the window of the 1st click and the
  axis went back to 0 … T. The same persistent flag undid a wheel / box zoom made from t = 0 while its POST was still
  waiting (250 ms debounce): `loadParams()` keeps the plot window in the params only when its min is not 0
  (`min && max`), so only windows from t = 0 were hit. Now the forceX of a GET is applied only if (`[FORCEX]` block,
  `getForceXApply()`): the GET started after the last Reset zoom was answered (`get_epoch === plot_epoch`, as the data);
  the page did not set the X window itself, nor sent / got a POST, since the GET started (`xwin_gen`); and it is not
  the forceX already applied (the flag the server repeats is applied once). `get_epoch` alone was not enough: it only
  moves with Reset zoom / Lock osc. screen, not with the box, the wheel or X±. The forceX of the POST answer is
  applied as before; a forceX that is not stale (another client changes the window and the units) still is. No C
  change.
- **Tolerance of the Lock osc. screen window** 1e-4 of the window (it was 0.1 % / 0.5 %): the axis stayed at
  0 … 5.011 ms for a window of 4.992 ms (0.38 %). The float32 rounding of the server is ~1e-7, and the window is re-fixed
  only when the ramp changes, so no loop.
- Tests: new `test/forcex_race_sim.js` (harness of `lock_capture_ui_sim.js` with the real `sendParams()` /
  `doGetData()` / `loadParams()` / `resetZoom()` and a model of the time range code of `src/main.c`, GET answers with
  the server params of when they started: 2nd Reset Zoom at 25 moments of the polling, wheel zoom from 0 at 25 moments,
  forceX of another client, forceX of the POST answer; 7/7; with `--old` on rc3: 1b fails 4/25, 2b fails 25/25);
  `ramp_ui_sim.js` 7.12 (tolerance, 73/73); `config_load_window_sim`, `lock_capture_ui_sim`, `lock_ctrl_ui_sim`,
  `osc_presets_sim` take the `[FORCEX]` block. All 16 node sims pass.

### rc3 (2026-11-13): second round of corrections of the user (web page only)
Only `index.html` (and its tests); FPGA and controller the same as rc2 / 2.1.0 (`fpga.bit.bin` `f4a55f64…`). Package
2.2.0-17.
- **Lock osc. screen with a triangle: half a period.** The window is the rising half only, 0 … T/2 (from the scan floor
  to the top); sawtooth: one whole period as before. The time zoom (box, SHIFT + wheel, X±) maps that half with the
  straight line of the rise, low at t = 0 and high at t = T/2 (`rampZoomToLims()`; also outside 0 … T/2 for zoom out /
  pan), then the step is recomputed for the frequency of the whole period (N = 2·(hig − low)) and the window goes back
  to the new T/2. *Scan direction*: in `gen_ramp.v` a triangle always rises after the floor (`floor ? +1`), whatever
  the direction (it only reverses the slope for one moment when it is changed), so the first half after the trigger is
  always the rise. Slow scans: T/2 ends half a period before the next floor, so no 0.98 (the continuous update shows the
  half growing from the floor). Reset Zoom with Lock osc. screen on gives its window. The other rules of rc1 / rc2 stay
  (Y free, unchecking keeps trigger and window and gives back the full zoom, Single turns it off).
- **No tooltips** on *Ramp period* (tab *period*) and *Frequency* (tab *freq*), label and input (user: uniformity). The
  help on a click on the *Ramp period* label stays.
- **Box of the tabs.** The content of the active tab is closed on the sides and below by the line of the tabs (1 px
  `#dddddd`, as Bootstrap `.nav-tabs`), so it is clear which controls change with the tab. The inputs keep their width
  and position (checked in a browser: same left / width as rc2).
- **Reset Zoom alternates whole period / rising half** with Source External, Ext Trig = Scan floor and a triangle
  (without Lock osc. screen): first click one period (as before), the next click right after it the rising half 0 … T/2,
  then whole, half … while the zoom is not touched. A zoom by hand (box, wheel with or without SHIFT / ALT, pan, X± / Y±,
  Autoscale, the scope presets), a change of the trigger (Source, Mode, Ext Trig, Edge) or of the ramp (any tab,
  checkboxes, Lock osc. screen zoom, another client / config: the parameters are compared too, and the window on the
  plot with the one set by the last click) start again: the next click gives the whole period. Sawtooth, Scan ceil
  (its first half is the fall), another Ext Trig or Source: as before.
- Tests: `test/ramp_ui_sim.js` part 7 (rise after the floor in both directions on the cycle model, half window in
  triangle / whole in sawtooth, zoom over the half → limits with the frequency kept, wheel in / out, no tooltips, box of
  the tabs; 4.x and 5.8–5.12 changed for the half view: 70 checks); `test/reset_zoom_sim.js` C1–C15 (alternation, Dec,
  break by hand / window / ramp / trigger, sawtooth, Scan ceil, Source, slow scan, Lock osc. screen, handlers that call
  the break: 57 checks). All 15 node sims pass.

### rc2 (2026-11-13): corrections asked by the user after rc1 (web page only)
Only `index.html` (and its tests); FPGA and controller the same as rc1 / 2.1.0 (`fpga.bit.bin` `f4a55f64…`). Package
2.2.0-16.
- **Ramp period in s / ms (tab *period*).** A period written with units was converted to the step of (hig − low) steps,
  half the period of a triangle (10 ms gave a 20 ms scan). Now it uses the formula of the *freq* tab and `gen_ramp.v`:
  T = N·(step+1)·8 ns, N = 2·(hig − low) (triangle), (hig − low) + 1 (sawtooth); the nearest period (`rampStepForPeriod()`,
  `rampParseStep()` in `[RAMP CALC]`). Units `s`, `seg`, `ms`, `us`; a number alone is steps. The τ / f text below the
  field uses the same N in both modes. The field is now a text input (as *Time trigger* since 2.3.16): an
  `<input type="number">` never passed `10 ms` to the page (`.val()` is empty), so the units did not work at all. While
  typing nothing is sent; Enter / leaving the field converts it and rewrites it in steps (`input_unit_parsers`); a text
  that is not valid (or a period with hig lim = low lim) is not sent and the last value comes back.
- **Limit of the step.** `max` of the field was 4294967295, but `lock_ramp_step` is a float32 parameter of the controller
  (`lock.c` writes `(int)value`): at most $2^{31}-128$ = 2147483520 (`ramp_step_max`). Steps and periods written are clamped
  to 0 … 2147483520 and rounded as the float32 register (above $2^{24}$: 2, 4 … 128 apart), as the *freq* tab does.
- **Tooltip of Ramp period** (it was a placeholder): what it is, the units (steps, s, ms) and that the period depends on
  the limits and the mode.
- **Loop variables** that were implicit globals (`window.i`, `window.ii`) are now declared (`var`): Save data
  (`showModalSave()`), `filterData()`, `lpf_update()`, the stored configs (`config_save_storage()`,
  `config_show_storage()`, `config_save_file()`, `config_load_file()`) and the handlers of the number inputs / switches.
  No function read the shared global (checked).
- **"-0 mV".** Labels of Ramp low / hig lim, mVpp / mVdc, the *freq* tab (`rampMv()`) and V<sub>trg</sub> of the lock
  trigger showed "-0 mV" for a value that rounds to zero (e.g. −2 counts): `toFixedNz()`.
- **Single ends Lock osc. screen** (user decision), as the other changes of the scope trigger: trigger and window stay
  as they are, the full time zoom comes back (`rampLockScreenOff()` in `singleUpdate()`).
- Tests: `test/ramp_ui_sim.js` part 6 (57 checks: s / ms in triangle and sawtooth, round trip of T within half a step,
  units, clamp, hig = low, field type / max / tooltip, "-0 mV", Single with Lock osc. screen on / off);
  `test/trig_input_units_sim.js` case 10 (43 checks: "10 ms" typed key by key + Enter in both modes, clamp, not valid,
  wheel); `minor_ui_sim.js` takes the new functions. All 15 node sims pass.

### rc1 (2026-11-12): Ramp Controller tabs and Lock osc. screen

Ramp Controller: tabs *period* / *freq* and *Lock osc. screen* (user request). **Web page only** (`index.html`): the
ramp of `gen_ramp.v` already has all that is needed (step, low / high limits, waveform, the scan floor trigger of the
scope); no new register, no FPGA nor C change (`fpga.bit.bin` the same as 2.1.0).

### Physical relation (from `gen_ramp.v`, checked by `test/ramp_ui_sim.js` part 1 with a cycle model of the RTL and by
`test/ramp_mod_period_sim.sh` on the RTL)
- The output moves one count every `ramp_step + 1` cycles of 8 ns. One period (scan floor to scan floor) is N steps:
  triangle N = 2·(hig − low), sawtooth N = (hig − low) + 1 (the jump back is one step). T = N·(step+1)·8 ns,
  **f = 125 MHz / (N·(step+1))**. Counts: 8192 = 1 V.
- Amp. p-p = hig − low; Offset = floor((hig + low)/2) (low = off − floor(amp/2), hig = low + amp: exact round trip, odd
  amplitudes too); limits −8192 … 8191 (the amplitude is limited for the offset, or the offset for the amplitude).
- `lock_ramp_step` is a float32 parameter of the controller and `lock.c` writes `(int)value`: the freq tab only uses
  steps that reach the register as they are (float32 integers, 2, 4 … 128 apart above 2^24; at most 2^31 − 128).
- The *Ramp period* text (τ / f under the field) used (hig − low)·(2 − sawtooth): the sawtooth lacked the step of the
  jump; now as above.

### Tabs (*period* | *freq*)
- Only the active tab is visible (so only one way of editing at a time). Changing the tab first ends the edit in progress
  (blur: applied) and loads the fields of the new tab from the parameters of the board (plus the changes already sent).
  The last tab is kept in `localStorage`. *Ramp B factor* stays outside the tabs, as it was.
- *period*: the three fields of before, same behaviour (wheel ±1, SHIFT ×10, CTRL ×100, both ×1000, machine units, text
  with the physical value below).
- *freq*: **Frequency** (Hz, or `2.5 kHz`, `500 mHz`, `1e3`): Enter / blur set the step whose frequency is the nearest
  one; the field shows the real frequency, the text below f, τ, step, waveform and the value set if it differs. Wheel
  (user answer): ±1 Hz, SHIFT 10 Hz, CTRL 100 Hz, both 1000 Hz, from the nominal frequency (no drift from the rounding);
  where the integer step can not move that little (or f − 1 Hz ≤ 0), one step of the register in the direction asked
  (never no move; nothing at step 0). **Amp. p-p** / **Offset**: counts (also `mV` / `V`), wheel ±1 ×10 ×100 ×1000, text in
  mVpp / mVdc. Changing Amp. p-p recomputes the step for the frequency set by the user (`ramp_f_nominal`: no drift after
  many changes); Offset does not change the frequency. Step, low and high go in one POST.
- Sawtooth checkbox with the freq tab active (or Lock osc. screen on): the frequency is kept (step recomputed for the new N).
- The four checkboxes in two columns: Scan reset / Scan enable | Scan direction / Sawtooth.

### Lock osc. screen (checkbox under Ramp B factor, off by default)
- On: Ext Trig = Scan floor, Source External, Mode Normal (as choosing an Ext Trig), window 0 … T of the ramp (the
  window of Reset zoom with Scan floor). A Capture Lock in progress ends first.
- The time zoom does not move the window: SHIFT + wheel, a box selection (its Y part zooms Y) and X− / X+ are turned into
  new low / high limits: those the ramp has in the window zoomed (user answer: as seen on the scope, the values of the
  ramp at the ends of the visible window, and the top / floor if one is inside), at the same frequency (step recomputed),
  and the window goes back to one period. A box over the whole view (2 %) changes nothing (Y-only box). Zoom out
  (window longer than T): triangle, same center and amplitude × width/T; sawtooth, the straight line extended. The
  wheel without keys zooms Y only (ALT as before).
- The window follows the ramp: any change of step / limits / waveform (either tab, the wheel, another client, a config
  load) sets it to one period again (only when the ramp changed, and the trace is cleared only if the window changes:
  a zoom that keeps the frequency keeps the acquisition in progress).
- Slow scans / continuous update of the scope (acquisition windows ≥ 1.5 s, `long_acq` in `src/worker.c`: the trace is
  published while it is acquired): the window is 0 … 0.98 T (as Reset zoom since 2.3.23, so that the next acquisition
  is armed before the next floor and every scan is acquired); armed in Normal on the scan floor, so the trace always
  starts at the floor and grows to the right. The time zoom uses the model of the ramp, not the samples: an incomplete
  trace does not matter. After a zoom, the acquisition in progress (old limits) ends and the next one starts on the next
  floor of the new ramp. Periods longer than 68.7 s: clamped to the longest memory (shown in the text).
- Off (user answer): trigger and window stay as they are; only the full time zoom comes back. Choosing another Source /
  Ext Trig / Mode, or AUTO, also turns it off. During a Capture Lock it is suspended (the capture restores its settings).
- Not saved in the configs (UI state, off after a reload).

### Tests
- New `test/ramp_ui_sim.js` (44 checks): cycle model of `gen_ramp.v` (period and value at each time after the scan floor,
  triangle / sawtooth both directions), f → step (nearest frequency, float32 steps, limits), amp / offset round trip and
  clamps, parsers, wheel targets (1/10/100/1000 Hz, minimum move, float32 neighbours), zoom → limits, UI flows (tabs,
  no-drift amplitude changes, sawtooth, Lock osc. screen on / zoom / follow / slow scan / capture / off).
- `minor_ui_sim.js` and `trig_input_units_sim.js` failed since 2.0.2 (`input_wrap` not in their extraction of
  `ScrollIncrement()`): they now take the real `input_wrap`. All 15 node sims pass.

## v2.1.0 (2026-11-12, rc3)

### rc3 (2026-11-12): web UI layout fixed (reported by the user)
- `index.html`: rc1 left three stray closing tags (`</div></div></form>`) after the new Harmonic control (where the
  Output select was): they closed the panel early and the whole page lost its layout. Removed; the HTML is balanced again
  (as in 2.0.3).
- `lock_pll_lat_comp` field: initial value and tooltip said 152 (9.5 clk); now 184 (11.5 clk), the default since rc1.
- FPGA (`fpga.bit.bin` `f4a55f64…`) the same as rc2; package 2.1.0-14.

### rc2 (2026-11-12): pll_phase_off compensated on the harmonic (user decision)
- With the ADPLL (`loc_ext`) the phase of the harmonic is `(N+1)·acc − N·PO` (PO = `{pll_phase_off, 16'h0}`, mod 2^32;
  `lia_ref.v`). `adpll.v` keeps `acc = off_eff = PO + ftw·lat_comp` at the detected edge, i.e. the references have phase PO
  at the rising edge of the reference (latencies compensated). Without the term the harmonic had (N+1)·PO there (−90° →
  −(N+1)·90°); with it, PO for any N: with −90° and a reference sin(θ), x_ref follows sin((N+1)θ) as with N = 0 it follows
  sin(θ). `pll_lat_comp` is not compensated (a delay in time: its phase scales with N+1, as the one of the signal).
  Internal reference: no correction. N = 0: correction 0 (x_ref == cos_ref exactly).
- Pipeline: `ncorr = −N·PO` from registers only (harm × pll_phase_off, 16 bits, then negated and shifted: 2 registers, not in
  the phase path). It is added in the first stage of the multiplier: `pp45 = (m5 ? acc<<5 : m4 ? acc<<4 : 0) + (loc_ext ?
  ncorr : 0)` (m4 and m5 are never both 1, so that stage is still one 32-bit adder). Phase latency unchanged (2 clk).
- Observation (sim, not changed): the DIO0_P reference has 1 clk more latency to `ref_bin` than IN1/IN2 (2-FF synchronizer
  + `pin_d` + `ref_bin` = 4 registers; IN1/IN2 3), so with the pin `pll_lat_comp` 184 leaves −1 clk (−0.16° at 50 kHz, ×(N+1)
  on the harmonic); 200 would compensate it. The 7c test uses IN2 as the reference.
- Page: the red warning "external reference not locking…" (`.lia-warn`, a Bootstrap `.label`, `white-space: nowrap`) was cut at
  the border of the panel (testAgent, rc1): now `display: inline-block; max-width: 100%; white-space: normal`, centered.
- `lia_ref_sim` PASS: model of the harmonic phase updated with −N·PO (7b, every clock); new 7c: reference IN2 (sine 50 kHz),
  in1 = sine at (N+1)·f in phase with it (sin((N+1)θ)), pll_phase_off −16384 / 0 / +5000, N = 0, 1, 2, 31: the model holds on
  every clock and the demodulated phase atan2(Y, X) is the one of N = 0 within 0.01° (−0.02 / −0.01°, 89.98 / 89.99°,
  117.45 / 117.46°), R = A·4095/2. Without the compensation it would differ by N·pll_phase_off. node sims as rc1.
- FPGA: new logic without negative slack (worst to the harmonic stages +0.679 ns, reset of the DSP of N·phase_off; data
  +1.628 `loc_ext` → `pp45`; from them +2.564; in `lia_ref` +0.678; to it +0.268, reset); inherited WNS −0.816 ns
  (544 endpoints, none in `lia_ref`). LUT 71.9 %, DSP 35/80 (+1: N·phase_off). Package 2.1.0-11-devbuild.
- Page: tooltips of Phase offset and Harmonic. `pll_lat_comp` 184 kept; saved configs with 152 are not migrated (user).

### rc1

- **out2 modulation = cos_ref** (`lock.v`): `out_cos2 = mod_out2 * cos_ref` (it was `sin_ref`): Modulation adds the same
  reference to out1 and out2. Page: titles of Frequency / A Out1 / A Out2 updated.
- **One oscillator selection** (`lia_ref.v`): `loc_ext` and `out_ext` merged. After the first lock of the ADPLL the output
  reference (out1/out2) **and** `x_ref`/`y_ref` follow the ADPLL; before it, the internal DDS (as 2.0.x with "Output follows
  external reference"). The input `out_follow` and the register **`ref_out_ext` (0x1D0) were removed**: 0x1D0 is a hole
  (reads 0, `reserved_1D0[1]` in `lock_reg_t` + `_Static_assert`), the other addresses do not move. Page: *Output* control
  removed; the status text says "oscillators: external ref / internal DDS until lock"; the warning "external reference not
  locking: it may depend on own output" is shown when the oscillators are on the ADPLL and it is not locked, or `n_reacq`
  is saturated (7). Old configs / saved states with `lock_ref_out_ext` load without errors (the key is dropped in
  `loadParams()`). `control_finn.set_reference(src)` without `out_follow`.
- **`pll_status`** (0x1B8, 9 bits): bit 7 (was `out_ext`) = bit 8 (`loc_ext`); locked = 397 (as 2.0.x with Output follows).
  `worker.c` (Ext Trig ref. period) keeps using bit 8.
- **Demodulation on a harmonic.** New register **`lia_harm`** (0x1D4, 5 bits, reset 0) = N: `x_ref = cos((N+1)·φ + lia_phase)`,
  `y_ref = sin((N+1)·φ + lia_phase)`, while `cos_ref`/`sin_ref` (outputs) and the Ext Trig "reference period" stay on the
  fundamental. The multiplication is done on the full 32-bit phase (acc of the internal NCO, and of the ADPLL through
  its new output `acc_mon`), modulo 2^32, with a shift-and-add of the 6 bits of N+1 in two registered stages (three
  partial sums, then their sum), and only then truncated to the 14 bits of `DDS_mem`; `lia_phase` is added after it (phase
  on the harmonic). With N = 0, `x_ref == cos_ref` and `y_ref == sin_ref` on every clock (internal or external reference).
  - **Latency:** the phase of `cos_ref`/`sin_ref` (and `ref_trig`) is delayed by the same 2 registers, so all references
    come **2 clk later** with respect to the phase (6 clk instead of 4); relative timing unchanged. With an external
    reference this is compensated with **`pll_lat_comp` default 184** (11.5 clk; it was 152 = 9.5 clk): sim, IN1 100 kHz,
    phase of X −0.01°. Saved configs with 152 give 2 clk of phase lag (−0.58° at 100 kHz, ×(N+1) on the harmonic).
  - With N > 0 the phase of `x_ref` to an external reference is (N+1) × that of the fundamental (`pll_phase_off` −90° →
    −(N+1)·90°): set it with Demod. phase.
  - Page: new *Harmonic* field (Lock-in reference, after Reference) with the multiplier N+1: integer 1 .. 32 (default 1),
    sends `lock_lia_harm` = value − 1; Enter / blur apply, not valid (not an integer, 0, negative, > 32) is rejected and
    the value of the parameters is shown again; mouse wheel ±1 (SHIFT ×10, CTRL ×100), without wrap, a step out of
    1 .. 32 does nothing; text below: "N = …, demod. f = (N+1) × f = …" (f of the ADPLL once locked), in a `clear: both`
    wrapper. The parameter from the server is shown as N+1.
  - `config_tool.py`, `src/` (`lock_reg_t`, params, `lock.c`), `c/lock` (`lia_harm`), `py/hugo.py`,
    `control_finn.set_harmonic(mult)` / `get_harmonic()`, `doc/FPGA.md`.
- Tests: `lia_ref_sim` PASS: new cases 7 / 7b, on every clock the harmonic phase equals a model ((N+1)·acc delayed 2 clk)
  and the fundamental phase equals acc delayed 2 clk, for N = 0, 1, 2, 31, internal reference and ADPLL locked to IN1;
  x_ref period 2520/(N+1) (78.75 clk with N = 31) and 1250/(N+1) with the ADPLL; N = 0: x_ref == cos_ref, y_ref == sin_ref;
  in1 = sine at 2f / 3f: R = A·4095/2 (±0.02 %) only with N = 1 / 2, < 0.07 % otherwise; Ext Trig ref. period 2520 clk with
  N = 2; 0x1D0 reads 0 after a write, `lia_harm` reads back 5 bits. `lock_bus_read_sim` PASS. `lia_ref_ui_sim` 95/95 (Harmonic:
  parse, apply, reject + restore, wheel limits 1 / 32 without wrap, N+1 shown, text; status text and warning without the
  toggle). `auto_set_c_sim` 64/64. `minor_ui_sim` / `trig_input_units_sim` fail as in 2.0.3 (`input_wrap` not defined in their
  extraction, a test issue since 2.0.2).
- FPGA (Vivado 2020.1): new logic without negative slack (to the harmonic multiplier +2.070 ns, from it +3.120, worst path
  from `lia_ref` +0.945, to it +0.342); inherited WNS −0.925 ns (436 endpoints, PID A/B, LPF X/Y, scope; not closed).
  LUT 71.9 %, DSP 34/80, BRAM 20/60.

## v2.0.3 (2026-11-12)

- New App icon (`info/icon.png`, 100×100, same as `resources/icon.png`), by the user. The source logo is now
  `resources/logo2.svg` (`resources/logo.png` / `logo.svg` removed). `info/icon_DEBUG.png` and `info/icon_RELOAD.png`
  removed; the Makefile `rm` of `info/icon_*.png` in `target/` is now `rm -f`, so the build does not fail without them.

## v2.0.2 (2026-11-06)

- Web UI, mouse wheel over the Frequency (`lock_lia_freq`) and Demod. phase (`lock_lia_phase`) fields, as over the other
  number fields: ±1 unit per step, SHIFT ×10, CTRL ×100, SHIFT+CTRL ×1000, applied and sent at once.
  - Frequency: ±1 Hz (×10/×100/×1000), limited to 0 .. 62.5 MHz, then rounded to the ftw (0.0291 Hz steps). It had no
    wheel handler. The steps add to the nominal f of the previous step, not to the rounded one (1 Hz = 34.36 ftw steps:
    adding to the rounded f lost 0.0105 Hz per step).
  - Demod. phase: ±1 count (16384 = 360 deg), wrapping around 0 / 16383. It is a text field (it accepts "90 deg") without
    min / max: `ScrollIncrement()` compared with NaN and never changed it. New `input_wrap` table for fields that wrap.
- Verified on RP2 (2026-11-06): real wheel on both fields (49603.1716 → +1 Hz ×3 → 49606.1716 nominal, ftw 1704455;
  phase 0 → −1 → 16383), SHIFT / CTRL / both with wheel events (+10 / +100 / +1000 Hz and back to ftw 1704352 exactly;
  phase +1 → 0, +10, −100 → 16294, +1000 → 910). Values restored (49603.1716 Hz, phase 0).
- `upload_app.sh`: restructured, same behavior (see its commit); `-w` (web interface only) documented in `-h`; it can be run
  from any directory.

## v2.0.1 (2026-11-05)

- Web UI: the Frequency field (`lock_lia_freq`), the Reference combobox (`lock_ref_sw`) and their labels could not be
  clicked or selected. The text rows under the new controls of "Lock-in reference" (`lock_lia_freq_text`,
  `lock_pll_status_text`, `lock_lia_phase_text`, `lock_ref_hyst_text` and the six of "ADPLL settings") are `col-xs-12`
  blocks without float. They started at the top of the form-group, next to the floated label and input, and covered them
  (position: relative paints above). Their wrapper now has `clear: both`, so they start below the input. The controls
  copied from `_h` use a floated `col-xs-8` there and were not affected. Verified on RP2 with real clicks: Frequency
  50 kHz → `lia_ftw` 1717987, Reference DIO0_P → `ref_sw` 1, and back to 49603.1716 Hz / internal.

## v2.0.0 (2026-11-01, rc4 `e9fcb5d` tested on RP2)

### rc4 (2026-11-01): fixed bug 7 of the board test of rc3 (`reportes/lock-in_pid_plus/2026-11-01_1542_rc3.md`)
- Changing `ref_sw` (IN1 → DIO0_P / IN2) while locked cleared `loc_ext` / `out_ext` for one clock only: the next clock
  the lock of the previous source (`locked` of the ADPLL still 1) set them again, and `n_reacq` was kept, so `x_ref`/`y_ref`
  (and out1/out2 with Output follows) stayed on the old holdover frequency (X/Y beating; "external ref" + warning).
- `lia_ref.v`: any change of `ref_sw` (`sw_chg` = `ref_sw` ≠ previous clock) also **resets the ADPLL** for one clock
  (`.reset(rst | pll_reset | sw_chg)`): acc, ftw, FSM (MEAS), `locked` and `n_reacq` to 0; the holdover of the old source is
  dropped. After any change of source everything runs on the internal DDS until a new lock of the new source.
- `lia_ref_sim` case 4c: locked on IN1 → DIO0_P (Output follows) / IN2 (Output internal) without signal: `loc_ext` =
  `out_ext` = 0 on every clock for 40000 clk, not locked, `n_reacq` 0, `x_ref` = `cos_ref` on the internal DDS (2520 clk).
  With the `lia_ref.v` of rc3 the case fails (loc_ext/out_ext 1 in all 40005 clocks).
- Timing (`lock.v`): a first rc4 build had −0.032 ns on `cos_ref` (DSP of `DDS_mem`) → signal_i mux → PID input mux →
  multiplier of PID B (DSP input without register, inherited); rc3 had +0.330 on the same path (placement). Added
  registered copies `cos_ref_m` / `sin_ref_m` / `x_ref_m` used **only** by the selectors of `signal_i` (3 cos_ref, 4 sin_ref,
  5 x_ref) and of the PID inputs (13 cos_ref, 14 sin_ref): those diagnostic selections come 1 clock (8 ns) later. The
  outputs (Modulation), the scope, `x_ref_d`/`y_ref_d` of the X/Y multipliers and the normal inputs (in1, in2, in1−in2…)
  are unchanged, so the scale and the phase of X/Y with IN1/IN2 are the ones of `_h` / rc3. Side effect: with
  `signal_i` = cos_ref the signal now reaches the multiplier in the same clock as `x_ref_d` (before, 1 clock earlier), so
  that self-test gives Y ≈ 0 exactly (sim: Y 524 instead of −20 364, X unchanged within 0.003 %). New logic: from
  `lia_ref` +0.628 ns, to it +0.284, from the copies +0.719; inherited WNS −0.914 ns (not closed).

### rc3

### rc3 (2026-11-01): "Output follows external reference" option (board test of rc2, `reportes/lock-in_pid_plus/2026-11-01_0101_rc2.md`, row 6)
- With the output following the external reference, on the bench IN1 receives the own output delayed and the ADPLL locks to
  itself (the frequency drifted from 20 kHz to 160 Hz, `n_reacq` saturated). Approved by the user:
- New register **`ref_out_ext`** (0x1D0, 1 bit, the first free address after `y_ref`; a hole of a removed register was not
  reused so that the holes keep reading 0, and `ref_sw` keeps its 2-bit meaning). Page: combobox **Output** in *Lock-in
  reference*: "internal DDS (always)" (0) / "follows external reference (after lock)" (1).
  - 0 (**default**): out1/out2 always on the internal DDS; `x_ref`/`y_ref` follow the ADPLL after its first lock (as 0.9.x
    plus the rc2 wait for the lock). Default 0 because it is safe in any setup: the output can never depend on a reference that
    comes back from it (self-locking), and it never changes frequency or jumps in phase by itself.
  - 1: as rc2 (internal DDS until the first lock, then the ADPLL with its holdover).
- `pll_status` (0x1B8) 9 bits: bit 7 `out_ext` = what goes out (out1/out2 on the ADPLL), bit 8 `loc_ext` = `x_ref`/`y_ref` on the
  ADPLL. Locked: 269 (Output internal) / 397 (Output follows). Ext Trig "ref. period" (page, `worker.c`) uses `loc_ext`.
- Page: "output: internal DDS (forced)" / "internal DDS until lock" / "external ref"; with Output = follows, a warning
  "external output not locking: reference may depend on own output" when the output is external and the ADPLL is not LOCKED,
  or `n_reacq` is saturated (7).
- `control_finn.set_reference(src, out_follow=None)`, `get_pll()` with `loc_ext`. `c/lock`: number of entries from the table.
- `lia_ref_sim`: reset of `ref_out_ext`, 3b with Output follows (no signal: internal, no DC), 4a Output internal after the
  lock (cos_ref period 2520 clk = internal, x_ref on the ADPLL, Ext Trig period 1250 clk, status 269), 4b Output follows
  (status 397, as rc2). `lia_ref_ui_sim` 66/66 (texts and warning).

### rc2

### rc2 (2026-11-01): fixed bug 5 of the board test of rc1 (`reportes/lock-in_pid_plus/2026-11-01_0016_rc1.md`)
- With `ref_sw` ≠ 0, rc1 drove the output reference from the ADPLL NCO at once, also before any lock: in MEAS its ftw is 0,
  so `cos_ref` stayed at +4095 → a DC step of `mod_out1`/2 on out1 (dangerous with an actuator) and, on a loop through the
  system, no modulation → no reference on IN1 → no lock (deadlock). Now (`lia_ref.v`) a register **`out_ext`** selects the
  ADPLL only **after its first lock** (`locked`, bit 0 of the adpll status); it goes back to 0 with rst, `pll_reset`,
  `ref_sw` = 0 or any change of `ref_sw`. With `out_ext` = 0 the output reference **and `x_ref` / `y_ref`** run on the
  internal DDS, exactly as `ref_sw` = 0 (coherent: before the lock the demodulation has no reference either, and `cos_ref`
  = `x_ref` with `lia_phase` = 0 always holds). After the first lock it stays 1 through NO REF (holdover frequency).
- `pll_status` (0x1B8) is 8 bits: bit 7 = `out_ext` (locked with the oscillators on the ADPLL = 141, was 13). The page shows
  "output: internal DDS until lock" / "output: external ref"; Reset zoom / Auto timeout of Ext Trig "ref. period" use the
  ftw of the ADPLL only with `out_ext`; `control_finn.get_pll()` gives `out_ext`.
- `lia_ref_sim`: new case 3b (IN1 selected without signal: not locked, `out_ext` 0, `cos_ref` on the internal DDS with
  period 2520 clk and ±4095, out1 modulated, no DC); status 141 after the lock (IN1 and, after a change of `ref_sw`, DIO0_P);
  `out_ext` 0 back with `ref_sw` = 0. Fixed a stale sample of the monitor of the testbench.

### rc1

First release (version 2.x: Ecosystem 2.0; the 0.9.x versions below were development builds). Decisions of the user
after the board tests of v0.9.0 / v0.9.1 (`reportes/lock-in_pid_plus/`).

### Changed
- **Output reference with an external reference (FPGA, `lock/lia_ref.v`):** with `ref_sw` ≠ 0 the two `DDS_mem` of the
  output reference take the phase of the ADPLL: what *Modulation* adds to out1 (`cos_ref`, `mod_out1`) and out2
  (`sin_ref`, `mod_out2`) is the external reference regenerated, cos on out1 and sin on out2, with a fixed phase to the
  reference (set by `pll_phase_off` / `pll_lat_comp`; `lia_phase` moves only `x_ref` / `y_ref`). With `ref_sw` = 0 it is the
  internal DDS, as before. Without the reference (NO REF) or while re-acquiring, it is what the ADPLL NCO does: it keeps
  running at the holdover frequency (IIR of the ftw of the last locked edges), and at the next acquisition (ALIGN) its phase
  jumps once to the new reference. `cos_ref` = `x_ref` and `sin_ref` = `y_ref` with `lia_phase` = 0, with any reference.
  The 4 `DDS_mem` stay as they are.
- **`ref_hyst` default 64 → 40** (FPGA reset, `config_tool.py`, C, page, docs): with the signal of `dummy_simulator`
  (base of IN1 ≈ −59 counts) the comparator never went down with 64; 40 locked, 16 bounced (testAgent, RP2).
- Page: with NO REF or while the ADPLL measures again (not TRACK), f<sub>meas</sub> and the phase error (values of the
  holdover / last edge) are shown dimmed and marked "(holdover)".

### Fixed
- `format_oom()` (page): a value that rounds to 1000 with the digits shown (e.g. the period of 1 kHz, 0.99999… ms) was
  written "1.00e+3 us"; now it goes to the next prefix ("1.00 ms").

### Tests
- `test/lia_ref_sim.sh`: new case 4b (IN1 external reference: `cos_ref` period 1250 clk = IN1, `cos_ref` = `x_ref`,
  out1 = cos_ref with `mod_out1` 8191, `sin_ref` 312.5 clk after `cos_ref`, the delay IN1 → `cos_ref` does not move with
  `lia_phase` = 90° while `x_ref` does); `ref_hyst` reset 40. PASS.
- `test/lia_ref_ui_sim.js`: `format_oom()` and the holdover marking.
- Timing inherited from `_h` not closed (decision of the user).

## v0.9.1 (2026-10-30, devAgent; C only, same FPGA as v0.9.0)

### Fixed
- **`src/fpga_lock.h`: `lock_reg_t` had no fields for the holes of the removed registers** (`resources/config_tool.py`,
  `main_fpga_regs_def()` ignored the register index). From 0x58 on every field was 0x2C before its register: the controller
  wrote the page settings from `lpf_F0` on into other registers, and read `stream_cmd` from 0x150 (`pidB_SAT` = 13), so
  the worker took the scope as streaming and never armed it (`/data` always AGAIN). Found by testAgent on RP2
  (`reportes/lock-in_pid_plus/2026-10-30_2112_prueba_placa.md`). Now each hole is `uint32_t reserved_XXX[n]`, and
  `src/fpga_lock.c` checks the layout at compile time (`_Static_assert` of `offsetof`: sg_amp0 0x054, lpf_F0 0x064,
  mod_out2 0x08C, ramp_A 0x098, in1 0x0D4, cnt_clk 0x100, pidB_SAT 0x150, stream_cmd 0x188, lia_ftw 0x18C,
  pll_status 0x1B8, y_ref 0x1CC, sizeof 0x1D0; the v0.9.0 header fails 11 of them).
- Checked: the other consumers use names or absolute addresses (`c/lock` index of the table entry since 0.9.0,
  `py/hugo.py` explicit index, `c/streaming.c` / `c/stream_tcp_osc_cmd.c` byte offsets 0x17C / 0x184 / 0x188, page /
  nginx by parameter name).

### Notes from the board test of v0.9.0 (testAgent, RP2)
- FPGA registers and the ADPLL OK; `pll_lat_comp` 152 OK. IN1 as reference with the signal of `dummy_simulator` (a narrow
  peak with its base at about −59 counts) locks with `ref_hyst` ≈ 40: with the default 64 the comparator never goes down
  (base above −64), with 16 or 0 it bounces. The default stays 64 (noise margin for a signal centred on 0); for signals
  whose lower part does not reach −64 counts lower it (UI field "Ref. hysteresis").

## v0.9.0 (2026-10-30, devAgent; not tested on a board)

New App, copy of `lock_in+pid_harmonic` v2.3.30 (`31c8287`), renamed `lock_in+pid_plus` (folder, page, `info.json`,
nginx, Makefiles, `c/`, `py/`, `resources/`).

### Changed (FPGA)
- `gen_mod_h.v` and its tables (`data_*.dat`) removed. New `lock/lia_ref.v` with the modules of `pruebas/DDS`
  (App DDS 0.1.0-6, tested on RP2): `nco32.v`, `DDS_mem.v`, `adpll.v`, `adpll_edge/meas/pd/lock/hold/offeff.v`,
  `div_restoring.v` (copied as they are, md5 of the test 12).
  - NCO of 32 bits for the output reference, `lia_ftw` (0x18C): f = ftw·125e6/2^32. Default 1704352 (49.603 kHz,
    the frequency of `gen_mod_hp` = 0).
  - Four `DDS_mem` (latency 4): `cos_ref` / `sin_ref` (output reference → out1 / out2 through `mod_out1/2`, as before)
    and `x_ref` / `y_ref` (local oscillators of X / Y) = cos / sin of (phase + `lia_phase` (0x190)). The outputs are
    `DDS_mem >>> 1` (±4095), the amplitude of the old tables (4094): same modulation amplitude and same scale of X, Y.
  - `ref_sw` (0x194): 0 internal (x_ref/y_ref from the same NCO; with `lia_phase` = 0 they are cos_ref/sin_ref),
    1 DIO0_P (2-FF synchronizer), 2 IN1, 3 IN2 (comparator with hysteresis `ref_hyst` (0x198), as `dummy.v` of rp_DDS).
    With 1..3 the ADPLL runs and gives the phase of x_ref/y_ref. ADPLL controls: `pll_reset` (0x19C), `pll_kp_sh`
    (0x1A0, 3), `pll_ki_sh` (0x1A4, 8), `pll_phase_off` (0x1A8, −16384), `pll_lat_comp` (0x1AC, 152 = 9.5 clk),
    `pll_lock_thr` (0x1B0, 1024), `pll_blank` (0x1B4, 32); monitor (read only): `pll_status` (0x1B8), `pll_ftw`
    (0x1BC), `pll_err` (0x1C0), `pll_period` (0x1C4), `x_ref` (0x1C8), `y_ref` (0x1CC).
  - Ext Trig bit 3 (8, was "harmonic mod."): **ref. period**, a pulse when the phase of the local oscillator wraps
    (internal NCO or ADPLL).
- Removed registers (the addresses read 0, the other registers keep their addresses): `sg_amp1..3` (0x58–0x60),
  `lpf_F1..3` (0x68–0x70), `gen_mod_phase` (0x90), `gen_mod_hp` (0x94), `cos_1f/2f/3f` (0xC8–0xD0), `F1_28..F3_28`
  (0xF4–0xFC); with them the multipliers, filters and gains of F1..F3.
- Selectors: scope signals 14/15/16 = x_ref / y_ref / binary external reference (±8191), 19/20 = ADPLL phase error
  (/4: ±8192 = ±180°) / ADPLL locked (±8191), 21 = 0; out1/out2 5/6/7 = x_ref / y_ref / binary external reference;
  lock-in input 5 = x_ref; F1o..F3o inputs of error / PID / lock trigger = 0.
- `red_pitaya_vivado_Z10.tcl`: the `.dat` files are optional.

### Changed (C, web, tools)
- `resources/config_tool.py`: new table (holes for the removed registers: `f.skip()`, the hand-written blocks of
  `lock.c` are part of the table now, `PARAMS_NUM` + 4); regenerated `lock.v` docks, `fpga_lock.h/.c`, `lock.c`,
  `main.c/.h`, `c/lock.c`, `c/lock.txt`, `py/hugo.py`.
- 32-bit `lia_ftw` / `pll_ftw` as two 16-bit parameters (`lock_lia_ftw_hi/lo`, `lock_pll_ftw_hi/lo`): a float
  parameter has 24 bits. The page converts frequency ↔ ftw.
- `src/main.h`: `SCOPE_GEN_PARAM` … `SIG_GEN_PARAM` relative to `PARAMS_NUM` (they were fixed numbers and would
  have pointed to lock parameters).
- `src/worker.c`: period of Ext Trig 8 = 2^32/ftw (internal or ADPLL) for the Auto timeout.
- `c/lock.c`: the register index is the one of the table entry (there are holes now); `PARAMS_NUM` 102.
- Page: panel *Lock-in reference* (frequency, reference source + ADPLL state, demodulation phase, hysteresis,
  ADPLL settings, Reset ADPLL), X & Y filter/gain without the F1..F3 tabs, lock-in display with the reference state
  instead of F1..F3, Reset zoom with Ext Trig "ref. period" = one period of the reference.
- `control_finn.py`: `set_freq()` (ftw) / `set_freq_hz()`, `set_phase()` (lia_phase), `set_reference()`, `get_pll()`,
  LPF/gain only for X & Y; labels.

### Tests
- New `test/lia_ref_sim.sh` (xsim, `lock.v` + `lia_ref_tb.sv`): registers and holes, internal reference
  (period 2^32/ftw, amplitude 4095, X = 4095²/2, Y ≈ 0, `lia_phase` 90°), IN1 100 kHz → locked, ftw exact,
  X phase −0.01°, DIO0_P 20 kHz → locked, Ext Trig ref. period. PASS.
- Updated: `reset_zoom_sim.js` (31/31), `osc_presets_sim.js`, `minor_ui_sim.js`, `trig_input_units_sim.js`,
  stubs of `lock_ctrl_ui_sim.js` / `lock_capture_ui_sim.js`; `auto_set_c_sim` 64/64.
- Obsolete (they need `gen_mod_h.v` / an old `lock.v`): `ramp_mod_period_sim.sh` (modulation part), `lock_latency_sim.sh`.

---

# lock_in+pid_harmonic (base App, history)


# Devbuild  changes


v0.3.1
- FIXED bug on PID derivative constant label

v0.3.2
- ADDED long time-range signal storing (by local script)

v0.3.3
- ADDED digital pin for ramp_scan externa synchronization

v0.3.4
- ADDED Sawtooth waveform for Ramp intrument
- ADDED larger decimation for Scope instrument: up to 64 seconds time range

v0.3.8
- Better remote control
- ADDED server restart function
- ADDED some HTML interface features

v0.3.9
- ADDED support for ecosystem 2.0 of RedPitaya

v0.3.10
- FIXED "Error while sending data (E3)" on ecosystem 2.0: only changed parameters are sent,
  in sequential POSTs of at most 600 B, with retries; only finite numeric values are sent
- FIXED nginx worker segfault on ecosystem 2.0: the loaded App is probed with an empty POST
  before polling /data
- ADDED detection of another client (e.g. main menu) taking control of the board, with
  Restart and restore of the user state
- FIXED robust App start on ecosystem 2.0 (stop previous App, wait, start, verify, retry)
- FIXED "Don't turn on PIDs and Ramp" now also disables Scan enable and lock triggers
- FIXED Config load / Load file failing with missing read-only keys (lock_X, lock_Y, ...)
- FIXED saved configs stored under an App-specific localStorage key
- FIXED reload_fpga does not touch the FPGA on ecosystem 2.0 (returns 501)
- FIXED index.html served with Cache-Control: no-cache
- FIXED month value in pretty_now() and GUI xmin/xmax read by index in main.c
- FIXED Makefile packaging of fpga.sh / fpga.bit.bin and fpga.sh executable mode

v0.3.11
- Web interface fixes ported from rp_lock-in_pid_h_hf v0.3.8
  - FIXED second of two quick consecutive changes being lost while a POST was in flight
    (unsent changes are kept when a POST/GET answer is loaded; Config load during a POST is sent too)
  - FIXED indicators (R, X, Y, phase, scope) frozen after editing a field (edit timer / edit mode);
    Escape cancels the edit; leaving a select or checkbox ends the edit mode
  - FIXED Enter with an out-of-range value sending two POSTs (Enter is prevented, forms use novalidate)
  - FIXED mouse wheel: no longer sends single_btn (scope stopped), and SHIFT + wheel uses the right sign
  - FIXED duplicated POST when using the mouse wheel on a focused field
- Ported from rp_lock-in_pid_h2 v0.4.1 (via rp_lock-in_pid_h_hf v0.3.8)
  - Restart after "took control" restores the saved values when the intruder is the same App
  - ADDED cautious mode: if /get_client_id is slow or fails, /data is not requested until the board answers fast again
- FIXED cautious mode entered without reason during active use: a single slow/failed /get_client_id is retried at once
  (cautious only if the retry is slow/fails too), a slow answer overlapping our own POST /data is not measured, and the
  checks to leave it are 1 s apart (was 3 s)
- FIXED endless POST loop (~15 POST/s, it crashed the nginx worker) after Config -> load of a config without some
  keys (e.g. of another App): missing keys keep their current value, a select without selection never gives NaN,
  NaN is never a pending change, and sendParams() has an anti-loop guard (no POST without changes < 200 ms after the
  previous one, at most 10 POST/s)
  (v0.3.11 is the base of v2.3.11, see below; tag `v0.3.11` on `master`)

---

# devel2.0 branch (Ecosystem 2.0, FPGA built with Vivado 2020.1)

Versions 2.3.x are the same App as the 0.3.x series, rebuilt for the Red Pitaya Ecosystem 2.0 with the FPGA
design ported to Vivado 2020.1 (RedPitaya-FPGA project structure, v0.94, model Z10 / STEMlab 125-14).
Every version below was tested on a board (RP OS 2.04-35) with the LOCK MODE procedure, locking to a peak
simulated by `dummy_simulator` on a second board. Lock metrics were identical in all of them: lock in
< 50 ms, IN1 at 1.01-1.03 x the peak, error std ~7-8 mV.

## v2.3.30 - 2026-10-24 - AUTO trigger level at the middle of the signal with a calibration offset or a full scale other than 1 V; Raw Mode half counts (C controller; page: version and comments only; no FPGA change)

Issues of the AUTO found in the review of v2.3.29 (the half count was seen on RP2 by testAgent, 2026-10-24 21:44; the
other two do not show on RP1 / RP2).

- FIXED (C controller): **AUTO in volts with a calibration offset** (`fe_chX_dc_offs` of the input, from the EEPROM;
  RP2's are 0): the AUTO measures the signal with samples corrected by the offset, but the threshold registers compare
  raw samples. The threshold of its period search added the offset a second time (one offset **above** the middle),
  and the level it left had no offset at all (threshold and page line one offset **below** the middle of the trace).
  Now both are the middle of the signal in raw counts, and the level is the normalized voltage that the acquisition
  path turns into that threshold (`osc_fpga_cnv_cnt_to_trig_v()` with the calibration and user offsets): the *Level*
  shown by the page is the middle of the trace. Its period search compares raw samples with raw limits (a signal
  smaller than the offset gave no period) and its Y range no longer mixes raw and corrected counts.
- FIXED (C controller): **AUTO in volts with a normalized full scale other than 1 V** (`fe_ch1_fs_g_hi` of the EEPROM;
  RP1 / RP2 have exactly 1 V, a typical factory calibration ~1.07 V): the level and the Y range were stored as
  counts / 8192, but a normalized value is counts × full scale / 8192 (the acquisition converts the level with that
  full scale, the page multiplies by chX full scale / that full scale): both were scaled by 1 / full scale (~7 %).
- With offsets 0 and a full scale of 1 V (RP1 / RP2) the volts AUTO gives the same result as before.
- FIXED (C controller): **Raw Mode, half counts**: the AUTO left a level of half a count (e.g. −2.5) that the page
  showed as −2 (`Math.round`) while the controller wrote −3 (`roundf`). Now the AUTO gives a whole count rounded as the
  page, and `osc_fpga_cnv_cnt_to_trig_v()` rounds a level with a fraction (e.g. from a remote client) the same way
  (`floor(x + 0.5)`): the Level field and the threshold register always agree.
- Tests: `test/auto_set_c_sim` section 11, new checks 11.10-11.16 (calibration offset 585 and normalized full scale
  0.6543 V of the harness: volts AUTO threshold of the search and of the acquisitions that follow at the middle, level
  shown by the page = middle of the trace, Y range in V, Raw AUTO with a middle of −2.5 → −2 in level and register,
  half counts from a remote client; with the sources of v2.3.29, 6 fail: 11.13 already passed);
  `test/trig_level_test.c`: levels with a fraction (±0.25, ±0.5, ±0.75) give the count the page shows (with the
  `src/fpga.c` of v2.3.29, 64004 fail); `test/raw_trigger_sim.js`: section 9 (page and controller round half counts
  the same way) and code checks 8.4, 8.6-8.9 (53 checks; with the sources of v2.3.29, 5 fail).

## v2.3.29 - 2026-10-24 - Raw Mode: scope trigger level in ADC counts (C controller + web page, no FPGA change)

Bug found in `rp_dummy2` (which inherited this code; fixed there in its 1.0.1), present in all earlier versions: with
**Raw Mode** on, the *Level* of the scope trigger did not work.

### Fixed (C controller)
- In Raw Mode the page sends the level in ADC counts, but the controller passed it to `osc_fpga_update_params()`,
  which converts **volts** to counts: 100 counts were taken as 100 V and the threshold saturated (8191 minus the
  calibration offset; −3000 even wrapped to a positive threshold), so Normal / Single never triggered for a level other
  than 0 (Auto was only forced after its time limit). Now `rp_osc_trig_level_v()` (`src/worker.c`) turns the counts
  into the voltage that `osc_fpga_cnv_v_to_cnt()` maps back to exactly those counts (`osc_fpga_cnv_cnt_to_trig_v()`,
  `src/fpga.c`, its inverse, with the calibration offset of the input selected by OscA / OscB and the user offset):
  the threshold register gets the counts as they are. A level beyond 8191 − calibration offset saturates there, as in
  volts mode.
- AUTO in Raw Mode: the level used in its search left the calibration offset out, its result (in counts) was then
  applied as volts by the acquisition (saturated), and its Y range (in counts) was scaled and clipped to ±1000 by the
  limits of `min_y` / `max_y` (`_norm`). Now the same conversion in both modes, the Y range is not scaled in Raw Mode
  and those limits are ±20000.
- Volts mode unchanged.

### Fixed (web page)
- *Level* field, slider (and its drag) and trigger line: in counts in Raw Mode (whole counts, −8192 … 8191), in V
  otherwise (± full scale, as before); the volts scale was applied and the level limited to ±1 also in Raw Mode.
  Out-of-range values are limited before sending (the controller corrected them and logged "Incorrect parameters
  value"). The unit next to the field says `counts` / `V`.
- The **Raw Mode** button converts the level (counts = V × 8192 / full scale at gain 1), so the scope triggers at
  about the same point (the Y axis already went to the Reset zoom range of the new units since v2.3.21).
- *Config → load* of a config with the other Raw Mode: Y to the Reset zoom range of its mode (±1 V / ±8192), once;
  its level is already in its units and is not converted. The page opened in Raw Mode starts with Y ±8192 (it was ±1
  count).

### Tests
- `test/raw_trigger_sim.js` (new, 45 checks; with the page of v2.3.28, 31 fail): units of the level, the real Level
  field, Raw Mode button and `config_load_storage()`, code checks of the page and of the controller.
- `test/trig_level_test.c` (new): the real `src/fpga.c`, 393216 levels × full scales × calibration / user offsets give
  the same counts in the threshold register.
- `test/auto_set_c_sim` section 11 (10 checks): thresholds written by the real controller in Raw Mode (in1 / in2 with
  calibration, internal signal without), volts unchanged, AUTO in Raw Mode; with the sources of v2.3.28, 6 fail.
- `lock_capture_ui_sim.js`, `lock_ctrl_ui_sim.js`, `osc_presets_sim.js` load the new `[RAW TRIGGER]` block (used by
  `loadParams()`).


## v2.3.28 - 2026-10-20 - Quick trigger buttons time / level / time+level in Lock Control (web page only, no FPGA / C change)

Requested by the user (2026-10-20): one click on a button and one on the graph instead of Trigger type + Choose from
graph + click + Trigger Lock.

### Added (web page)
- **Lock Control**: three small buttons stacked between **Trigger Lock** and **Lock Now**: **time** (orange),
  **level** (blue), **time+level** (purple); dark border, light fill. A click on one of them sets the lock trigger
  type for Trigger Lock (Time trigger / Level Trigger / Level+time Trigger) and waits for a click on the graph, as
  *Choose from graph* (the *config* section is not opened). The button stays filled with its color while it waits,
  the cursor over the scope is a crosshair, and a short message below the buttons says what the click will set (with
  the red warning of *Choose from graph* when t = 0 of the plot is not the scan floor). The message is drawn over the
  rows below (state label, checkboxes) with a border of the button color: the panel does not grow nor move while it
  waits (testAgent 2026-10-20: the 2-line text pushed the checkboxes down), and clicks go through it.
- Layout (user review of 2.3.27-68): *Trigger Lock*, the column of the three small buttons and *Lock Now* are one flex
  row; the column is as tall as the big buttons and spreads the three in it, so the block is centered in height with
  them. The small buttons are a bit smaller (16 px, 18 before) and *Trigger Lock* / *Lock Now* a bit larger (16 px
  font, 60 px high instead of 48 px). In a narrow left column (container query, row narrower than 235 px, e.g. a
  1366 px wide window) all of them are a bit smaller so that they stay in one row; in a very narrow one (below ~190 px)
  *Lock Now* goes to a second line.
- The click on the graph sets the trigger type and the time (from the scan floor) and / or the level, and fires
  **Trigger Lock** at once, always (as *Fire on click*, whatever its checkbox says), with **Capture Lock** if it is
  checked: one lock request (2 POSTs, as Fire on click).
- While waiting nothing is sent: an ARMED / LOCKED lock stays as it is until the click; then it is released and armed
  again with the new values (as Fire on click). A 2nd click on the same button, Esc or *Choose from graph* cancel;
  another of the three buttons changes the type. On a frozen capture locked by level (lock time unknown) *time* keeps
  waiting (warning) and *time+level* sets only the level, as *Choose from graph*.

### Fixed (web page)
- A click with *Choose from graph* + *Fire on click* while another POST was in flight (busy server, a change made just
  before) lost the new time / level: `loadParams()` (`trigger_just_set`) wrote them into the server values, so they
  looked sent and never were, and Trigger Lock fired with the old ones. Now only values already sent are protected;
  pending ones are kept by `unsentChanges()` and sent after that POST (also the trigger type of the quick buttons).
- With the lock **LOCKED** and a POST in flight at the click on the graph (quick buttons, or *Choose from graph* +
  *Fire on click*), the new time reached the register but neither the release (`lock_ctrl_aux_launch_lock_trig` = 0)
  nor the new request (1) was sent: the lock stayed at the old point, the counter did not change and "LOCKED but not
  captured" appeared (testAgent on RP2, POST delayed 1.7 s). The send queued during a POST runs 100 ms after its
  answer; in that gap `lockWhenIdle()` saw nothing busy, wrote the request 1 (the value the server already had) and
  sent it, so the key was not in the POST and the 0 was never sent. Now that delayed send is kept in
  `send_que_timer` and `lockWhenIdle()` waits for it: the release goes first, then the request.

### Tests
- New `test/lock_quick_trig_sim.js` (harness of `lock_capture_ui_sim.js`, handlers of the page): layout and
  colors, each button sets its type and waits without POST, one click on the graph → values + one lock request,
  LOCKED and captured (with Fire on click unchecked and trigger type OFF before), cancel (Esc / same button /
  Choose from graph), another button, pressed while ARMED / LOCKED, Capture Lock off, frozen capture by level, POST in
  flight (also *Choose from graph*), LOCKED + POST in flight of 150 ms / 1.7 s and at 60 moments around its answer
  (buttons and Fire on click, with and without Capture Lock), the message does not move the layout, the row of the buttons (flex, centered). 57 checks;
  with the v2.3.27 page: 51 fail. The other simulations pass.

## v2.3.27 - "Load last config on init", Load last config / Reset to defaults; Lock Control below Outputs (web page only, no FPGA / C change)

Requested by the user (2026-10-20): the App opened with the parameters of a previous session; the user wants to choose.

### Changed (web page)
- **Lock Control** panel moved right below **Outputs** in the left column (Oscilloscope, Outputs, Lock Control,
  Lock-in modules, Ramp Controller, PIDs modules, Streaming). Only the position of its HTML changes.
- The state that the page saves automatically (`saveState()`: the Config parameters, time window, exact streaming IP
  and Capture Lock / Fire on click preferences, every ~2 s and after each POST) is now also kept in **localStorage**
  (`lockin_last_state_<app_id>`, shared by the tabs, survives closing the browser): the **last config**. The tab state
  (`sessionStorage`, used by *Restart*) is kept as before.
- Config dialog, new checkbox **Load last config on init** (`#load_last_on_init`), **checked by default**, saved in
  localStorage (`lockin_load_last_on_init_<app_id>`). When the page starts the App (opened from the main menu, a new
  tab, F5): checked, the last config is restored (up to 2.3.26 the state of the tab was restored, so a new tab always
  started with defaults); unchecked, only `def_params` are sent: the App runs with the defaults of `src/main.c`
  (`rp_main_params`) loaded by its start. The ramp / PIDs of a restored config follow *Don't turn on PIDs and Ramp on
  config loading* (unchecked by default); lock requests are never restored.
- Config dialog, new buttons **Load last config** and **Reset to defaults**: they close the dialog and restart the App
  (page reload; the App is stopped and started as when it is opened, the FPGA is reloaded) restoring the last config /
  with the defaults, whatever the checkbox says. *Reset to defaults* therefore gives exactly the parameters of a fresh
  App (no table of defaults in the page that could drift from `main.c`), with the lock open and no lock request.
- Opened with the defaults (unchecked, or *Reset to defaults*) the last config is **kept** (hold,
  `lockin_last_hold_<app_id>`) until the user changes a parameter (time window / Y axis alone do not count): *Load
  last config* then still brings it back.
- *Restart* (after "took control" and in the error dialogs) and the automatic restarts after the worker died still
  restore the **tab state**, with the checkbox checked or not. An App already running when the page opens (another
  tab, or a reload whose stop on unload was not sent) keeps its state as before; for *Load last config* / *Reset to
  defaults* it is stopped and started.

### Tests
- New `test/last_config_sim.js` (35 checks: HTML and panel order, checkbox default and persistence, restore on init
  checked / unchecked, hold, the two buttons, Restart and recoveries). It fails with the page of 2.3.26. The other node
  tests unchanged and passing.

## v2.3.26 - Auto waits for the trigger (forced only after a time limit); "Don't turn on PIDs and Ramp on config loading" unchecked by default (no FPGA change)

Requested by the user (2026-10-19): loading a config switched the scan off; it should start scanning if it was
scanning when the config was saved. This change is in the web page only.

### Changed (web page)
- The option **Don't turn on PIDs and Ramp on config loading** (Config dialog, `#load_config_block_start`) is kept
  but is now **unchecked by default** (it was checked). Unchecked, *Config → load* (and *Load file*, which goes through
  the same load) and the restore of the tab state after a start / *Restart* (`restoreState()`) set
  `lock_ctrl_aux_ramp_enable_ctrl`, `lock_ctrl_aux_pidA_enable_ctrl`, `lock_ctrl_aux_pidB_enable_ctrl` and
  `lock_ramp_enable` (*Scan enable*) as saved. Checked, they are set to 0 as before. The lock requests
  (`lock_ctrl_aux_lock_now`, `lock_ctrl_aux_launch_lock_trig`) and the other transient commands
  (`state_transient_zero`) are never loaded, with or without the option.
- The option is not saved (configs, tab state, localStorage): every page load starts unchecked. The checkbox has
  `autocomplete="off"` (a browser that restores form fields on reload, e.g. Firefox on F5, could otherwise show a
  state different from the variable)
  and the variable is synced from the checkbox when the handlers are set.

### Tests
- New `test/config_load_block_sim.js` (10 checks: default unchecked, Config load and Restart restore ramp / Scan enable
  / PIDs as saved, checked keeps them off, lock requests always 0). With the page of 2.3.25 6 of them fail.
  The other node tests unchanged (they set the option explicitly).

### Changed (controller, `src/worker.c`; web page): Auto waits for the trigger
Reported by testAgent (2026-10-19, lock_in+pid_square 2.0.3/2.0.4 on RP2; `reportes/lock-in_pid_sq.md`): with Ext Trig =
Scan floor the trace sometimes started at the ceiling of the scan. Cause: in **Auto** the scope triggered at once
(`osc_fpga_cnv_trig_source(trig_imm = 1)` = manual trigger source in `src/fpga.c`), so t = 0 fell on any phase of the
scan; the Ext Trig (and the level of a channel) only worked in Normal / Single. The config of the user had Auto.
- Auto now arms the real trigger source (as Normal) and the worker forces the acquisition (manual trigger source)
  only if no trigger came within a time limit counted from the moment the trigger is enabled
  (`rp_osc_auto_timeout_us()`): max(0.25 s, 1.1 x window + 50 ms, 1.1 x period of the Ext Trig + 50 ms), at most 80 s.
  The period is known for Scan floor / Scan ceil when the scan runs (Scan enable on, not in reset, effective ramp
  enable of `lock_ctrl.v` = `lock_status` bit 4; same formula as `rampPeriodCycles()` of the page) and for harmonic mod. (2520 x (hp+1) cycles).
  Choice of the values: 0.25 s keeps the free view (no trigger) at ~4 traces per second and is longer than the default
  64 ms scan; 1.1 x window lets a signal whose period fits in the window always trigger in time; 1.1 x period makes a
  slow scan behave as Normal (30 s scan, window 0..29.4 s: limit 33.05 s; the next floor comes ~0.6 s after the
  re-arm, so every scan is acquired from its floor); a stopped scan (or LOCKED with the ramp off) gives no period term,
  so Auto does not wait a whole period for a floor that will not come. 80 s > the longest window (68.7 s).
- Unchanged: Normal and Single (never forced), the Auto window (from the trigger, t = 0 .. xmax, no pre-trigger, as
  `src/main.c` sets it for Auto), the resume of an acquisition across POSTs that do not change it (the limit is
  recomputed and keeps counting from the same moment), the long acquisitions of 2.3.23 (forced or not, the reader
  starts at the trigger), Capture Lock (Single + Ext Trig 128) and AUTO (its own immediate acquisitions).
  `scope_acq_state` is 2 (armed) while Auto waits and 3 after the (real or forced) trigger.
- Page: the trigger *Level* field, its line and slider are enabled in Auto too (they were only for Normal); the
  "Choose from graph" warning no longer asks for Normal/Single (Auto + External + Scan floor gives t = 0 at the floor).

### Tests (Auto)
- `test/auto_set_c_sim/harness.c` section 10 (`SIM_AUTO=1 test/auto_set_c_sim/run.sh` runs only it): 10.1 Auto + Scan floor
  every 3 s, window 0..2.94 s: every trace from a floor, none forced; 10.2 scan stopped, window 0..0.1 s: forced every
  ~0.40 s (0.25 s + the acquisition); 10.3 3 s scan seen in 0..0.1 s: only floors (period term); 10.4 Normal without
  trigger: nothing. With the `src/` of 2.3.25: 10.1-10.3 fail (immediate triggers). 6.1 runs 9 s (Auto without trigger
  waits 2.25 s now) and section 8 waits 0.6 s for an Auto trace in ms.

## v2.3.25 - Single (select) completes a long acquisition; no "Square mod." in the Ext Trig menu (no FPGA change)

Reported by testAgent (2026-10-16, v2.3.24 on RP2): with a 30 s scan in Normal, choosing *Mode = Single* in the
select in the middle of the scan left the trace cut (at 27.42 s) and it never grew.

### Fixed (controller, `src/worker.c`)
- Choosing *Single* in the Mode select sends only `trig_mode` 2: `rp_set_params()` puts the worker in idle, and the
  worker abandoned the long acquisition in progress (`trig_mode` is an acquisition key and the change also asked for
  an FPGA update / scope reset), so no more data were published and the page kept the last partial trace. Now, when
  the worker goes to idle with a long acquisition already triggered and the parameters differ only in `trig_mode`,
  that acquisition is finished (the reads go on, the FPGA update is deferred to its end) and published as the
  Single trace. The *Single* button, another mode or any other change abandons it as before. `scope_acq_state` is
  set to 0 when an acquisition is abandoned (it stayed at 3, "acquiring").

### Changed (web page, `resources/config_tool.py`, `control_finn.py`)
- The "Square mod." Ext Trig (16) is no longer in the trigger menu: it is not implemented in this App (always 0 in
  the FPGA). Also removed from `resources/config_tool.py`; labelled "0 (Square mod.)" in
  `resources/remote_control/http_version/control_finn.py` (as in lock_in+pid_harmonic_hf / _harmonic2).
- The `<title>` and page title of the source `index.html` said v2.3.22 (the Makefile writes the version in the
  target); now v2.3.25.

### Tests
- `test/auto_set_c_sim/harness.c`: scenario `SIM_SINGLE=1 test/auto_set_c_sim/run.sh` (window 0..2.94 s, scan floor
  every 3 s, Mode select -> Single at x = 2 s): checks S.1 trace completed up to xmax, S.2 `scope_acq_state` not left
  at 3, S.3 Single button afterwards (2.3.24: S.1 and S.2 fail, trace frozen at 2.0 s).
- `test/osc_presets_sim.js`: 4.7, the Ext Trig menu has no "Square mod.".

## v2.3.24 - Scope presets (OscA|OscB) and Ext Trig sets the Trigger panel (web page only, no FPGA / C change)

### Added (web page)
- **Presets of the scope signals**: six small buttons in the *Oscilloscope* panel, below *Ext Trig* (row
  *Presets*, two rows of three; 42x20 px, label in one line, 10 px bold). Blue: `in1|in2` (OscA = in1, OscB = in2), `in1|ctrl` (in1, ctrl_A), `X|Y` (Xo, Yo);
  green: `in1|err` (in1, error), `ctrl|err` (ctrl_A, error) and `usr`. A click sets OscA/OscB (mux values 1, 2, 3, 4,
  17, 18 of the selects) through the same path as the two selects: one POST with only `lock_oscA_sw` /
  `lock_oscB_sw` (and the usual `single_btn`/`xmin`/`xmax` with their current values); the zoom (time window and
  Y axes), the trigger (Mode, Source, Edge, Level, Ext Trig) and a Capture Lock are not touched. The title of each
  button shows its two signals.
- **`usr` preset**: a pair chosen by the user. Double click (or a click while it is not configured, dashed border)
  opens a dialog with two selects (the options of OscA/OscB; the first time, with no pair saved, it offers
  OscA = pidA_out (*PID A out*, 10) and OscB = error (3); afterwards the saved pair); *Accept* saves the pair in the browser
  (`localStorage`, key `oscUsrPreset_lock_in+pid_harmonic`) and shows it; the title of the button gives its two
  signals. The pair is part of the page only (the controller has no such parameter): it is saved in the configs
  (*Config* save and download json, in `ui.ui_osc_usr_a` / `ui.ui_osc_usr_b`, never sent to the server) and a
  *Config load* of a config that has it takes it (and stores it); configs without it keep the current one. The
  first click of a double click applies the pair already saved (at most one POST); the dialog opens once.

### Changed (web page)
- **Ext Trig sets the Trigger panel**: when the user picks in *Ext Trig* a value different from the current one
  and not *None*, the *Trigger* panel goes at once to *Source* = External and *Mode* = Normal, in the same POST as
  the Ext Trig (from *Single* the page polls again, as with a change of Mode). *None* changes nothing else. Only the
  user change of the select does it: *Config load*, the restore at the end of a Capture Lock, *Reset zoom* and
  *AUTO* set their own values (they do not go through the handler of the select). Changing Ext Trig during a Capture
  Lock ends it (as before) and then applies the rule; the restore and the new values go in one POST (before, a GET
  started by the restore could send them in two).

### Tests
- New `test/osc_presets_sim.js` (37 checks; the page of 2.3.23 fails 32). `test/config_load_window_sim.js`: stub of
  `oscUsrConfigLoad()` (the function is mocked there).

## v2.3.23 - Slow scans: scope trace, Capture Lock, Reset zoom and time trigger after a stopped ramp

Reported by the LOCK MODE test with a 30 s ramp (2026-10-15, v2.3.22 on RP2): the lock worked (19/19), but the scope
trace mixed old data, Capture Lock caught 2 of 7 locks and warned "LOCKED but not captured" while still acquiring.

### Fixed (controller, `src/worker.c`, `src/main.c`, `src/lock.c`)
- **Trace mixed with an older lap of the scope memory** (windows >= 1.5 s, read while the FPGA writes them). The reader
  inherited from the RP 0.9x scope (`rp_osc_decimate_partial()`) followed the buffer with its own index: when it
  wrapped (16383 -> 0) before the write pointer, or when the window started after the trigger (xmin > 0), it read
  samples written 68.7 s before (one lap at Dec 524288) as new ones, and returned `OK` with them. New reader: every
  point is a sample counted from the trigger; it is read only if it was written in this acquisition (count of the
  samples written since the trigger, from the write pointer), not overwritten yet, and not older than the history of
  the acquisition (pre-trigger samples: FPGA counter `adc_we_cnt`, register 0x2C, or the time the trigger was kept
  disabled). Other points are never shown (the trace starts / ends at the valid ones; partial traces no longer
  show the previous trace to the right). `OK` only when the acquisition is complete. The trigger is detected with
  the trigger status bit (a reset also changed the trigger pointer).
- **Capture Lock lost with slow scans**: the POST "Single + lock request" waited at most 1.5 s for the scope, but
  with a long window the scope needs |xmin| (7-9 s) of history before its trigger is enabled: the lock came first
  and its pulse "Lock control trig" was missed; the POST took ~2 s, the page sent it again and the scope was armed
  again (another |xmin| of wait). Now the POST answers at once and the request bits are held out of `lock_control`
  until the worker has enabled the trigger of that acquisition (deadline: history + 3 s). A release, or a value
  written from outside, drops the held request.
- The pre-trigger wait of the worker is no longer blind: a new POST is looked at during it, and new parameters that
  do not change the acquisition (e.g. the same Single POST sent again) resume it instead of arming again. Single
  with `single_btn` goes straight to the Single state (no idle in between).
- **One scan of every two with Reset zoom on a slow scan**: the acquisition ended after the next scan floor (the
  controller makes the window a bit longer: 1024 points, e.g. 0..30.06 s). Long acquisitions now end at the end of
  the window of the user (points after it are not waited for) and the last points are read as soon as they are
  written, so the scope is armed again in time.
- A change of the time units (e.g. Reset zoom from ms to s) replaces the trace in the old units at once (it was
  drawn ~10 s on the new axis).

### Added (controller)
- Read-only parameters `scope_gen` (generation of the scope parameters), `scope_acq_state` (0 none, 1 loading the
  history, 2 waiting for the trigger, 3 triggered / being read, 4 complete), `scope_acq_gen` and `sig_gen`
  (generation of the trace served). `PARAMS_NUM` 208 -> 212 (appended after the lock parameters).

### Fixed / changed (web page)
- Capture Lock: a trace is the capture only if it comes from the capture acquisition (`sig_gen`); its partial traces
  are drawn while the window after the lock is acquired. "LOCKED but not captured" only when the scope of the
  capture still waits for its trigger 2 s after LOCKED (it appeared after 2 s of LOCKED while a 30 s capture was
  being acquired). New banners: "loading the scope history before the lock (x s)", "lock captured, acquiring the
  trace...".
- Reset zoom on Scan floor / Scan ceil / harmonic mod. with a period >= 1.5 s: window 0 .. 0.98 x period (at least
  50 ms before the next trigger) so that every scan is acquired. Shorter periods: one whole period, as before.
- Reset zoom clears the plotted trace and ignores the data of GET /data started before its POST is answered.

### Fixed after the retest of build 51 on RP2 (2026-10-15 19:17)
- **Time trigger in the middle of a scan, far from the peak (FPGA, `lock_ctrl.v`).** The counter of the time
  trigger was reset only at a scan floor, kept counting while the ramp was stopped (LOCKED with "set ramp" off, the
  ramp disabled or in reset) and wrapped every 2^32 x 8 ns = 34.4 s. After a release the ramp goes on from where it
  stopped while the counter still counted from the old floor, so a time trigger armed then fired before any floor
  (RP2: 4.4 s after the request, ramp at -0.28 V). Now the counter is valid (`cnt_ok`) only from a floor of a ramp
  that has been running since then: it is cleared while the effective ramp enable of the lock control (lock_status
  bit 4) or the ramp generator (`ramp_enable` and not `ramp_reset`, new input `ramp_run`) is off, and set at the
  next floor. The time trigger and the level-after-time trigger need it, and the counter saturates instead of
  wrapping. A request armed after a stop (from the page, Python or `py/lock_from_registers.py`) waits for the next
  floor and fires at floor + time; with the ramp running nothing changes (same clock cycle as before).
- **Capture Lock request applied only at its deadline** (RP2: 10.9 s, "scope not armed in time") when it came while
  the capture of the same window was still waiting: the worker resumed that acquisition without saying it was
  armed. It does now, and the POST also checks the arm the worker already published (the worker may resume before
  the request is held). An acquisition already triggered is not resumed by a new Single any more (a new capture
  request would have taken the trace of an older event).
- (A software workaround of build 55, a ramp monitor in the controller that held time requests until a floor, was
  replaced by the FPGA fix: it did not cover requests written directly to the FPGA nor ramps longer than 34.4 s.)

### Notes
- Lock Now with Capture Lock on a slow window locks after the history before it is loaded (30 % of the window,
  e.g. 9 s for 30 s), on purpose: the capture shows that history.
- Windows < 1.5 s at Dec 65536 (e.g. a 1 s scan) are not read while written: the scope ends each acquisition after
  a whole memory (8.6 s), as before.
- `example_usage.py`: `time=16.58e-3` / `timeout=10` are for the 64 ms scan of the lock tests (see the note there).

### Tests
- `test/auto_set_c_sim` (real C, native): model of the circular buffer of the scope FPGA (write pointer that wraps,
  trigger pointer, `adc_we_cnt`, post-trigger delay, conf bits; every sample holds its number) and of the lock pulse:
  long windows in Auto with xmin > 0, Normal + Scan floor every 3 s with a 0.98 T window (every scan), a read that
  catches the write pointer at the end of the buffer, Capture Lock with 1.8 s of history (Lock Now, Trigger Lock,
  POST sent again, release, kp while held), the 64 ms case, change of units. With the C of 2.3.22 9 fail (all but
  the 64 ms case, which works in both). Section 9, model of the ramp and of `lock_ctrl.v`: 9.0 the model of the
  old FPGA reproduces RP2 (Trigger Lock, time 1 s, right after releasing a lock closed 0.3 s after a floor: lock at
  phase 0.70 s without a floor); 9.1 from the page and 9.3 written directly to `lock_control` with the new FPGA:
  floor + 1.000 s after a real floor; 9.2 a new capture request while the capture of the same window waits (4 times):
  applied in <= 2 ms (build 51: 4.8 s, at its deadline). 44/44; with the C of build 51 only 9.2 fails (9.1 and 9.3
  are done by the FPGA now).
- `test/lock_ctrl_tb.v` (xsim): the test ramp stops with the effective enable / `ramp_run`, as `gen_ramp`; cases
  16-19: normal case unchanged (floor + 300 of the same scan), release mid-scan + time trigger (next floor + 300),
  ramp generator stopped (no lock until it runs and passes a floor), counter saturation. 45/45; the old
  `lock_ctrl.v` fails 7.
- `test/lock_capture_ui_sim.js`: section 8, 30 s scan (Time, Level, Lock Now, arming POST answered after 2.5 s,
  missed lock warning, model of the C of 2.3.22): 79/79; with the page of 2.3.22, 8 fail.
- `test/reset_zoom_sim.js`: 0.98 T cases and trace clearing, 29/29.

## v2.3.22 - Mouse wheel on the scope: both axes, SHIFT = time only, ALT = Y only (no FPGA change)

### Added (web page)
- Mouse wheel over the oscilloscope plot, zoom centred on the mouse, 1.5x per step:
  - **no key**: both axes (time and the two Y axes), as before;
  - **SHIFT** held: the time axis only; while SHIFT is down with the mouse over the plot the cursor is a horizontal
    double arrow (`ew-resize`). SHIFT + wheel arrives as a horizontal scroll (`deltaX`) in Chrome and in some
    Firefox versions: both directions are handled;
  - **ALT** held: the Y axes only (both of them; counts in raw mode), cursor vertical double arrow (`ns-resize`).
    The ALT key alone over the plot is not passed to the browser (Firefox showed its menu bar on release; ALT + wheel
    was history back/forward there); ALT + another key (shortcuts) is not touched.
  - The cursor follows the keys without moving the mouse (keydown/keyup) and goes back to normal when the mouse
    leaves the plot, the key is released, the window loses the focus or the tab is hidden.

### Changed (web page)
- The wheel over the plot is no longer handled by `jquery.flot.navigate` (`zoom.interactive: false`), which zoomed
  both axes with any key and without limits, but by the page (`[PLOT WHEEL]` block of `index.html`).
- The time window still goes to the controller through the same debounced path (one POST 250 ms after the last
  step; the controller chooses the decimation and the page follows its time units), and now stays between 20 ns
  and 68.7 s (one memory at the largest decimation, the limits of the X-/X+ buttons). A Y-only zoom sends nothing.
  Y range limited to 1/2048 ... 1000 x full scale (2 V, or 16384 counts in raw mode).
- During a lock capture (Capture Lock, waiting or captured) the wheel zoom is only in the page: before, its time
  window was sent to the controller and could change the decimation and units of the frozen capture. Ending the
  capture (AUTO, Reset zoom, ...) restores the window saved before it, as before.
- The wheel over the number fields (SHIFT x10, CTRL x100) does not change.

### Fixed (web page)
- A zoom (wheel, pan, touch or mouse selection) sent the time window rounded to 2 decimals of the current time
  units (`toFixed(2)`): a window under 0.01 units, e.g. a quick zoom-in from s to -0.50 .. 0.98 ms, was sent as
  xmin = xmax = 0 and the controller answered 0 .. 1 us. Now it is sent with 12 significant digits, and never with
  xmax <= xmin. (The X-/X+ and offset buttons already sent it unrounded.)

### Added
- `test/plot_wheel_sim.js`: the `[PLOT WHEEL]` block and the `plotzoom` debounce of `index.html` with a mocked
  plot / jQuery / `jquery.mousewheel` (wheel with and without SHIFT/ALT, deltaX/deltaY, cursor on keydown/keyup,
  mouseenter/leave, blur and hidden tab, limits in the three time units and in raw mode, debounce, Capture Lock,
  window sent without rounding), 59 checks. With the page of v2.3.21 (the `navigate` handler) 31 of them fail; the
  no-key zoom passes with both.

### Note
- Some window managers on Linux take ALT + wheel (or ALT + drag) for themselves; then the browser never gets the
  wheel event with ALT and the Y-only zoom can not work there.

## v2.3.21 - "Reset zoom" fits the scope to the period of the trigger source (no FPGA change)

"Reset zoom" used to set the time window to 0..130 us (Dec 1, the server "reset zoom" request) whatever the trigger,
and Y to +-gui_reset_y_range/2 also in raw mode (+-1 count there). Now it depends on the Oscilloscope *Ext Trig*:

### Changed (web page)
- Ext Trig = **Scan floor** or **Scan ceil**: X = one period of the Ramp Controller as `gen_ramp.v` generates it,
  sawtooth `(high-low+1)*(step+1)`, triangle `2*(high-low)*(step+1)` clock cycles of 8 ns (the same function as
  Choose from graph, `rampPeriodCycles()`; measured on the RTL by `test/ramp_mod_period_sim.sh`).
- Ext Trig = **harmonic mod.**: X = one period of the local oscillator of the lock-in, `2520*(hp+1)` cycles
  (`gen_mod_h.v`, f = 125 MHz / (2520 (hp+1))).
- Other Ext Trig (or a ramp with high <= low): X = one whole memory of the scope at the current Dec,
  16384 * 8 ns * Dec.
- The window starts at t = 0 (the trigger). It is applied as a zoom: the server picks the Dec from it (the smallest
  one whose memory covers the period, so a period longer than the memory takes a larger Dec and a shorter one a finer
  Dec) and the page follows the automatic time units (forceX). The window is kept 1 ppm under a whole memory, since
  the server keeps xmin/xmax in float and one memory exactly would round up to the next Dec (x8). Periods longer than
  the longest memory (68.72 s, Dec 524288) are clamped to it.
- Y: -1 V .. +1 V; in raw mode -8192 .. 8192.
- During a lock capture (Capture Lock), Reset zoom first ends it as AUTO does: the scope settings saved before the
  capture are restored (trigger mode, source and Ext Trig; console "Capture Lock: ended by Reset zoom") and the
  window follows the restored Ext Trig (e.g. Scan floor -> one ramp period).
- The Raw Mode button rescales Y as Reset zoom does (-8192 .. 8192 / -1 .. 1 V); X does not change.
- Tooltip of the button with this behaviour; `doc/Usage.md` updated. No change in C (version only), FPGA or registers.

### Added
- `test/reset_zoom_sim.js`: the real `resetZoom()` against a model of the time range code of `src/main.c` (float32
  xmin/xmax, Dec, units, forceX): the three cases, Dec limits, raw mode, Reset zoom during a capture and the Raw
  Mode button, 26 checks. With the page of v2.3.20 (`--old`) 25 of them fail.
- `test/ramp_mod_period_tb.v` / `test/ramp_mod_period_sim.sh` (Vivado 2020.1 xsim): periods of the ramp floor/ceil
  triggers (triangle, sawtooth up/down) and of `harmonic_trig` on the RTL, 10 checks.

### Note
- The period shown under *Ramp period* in the Ramp panel is `(high-low)*(step+1)*8 ns*(2-sawtooth)`: right for the
  triangle, but one step (`(step+1)*8 ns`) short for the sawtooth. Not changed (the conversion of that field is still
  to be reviewed).

## v2.3.20 - FPGA: lock-in references delayed 1 clock (phase of v2.3.18 through the DAC)

In v2.3.19 the outputs to the DACs got a register, so the modulation that goes out through `out1`/`out2` and comes
back to `in1` was 1 clock (8 ns) later with respect to the reference of the lock-in: the measured phase changed by
-360 deg * f * 8 ns (-0.143 deg at 49.6 kHz, measured -0.185 +- 0.045 deg on RP2). v2.3.20 delays the references
into the multipliers of the lock-in 1 more clock, as in `lock_in+pid` 2.2.8, `lock_in+pid_harmonic_hf` 2.3.13,
`lock_in+pid_harmonic2` 2.4.6 and `lock_in+pid_square` 2.0.1: in a loop through the DAC the lock-in sees the phase
of v2.3.18 again, at every frequency and harmonic.

### Changed (FPGA)
- `lock.v`: `sin_ref_d`, `cos_ref_d`, `cos_1f_d..cos_3f_d` (+1 clock) into the five multipliers of the lock-in.
  The references that go to the modulation, the scope and the slow DACs are not delayed. Latencies from `in1` do
  not change (`in1` -> `Xo` 3 clocks, LOCK MODE loop +32 ns as in v2.3.19).
- Timing (Vivado 2020.1): WNS -0.888 ns (v2.3.19: -1.099), TNS -217.4 ns (-207.5), 762 failing endpoints (774),
  adc_clk -> dac_clk_1x +0.680 ns. `red_pitaya.bit` / `fpga.bit.bin` rebuilt. No change in C, page (version only)
  or registers.

### Added
- `test/lock_latency_tb.sv`: the lock-in scenarios use `in1` delayed 2 clocks (the modulation leaves 2 clocks later)
  and a new scenario S7 closes the loop `out1` -> "system" (3 clocks, gain 3/4, offset) -> `in1` for each model:
  `Xo..F3o` = those of v2.3.18 delayed 4, bit exact (442 checks). With the `lock.v` of v2.3.19 it fails (S7: `Xo`,
  `Yo`, `X_28` differ), i.e. it checks the compensation. `doc/lock_latency.md` updated.

## v2.3.19 - FPGA timing: pipeline registers in the lock-in, PIDs, generator and outputs

The FPGA did not meet timing at 125 MHz (WNS -8.954 ns, TNS -9565 ns, 5101 failing endpoints): long
combinational chains of the loop (generator ROM -> product -> LPF / bypass -> gain -> saturation -> PID / scope /
lock control; PID sum -> ctrl -> out mux -> modulation -> DAC). With the approval of the user to add latency,
v2.3.19 registers those chains: **WNS -1.099 ns, TNS -207.5 ns, 774 endpoints** (adc_clk -> dac_clk_1x
-8.789 -> +1.123 ns; what is left: recursive loops of the LPF and the PID integrator, in1 -> PID input, and paths of
the oscilloscope outside the lock module). Same behaviour except for the latencies, checked bit by bit in simulation
against v2.3.18. Details, latency of each signal and timing per group: `lock_in+pid_harmonic/doc/lock_latency.md`.

### Changed (FPGA)
- Added latency (8 ns per clock): generator outputs (`sin_ref`, `cos_ref`, `cos_1f..3f`, `harmonic_trig`) +1;
  lock-in outputs `Xo`, `Yo`, `F1o..F3o` +2 (register at the output of the first LPF stage and after the gain /
  saturation); bus reads `X_28..F3_28` +1; PID outputs +1 (`lock_pid_block` output registered, enable delayed with
  it); `out1`/`out2` +1 for everything that goes to the DACs. LOCK MODE loop (in1 -> Y -> PID A -> out1): +32 ns.
  The modulation that goes out through `out1` is 1 clock later than the reference: in a loop through the DAC the
  phase of the lock-in changes by -0.143 deg at 49.6 kHz (one step of `gen_mod_phase` at hp 0), less at lower
  frequencies; not compensated.
- Same values with fewer logic levels: `lock/shift_sat14.v` (gain + the two saturations of `Xo..F3o` in one test),
  `sum_div` of the second LPF stage kept in a register (a change of `lpf_F*` reaches it 1 clock later), `sat14`
  without barrel shifter, integrator of the PID with the ISR shift in parallel with the saturation.
- `red_pitaya.bit` / `fpga.bit.bin` rebuilt (Vivado 2020.1). No change in C, page (version only) or registers.

### Changed
- `resources/remote_control/http_version/example_usage.py` (Lock cell, `lock_mode`) and the PID example of
  `doc/Remote.md`: PID A kp -250 (was -500), as the `*__lock_mode*.json` test configs since 2026-10-12 (approved by
  the user: with -500 the loop was at the edge of oscillating, ~4.7 kHz).

- Page title (`h2.page-title`) said v2.3.18; the build now writes the version of `info/info.json` in it and in
  `<title>` (Makefile, target/), so they cannot fall behind again.
- `c/streaming.c`: `perror("[+] Finishing streaming")` -> `fprintf(stderr, ...)` (with errno 0 the log said
  ": Success"), as in `lock_in+pid_harmonic_hf` 2.3.12 / h2 2.4.5.

### Added
- `test/lock_latency_sim.sh` + `test/lock_latency_tb.sv` (xsim): `lock.v` of the working tree side by side with the
  one of v2.3.18 (or another commit), 412 checks of the latency of each signal, bit exact (lock-in with the LPFs on,
  bypassed and with every gain, PIDs with every PSR/ISR/DSR/SAT, modulation, Level trigger, step responses).

## v2.3.18 - Minor fixes found in the tests (no FPGA change)

The FPGA image is the one of v2.3.17 (only comments of `lock.v` changed).

### Fixed
- **Lock trigger registers written from Python** (`py/lock_from_registers.py --time/--level/--sw`, `control_finn.py`):
  the page never showed them and the C controller wrote its own copy back at the next change of any lock parameter
  in the page (a lock armed from Python with `--time 100ms` then fired at the 18 ms of the page). `lock_trig_val`,
  `lock_trig_time` and `lock_trig_sw` now follow the rule of `lock_control` (v2.3.13): `lock_update()` writes each one
  only when its parameter changes, and `lock_update_status()` (every request) copies a value written from outside to
  the parameter, so the page shows it and keeps it. Above 2^24 ticks the parameter is the float32 rounding, the
  register keeps the exact value. `lock_init()` resets this memory (and the one of `lock_control`).
- Config -> load: the send of the whole config no longer includes read-only parameters of the server (`meas_*`,
  `lock_X/Y/F1..F3`, `lock_lock_status`, `lock_lock_control`, `trig_delay`, ...; `server_ro_keys`, the read-only
  list of `src/main.c`). The server ignored them; they only made the POSTs bigger (8 POSTs, 203-231 keys).
- **Single mode made no request at all** once its acquisition was shown (e.g. after Prepare Streaming, or with the
  scope stopped by `control_finn.py`): a `bazaar?stop` or another client was not noticed, and the lock state label
  was not refreshed (it showed LOCKED with the lock already off). In Single the page now polls every 1 s
  (`/get_client_id` check, then `GET /data`, which does not arm the scope). In Single an `AGAIN` answer starts the
  fast polling only while a Single click waits for its acquisition.
- Console message "Capture Lock: ended by , scope settings restored" (AUTO, unchecking Capture Lock): the reason is
  given.
- Mouse wheel on Ramp period / limits: the tau/f text below the field was not updated (only the `input` event did
  it); also for the PID, modulation and lock trigger fields.
- X+ of the plot range stopped at 10 s: it goes up to the longest window of the scope (68.72 s, decimation 524288).
- `py/lock_from_registers.py`: `--time 40s` gave `OverflowError` (5e9 ticks): the time is clamped to 0..2^32-1
  ticks (34.36 s) with a message, as in the page; `ns` and `µs` accepted. `--sw` limited to 0..15. Docstring: the
  `--sw` register is "Signal for trigger" of the page (`lock_lock_trig_sw`), not the scope Ext Trig (`lock_trig_sw`),
  options 6-8 are constant 0, and the note on the registers rewritten by the controller follows the fix above.
- `resources/remote_control/http_version/example_usage.py`: the Lock cell restores the lock-in and PID A of the
  `lock_mode` config (the Lock-in cell turned the modulation off and the PID cell left kp = ki = 0, so the level
  trigger never fired and the lock held nothing; `RESTORE_LOCK_MODE = False` prints a warning instead), and the cell
  "save data" ends with `rp.scope_auto()` (the script left the scope of the page in Single).
- `upload_app.sh`: the rw script of the OS as in the Makefile (`/opt/redpitaya/sbin/rw` in 2.0, `/boot/sbin/rw` in
  0.9x), `-w` removed `{index.html,js.css}` (now `js,css`), and `fpga.sh` gets the exec bit.

### Changed
- `c/streaming.c` closes the file descriptors inherited from the nginx worker (as `lock_in+pid_harmonic2` v2.4.3):
  `streaming` and `stream_tcp_osc_cmd` kept its sockets open while streaming. `c/stream_tcp_osc_cmd` runs with
  nice -10 and locked memory: at decimation 128 an ssh login or a loop forking on the board delayed it 11-16 ms
  (the scope buffer is 16.8 ms) and samples were lost. Not real time (at decimation 64 the loop never sleeps).
  `STREAM_NICE=<n>` in the environment changes the value (0: normal priority).
- AUTO: minimum window 1 us (was 100 ns). With only noise in the inputs (lock closed, ramp stopped) the "period" found
  in the noise gave 0...139 ns.
- Texts: labels of "Signal for trigger" 6-8 `0 (sqXo)`, `0 (sqYo)`, `0 (sqFo)` (showed code `/*sqXo */ 14'b0`);
  `ctrl_B` = "pidB_out + ramp_B" (said pidA_out) in `lock.v`, `fpga_lock.h`, `main.c`, `config_tool.py`; `src/fpga.h`
  `data_dec` 20 bits; `fpga/README.md` 20-bit decimation of the 2.0 scope; `resources/README.md`: a register is
  read with `name=` or `name`; `doc/lock_control.md`, `doc/Remote.md` (trigger registers written from outside).

### Added
- `test/minor_ui_sim.js` (wheel -> tau/f text, X+ up to 68.72 s, labels; 7 checks, the page of 2.3.17 fails 6).
- `test/lock_capture_ui_sim.js` part 7 (Single poll ~1 GET/s, fast only while a Single click waits, chain ended by
  Stop, console reason of the end of a capture; 6 checks); `test/config_load_window_sim.js` checks that no read-only
  parameter of `src/main.c` is sent; `test/auto_set_c_sim` parts 4 (trigger registers written from outside, 7 checks)
  and 5 (AUTO with noise, window >= 1 us).

## Documentation (after v2.3.17, not a new version)

### Changed
- `doc/` and README updated to v2.3.17: `Remote.md` (acquisitions through `/osc` with `TrgUnlock`, the scope
  of the C controller and `POST /data`, the CLOSE-WAIT issue of the Ecosystem, `control_finn.py` API and the
  `POST /data` made by each function), `FPGA.md` (ranges and widths of v2.3.15, 32-bit `lock_trig_time` and
  float32 rounding of the page, `TrgUnlock`, bus reads of v2.3.17), `Usage.md` (Time / Level trigger fields
  with units, empty fields, Config -> load time window, ki "65 us"), `App.md`, `Structure.md`, `Devel.md`
  (tests, upload targets, timing); references to lines of `lock.v` updated to v2.3.17.

## v2.3.17 - Bus reads of in1/oscA, Config load time window, host name resolved once

### Fixed
- **Corrupt bus reads of fast signals (FPGA, preexisting).** About 2-3 % of the reads of `in1`
  (0x406000D4) and of `oscA` showing `in1` (0xE4) returned 32 bits of garbage (e.g. `0x0118c9c1`) when `in1`
  changed sign between clocks (lock mode, ramp); found by testAgent, also with the FPGA of v2.3.14. Cause: the
  PS side of the bus (`sys_bus_cdc`, clock `fclk[0]`) takes `sys_rdata` some cycles after `sys_ack`,
  asynchronously to the ADC clock, and `lock.v` reloaded `sys_rdata` on every ADC clock with the live value,
  so the PS could take a mix of the bits of two values. Now `sys_rdata` only changes while a read is requested
  (`sys_ren`) and then holds its value (the same fix the scope got in v2.3.10). The read-only wires (`in1`,
  `in2`, `out1`, `out2`, `oscA`, `oscB`, `pidA_in/out`, `pidB_in/out`, `ramp_A/B`, `sin_ref`..`cos_3f`,
  `error_mean/std`, `lock_status`) are read from registered copies held during the read (the value read is
  the one of the clock before the request; one more clock of latency, bus reads only, the loop does not use
  them), the `read_ctrl[0]` copies are also held during the read, and a 2-cycle multicycle constraint covers
  the read multiplexer. Worst path to `sys_rdata`: -10.035 ns (34 logic levels from the PID) -> +1.892 ns;
  `in1` -> its copy +3.7 ns. Design WNS -10.035 -> -8.954 ns; TNS -8637 -> -9565 ns (new copies of
  `out1`/`out2`/`pidX_in`/`pidX_out`, which carry the long paths of the loop: -462 ns; the rest is place and
  route variation, mostly the reset net of the scope). New FPGA image.
- **Config -> load applied the time window in the units of the server** (since v2.3.12): `xmin`/`xmax` of a
  config are in the time units of the moment it was saved, but the server reads them in the units it uses
  now (`time_units` is read-only and follows the decimation), so the `lock_mode` config (ms) loaded with the
  scope in us gave -2...33 us; with a window not starting at 0 the config window was not applied at all
  (`loadParams()` keeps the plot window). The window is converted to seconds and applied in the current
  units after loading (as the restore after a restart does); the server answers with forceX if the units
  change. `time_units`, `time_range`, `gui_xmin`, `gui_xmax` of a config are no longer loaded.
  Build 35 (found on the board in build 34, about half of the loads): the config is sent in several POSTs, and a
  later one carried the stale `forcex_flag` 0 (and `time_units`, `time_range`, `gui_xmin/xmax`) of the page, which
  ended the forceX of the new window; as the page does not load the answers during a config load, it kept the
  window in the old units (`lock_mode` shown as -2069.69...33485.87 ms; also axes 0...0.131 for a config in us
  loaded with the page in ms). These five values are no longer sent by a Config -> load, and the window and
  units the server ends with (answer of the last POST) are applied to the page and the plot axes.
- `example_usage.py`: the Ramp cell (`step=100`, +-4000: 12.9 ms period) was faster than the 16.58 ms time
  trigger of the Lock cell, which never locked (ARMED, timeout). It now uses the ramp of the `lock_mode` config
  (`step=400`, +-5000, ~64 ms), with a note that a smaller `ramp_step` is a faster ramp.

### Changed
- `control_finn.py`: the host name of the URL (e.g. `rp-XXXXXX.local`) is resolved **once**, when
  `RedPitayaApp` (or a standalone `Lock` / `Osc`) is created, and every request (GET and the one-send POST
  /data) goes to that IP with the original name in the `Host:` header. On the PC a `getaddrinfo()` of the
  `.local` name took 3.5 s some times, and `requests` resolved it in every request. `rp.ip`, `rp.resolve()`
  (resolve again, e.g. after a DHCP change), `RedPitayaApp(url, resolve=False)` (old behaviour). IPv4 first;
  IPv6 only if not link-local; if the name does not resolve, a warning and the name is used as before.

### Added
- `test/lock_bus_read_sim.sh` + `test/lock_bus_read_tb.sv` (xsim): `lock.v` reads through `sys_bus_cdc`
  with asynchronous clocks; checks that `sys_rdata` is stable when the PS takes it (2000 reads of `in1` and of
  `oscA` changing sign every clock: v2.3.16 2000/2000 unstable, v2.3.17 0).
- `test/config_load_window_sim.js`: Config -> load of the time window (21 checks): conversion of the window, and
  the real chunked send of `index.html` against a model of `rp_set_params()` (forceX handshake) plus a GET poll;
  the pages of v2.3.16 and of build 34 fail it (`--old`).
- `resources/config_tool.py`: the generated read mux uses the `_rd` copies and loads `sys_rdata` only on reads.

## v2.3.16 - Remote scope without the C controller, Time/Level trigger fields with units

### Added
- `control_finn.py`: `rp.scope_stop()`, `rp.scope_auto()`, `rp.scope_mode()` (also in `rp.osc`): stop / restart
  the scope of the C controller (web page) with `POST /data` `trig_mode` (2 = Single: its worker goes idle and
  does not arm the scope; 0 = Auto, 1 = Normal). Only `POST /data` is used (`GET /data` with another 2.0 App
  loaded crashes the nginx worker) and only when `/data` answers with this App.
- `test/trig_input_units_sim.js`: simulation of the Time / Level trigger fields (38 checks; `--old` shows the
  behaviour of v2.3.15).

### Changed
- `osc.measure()` / `rp.acquire()` stop the scope of the C controller first (`stop_web_scope`, default
  `rp.osc.auto_stop_web_scope = True`): after `bazaar?start` it acquires in Auto even with no page open and
  re-armed the scope with the `Dec` / `TrgDelay` written by Python, mixing its acquisitions with the ones of
  `/osc`. When it was running, `scope_stop()` waits until the controller has reset the scope (conf bits 0, 2,
  4 = 0 and `CurWpt` still); otherwise it costs one `POST /data`. `measure(wait=True)` warns if the page
  restarted its scope during the acquisition. `example_usage.py`: `scope_mode()` / `scope_auto()` cells.

### Fixed
- **"Time trigger" and "Level trigger" fields with units** (the units did not work since the first version
  of the page): they were `<input type="number">`, so "20 s" could not be typed (it stayed 20 ticks) and a
  pasted "19 s" was read as "" and sent as 0 (time trigger OFF). They are text fields now: Time accepts
  ticks or `s`, `ms`, `us` (`µs`), `ns`, `ticks` (e.g. `16.58 ms` = 2072500, `20 s` = 2500000000; up to
  2^32 - 1 = 34.36 s, larger values are clamped, a nonzero time below one tick is 1 tick); Level accepts counts or `V`, `mV` (-8192..8191, clamped).
  Decimal point or comma, space optional. The value is converted before it is compared with the last one
  (`lock_ctrl_update()` returned before converting when the number matched `trig_time`), the field is
  rewritten in ticks / counts only when the edit ends (it was rewritten while typing, so "20 ms" became 20
  at the "m"), and an empty or invalid text shows a hint and restores the last value instead of sending 0.
- Number fields of the page: an emptied field (e.g. with Backspace) is no longer sent as 0
  (`parseLocalFloat("")` = 0); the last value is restored.
- `control_finn.py`: **`POST /data` without answer in ~30 % of the requests** (found testing on the board).
  The `/data` handler of the Ecosystem (nginx module) only reads the body that arrives with the headers;
  `requests` / `http.client` send headers and body in two `send()` calls, so when they went out in separate
  TCP packets there was no answer (3 s timeout, warning "could not stop the scope…", CLOSE-WAIT connections
  left in the board) and, if it happened in the first `scope_stop()`, the acquisition went on mixed with the
  ones of the controller. `POST /data` is now sent in one `send()` (own socket, `Connection: close`, socket
  always closed), with `DATA_TIMEOUT` = 0.8 s per attempt and `DATA_RETRIES` = 2 extra attempts.
  `/lock`, `/osc`, `/calib` are GET requests (no body) and are not affected.
  Known issue of the Ecosystem (not fixed): every `POST /data` (also from `curl` or the web page) leaves one
  connection in CLOSE-WAIT in the nginx worker of the board (it answers `Connection: close` but never closes
  it; `GET /data` does not leak). The worker has 1024 file descriptors: after ~1000 POST the web server of the
  board stops answering until nginx is restarted. So `control_finn.py` keeps `POST /data` to the minimum:
  `scope_stop()` confirms Single once and remembers it; the next `measure()` / `acquire()` check with `GET /osc`
  reads only (`conf`, `TrgSrc`, `Dec`, `TrgDelay`, `CurWpt`, `TrgWpt` still across 50 ms and unchanged since
  the end of the last own acquisition) that the controller did not take the scope back, and POST again only
  when they changed (`scope_stop(force=True)` always asks). The check after `measure(wait=True)` uses the same
  reads; the `POST /data` `trig_mode` check is optional (`check_web_mode=True`). POST per call: `scope_mode()`
  1, `scope_auto()` 1, `scope_stop()` 0 while the cached Single holds, otherwise 1 (already Single) or 2;
  `acquire()` as `scope_stop()` (+1 with `check_web_mode`); `rp.osc.post_count` counts them. `GET /data` is not
  used (it crashes the nginx worker with another 2.0 App loaded). On the board: 20 `acquire()` after the first
  one made 0 POST; the page back in Auto between acquisitions was detected (2 POST, data not mixed).
- `control_finn.py`: when `scope_stop()` can not confirm Single (no answer after the retries, another App
  loaded, `trig_mode` not accepted, scope still running) `osc.measure()` / `rp.acquire()` raise the new
  `WebScopeNotStopped` (a `RuntimeError`) with the reason, without touching the scope, instead of a warning
  followed by a possibly mixed acquisition. `stop_web_scope=False` acquires anyway. `scope_stop()` returns
  False with a warning (reason in `rp.osc.scope_stop_error`). The docstring of `check_not_overwritten()`
  states that it does not detect a worker re-arming with the same `Dec` / `TrgDelay`.
- Page: after "40 s" (4294967295) the Time trigger field showed 4294967296, out of its range: the parameter
  is a float32 in the C controller (`params[].value`) and 0xFFFFFFFF comes back as 2^32 (float32 has no
  integer between 4294967040 and 2^32; the register is 0xFFFFFFFF, `lock_float_to_u32()` saturates). It can
  not be bounded in the float on the server side, so `loadParams()` clamps the received value to 4294967295.
  `test/lock_ctrl_ui_sim.js`: cases 6.1-6.2 (28 checks).

## v2.3.15 - HTTP remote control for Ecosystem 2.0, 32-bit lock time trigger

### Added
- `c/osc` / `c/osc.txt`: register **`TrgUnlock`** (offset `0x94`, index 37, write only, reads 0). The 2.0
  scope locks its trigger after every trigger (`TrgSrc` bit 5) until 1 is written there; `c/osc` could not
  do it, so an acquisition armed through `/osc` never triggered again.
- `control_finn.py`: `rp.acquire()`, `osc.unlock_trigger()`, `osc.acq_done()`, `osc.wait()`; PID
  (`set_pid()`, `get_pid()`, `pid_reset()`), ramp (`set_ramp()`, `get_ramp()`, `set_manual()`), lock-in
  (`set_signal()`, `set_gain()`, `set_freq_hz()`) and lock control (`lock_config()`, `lock_launch()`,
  `lock_now()`, `lock_release()`, `lock_status()`, `wait_locked()`, `get_lock_control()`) helpers.
- `test/lock_ctrl_tb.v`: cases 14-15 (time trigger and level+time with a time >= 2^31).

### Changed
- **Lock time trigger: 32 bits end to end.** `lock_ctrl.v` counter and comparator are 32 bits (they were
  31: `lock_trig_time` >= 2^31 aliased to `value - 2^31`, the counter wrapped at 17.2 s); the C controller
  converts the parameter as unsigned (`(int)` saturated at 2^31 - 1); the time field with units accepts up
  to 2^32 - 1 ticks (34.4 s, it was clamped to 4 s). New FPGA image.
- `pidA_sw` / `pidB_sw`: 4-bit registers (0..15), the width of the selector (16..31 aliased to 0..15).
- Register ranges of `c/lock.txt` / `c/osc.txt` (generated by `resources/config_tool.py`): `osc_ctrl` 0..3,
  `pidA_sw` / `pidB_sw` 0..15, `rl_state` 0..0 (fixed to 0, Re-lock disabled in `lock.v`), `Dec` 0..1048575
  (20-bit register; the App uses up to 524288).
- `Makefile`: `upload_html` (and `upload`, `upload_bit`, `upload_py`) depend only on `target/` (they needed
  `target_dbg` / `target_rld`, no longer made), use the `rw` script of the OS (2.0 or 0.9x) and check `RPIP`.

### Fixed
- `control_finn.py` on Ecosystem 2.0: `measure(wait=True)` / `wait_osc_finish()` waited forever (the end
  of the acquisition is now detected as in the C controller: `conf` bit 4, or `TrgSrc` = 0 and `conf`
  bit 2 = 0 on 0.9x); the trigger is unlocked before setting the source. Also: `np.float` (NumPy >= 1.24),
  `grid(b=...)` (Matplotlib >= 3.7), `set_lpf('all')` did not set F3, `get_lpf()` decoded the time
  constant with `& 31` (it is `& 15`), integer trigger channels, float values silently ignored by the
  server, calibration names missing in `calib -rv`, HTTP timeouts. `example_usage.py`: missing `import os`.
- `c/osc`: the register address is the `index` of the table, not its position.
- Descriptions of `X_28` / `Y_28`: X comes from `cos_ref` (in phase) and Y from `sin_ref` (quadrature);
  they were swapped (`config_tool.py`, `fpga_lock.h`, `main.c`, `lock.v` comments; no logic change).
- PID integrator divider (ISR, PID A and B options) value 4: label "65 us" (8 ns · 2^13 = 65.5 µs), it said "6 us".

## Documentation (after v2.3.14, not a new version)

### Added
- `doc/`: `App.md` (instruments and technical data), `Usage.md` (web interface and procedures, with
  screenshots in `doc/.Usage/`), `Structure.md` (layers and FPGA block diagrams), `FPGA.md` (register map
  checked against the RTL), `Remote.md` (HTTP remote control), `Devel.md` (build and tests).
  `doc/README.md` is now the index of `doc/` (its register table moved to `FPGA.md`). README updated.

## v2.3.14 - Capture Lock and Fire on click

### Added
- **"Capture Lock"** checkbox (on by default). Every lock request from the page (Trigger Lock, Lock Now,
  Fire on click) captures the closing of the loop like a Single acquisition: the scope goes to Single +
  External + Ext Trig = "Lock control trig" (the FPGA pulse emitted when the lock closes) and the lock
  request is written only once the scope is armed. Captured 16/16 times on the board (before, only when
  the Normal scope happened to be armed at the right sweep, ~60 %).
  The trace stays frozen ("Lock captured - press Auto or Single to refresh") until AUTO, trigger mode
  Auto/Normal, Single, a source / Ext Trig change or unchecking the box; then the user scope settings are
  restored. The "Autoscale" button (Y axis only) keeps the capture.
  Design notes: `lock_in+pid_harmonic/doc/lock_capture.md`.
- **"Fire on click"** checkbox (on by default): a click with "Choose from graph" sets the time / level and
  fires Trigger Lock at once (an active lock is released and armed again with the new value).
- Simulations: `test/lock_capture_ui_sim.js` (UI + controller + scope + lock) and `test/auto_set_c_sim/`
  (the real C controller compiled for the PC).

### Changed
- "Choose from graph": the warning about the scope trigger is recomputed whenever the scope or lock trigger
  settings change; Esc or a second click ("Cancel") cancels a pending click.
- `py/lock_from_registers.py`: does nothing if the lock is already LOCKED / ARMED with the same request
  (it used to open the loop for some ms); `--force` re-arms.

### Fixed
- Every POST reset the scope, so any change (a PID gain, a lock request) disarmed a Single waiting for its
  trigger. A POST without scope changes no longer touches the scope.
- AUTO after a lock capture left Ext Trig on "Lock control trig", and the lock / PID / generator values
  sent with AUTO were dropped. The auto-set now starts from the current parameters and only copies back
  the scope values it computes; an aborted auto-set no longer restarts itself (10 s wait).
- A zoom-out of more than 33x right after a change of time units was ignored.
- Packages no longer include `py/__pycache__` / `*.pyc`.

## v2.3.13 - The lock no longer depends on the web UI

### Changed
- **The lock sequence runs entirely in the FPGA** (`lock_ctrl.v`, state machine OFF / ARMED / LOCKED).
  `lock_control` (0x18) is now command + configuration and is never modified by the FPGA nor rewritten
  from its state. Same bit layout: `[0]` lock now and `[1]` launch lock are requests (0->1 edge locks /
  arms, `[1:0] = 00` releases), `[4:2]` manual enables, `[7:5]` enables when locked, `[9:8]` trigger type,
  `[10]` level direction. Changing a manual enable while locked releases the lock.
  Design notes: `lock_in+pid_harmonic/doc/lock_control.md`.
- **Register 0x1C is now `lock_status` (read only)**, replacing `lock_feedback`: `[0]` armed, `[1]` locked,
  `[4:2]` effective ramp / PID A / PID B enables, `[15:8]` lock counter. No other register moved.
- C controller: `lock_lock_status` replaces `lock_lock_feedback`; `lock_control` is written only when the
  user changes it, and the status (also of a lock started from outside, e.g. Python) is read on every
  request.
- Web UI: Scan / PID A / PID B show the effective enables, plus an OFF / ARMED / LOCKED label with the lock
  count. Trigger Lock / Lock Now stay pressed while requested; a second click releases the lock.
- `resources/config_tool.py` updated for the v0.94 FPGA tree.

### Added
- `py/lock_from_registers.py`: arm, lock now, release and read the status writing only FPGA registers
  (no web UI needed).
- xsim testbench of `lock_ctrl` and a node simulation of UI <-> controller <-> FPGA in `test/`.

### Fixed
- The lock was only "committed" after the web UI copied `lock_feedback` back to `lock_control`; with the
  scope not triggering, the UI showed a wrong state. No POST is sent while locked.
- `resources/remote_control/.../control_hugo.py`: `launch_lock()` / `lock_now()` always failed; added
  `release_lock()` and `lock_status()`.

## v2.3.12 - "Choose from graph" fixed

### Fixed
- **The time picked with "Choose from graph" was wrong in some views.** It is now correct with any zoom,
  offset and time units, with t = 0 on screen or not: it uses the time units of the plotted data (a zoom
  that changes units updated them before the new data arrived) and the real ramp period (the sawtooth
  ramp used the triangle period, so a click outside the first period gave a time never reached).
- A click set both the time and the level trigger; it now sets only the value of the selected trigger type
  (Time, Level, or both for Level+time).

### Removed
- The "Auto-zoom" option (a workaround that moved the zoom to show t = 0). Instead, a warning appears when
  the scope trigger is not Normal/Single + External + Scan floor (the only setup where t = 0 is the scan floor).

### Added
- `test/trig_from_graph_sim.js`: simulation of the click -> time conversion.

## v2.3.11 - Web interface fixes (same as v0.3.11)

### Fixed
- The second of two quick changes was lost while a POST was in flight; Config load during a POST is sent too.
- Indicators (R, X, Y, phase, scope) froze after editing a field; Escape cancels an edit.
- Enter with an out-of-range value sent two POSTs.
- The mouse wheel stopped the scope (it sent Single) and SHIFT + wheel used the wrong sign; a focused field
  sent each wheel step twice.
- **Endless POST loop** (~15 POST/s, it crashed the nginx web server) after loading a config with missing
  keys (e.g. from another App): missing keys keep their value, NaN is never sent, and an anti-loop guard
  limits POSTs.

### Added
- "Cautious mode" on Ecosystem 2.0: if the board answers slowly or another client may be taking it, data is
  not requested until it answers fast again (needs two slow answers in a row; slow answers during our own
  POST are ignored).

## v2.3.10 - FPGA rebuilt with Vivado 2020.1

### Changed
- `lock_in+pid_harmonic/fpga` is now the RedPitaya-FPGA v0.94 project with the lock module. `make` builds
  `red_pitaya.bit` and `fpga.bit.bin`, `make project` opens the Vivado project, `make clean` cleans; Vivado
  2020.1 is loaded inside the Makefile, isolated from the Vivado 2015.2 + Linaro setup of the C controller.
  The 2015.2 design is kept untracked in `fpga_old_2015.2/` (remains in history at v0.3.10).
- The scope is the Red Pitaya 2.0 one: the controller unlocks its trigger (0x94) before each acquisition and
  detects the end of acquisition with conf bit 4 (still works with the 0.9x scope).
- Scope decimation widened to 20 bits in our copy of the FPGA, so the longest time range is again ~68 s
  (decimation 512k, as in v0.3.4).
- The `c/` tools are built by the App Makefile (`make c_tools`) with the flags of the original binaries.
- Kept from the 2015.2 design: lock at 0x40600000, scope at 0x40100000 with the lock signals and lock trigger,
  slow outputs (PWM) driven by the lock, modulation / ramp direction on `exp_n_io[7:6]`, ASG / PID regions
  answer without error.

### Fixed
- Negative scope samples were shown as -1 V (the 2.0 scope returns 16-bit sign-extended samples).
- **Streaming duplicated data:** the scope read data crossed clock domains unsynchronized (FPGA fix in
  `rp_scope_cfg`); the streamer now uses a monotonic write pointer and counts overruns / lost samples.
- Streaming stopped after a few seconds (buffer overflow in `c/stream_tcp_osc_cmd`), the first Start sent no
  data, the end of each streaming was corrupted, and `c/streaming` used 100 % CPU while waiting.
- Error E3 while streaming (the nginx worker blocked waiting for the streaming process); the status label
  flickered.
- Leaving the App with streaming active could read the FPGA while it was reprogrammed (board reboot by
  watchdog): streaming processes are now stopped on App exit and before loading the FPGA.
- Restart after a streaming left the scope frozen and the streaming IP changed (saved as float); transient
  commands are never saved.
- Streaming IPs with the last number >= 128 were rejected; `/lock?name` without `=` gave an error 500.
- A Single click during another POST was lost; the time scale was not restored after Restart.

### Notes
- Decimation 64 (1.95 MS/s) streaming loses ~17 % of the samples (bus limit); decimation >= 128 is sustainable.
- The slow analog outputs AO0-AO3 are not driven by the lock module and `exp_n_io[7]` is always 0, as in the
  2015.2 design.
- FPGA timing does not close (WNS about -10 ns), as in the 2015.2 design.
