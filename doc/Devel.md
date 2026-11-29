# Development: building and modifying the App

How to build, modify, test and install `lock_in+pid_plus` v2.2.1 (branch `master`). The project is a copy of
`rp_lock-in_pid_h` (`lock_in+pid_harmonic` v2.3.30, its history and tags `v0.3`..`v2.3.30` are kept in this repository)
with the lock-in reference replaced; build system, tools and tests are the ones of the base App plus the tests of the
reference. The internal
structure is explained in [Structure.md](Structure.md) and the registers in [FPGA.md](FPGA.md).

- [Source tree](#source-tree)
- [Software requirements](#software-requirements)
- [Building everything](#building-everything)
- [Makefiles and targets](#makefiles-and-targets)
- [C controller (`controllerhf.so`)](#c-controller-controllerhfso)
- [Tools of `c/` (`lock`, `osc`, streaming)](#tools-of-c-lock-osc-streaming)
- [FPGA (Vivado 2020.1)](#fpga-vivado-20201)
- [Web interface (`index.html`)](#web-interface-indexhtml)
- [Registers and `config_tool.py`](#registers-and-config_toolpy)
- [Simulations and tests (`test/`)](#simulations-and-tests-test)
- [Installing on the board](#installing-on-the-board)
- [Versioning and packages](#versioning-and-packages)

## Source tree

```
rp_lock-in_pid_plus/
├── Makefile                 # all = App build + zip + tar into archive/
├── settings.sh              # environment for the C build (Vivado 2015.2 + Linaro)
├── _build_number            # BUILD_NUMBER=N (incremented by make clean_*), not versioned
├── README.md  CHANGELOG.md  CITATION.cff  LICENSE (GPL-3.0)
├── doc/                     # this documentation
├── archive/                 # built packages (*.zip, *.tar.gz), not versioned
├── resources/
│   ├── config_tool.py       # register table -> code generator (see below)
│   ├── doc_tool.py
│   ├── remote_control/http_version/   # control_finn.py, example_usage.py (HTTP API client)
│   ├── remote_control/shh_version/    # SSH client (deprecated)
│   ├── streaming/           # TCP receiver for the streaming (server.c, read_bin.py)
│   ├── process_web_download/, rp_cmds/, code_helpers/ (muxer generator, sin/cos tables)
│   ├── icon.png, logo2.svg  # App icon (2.0.3; same as info/icon.png) and its source logo
│   └── README.md            # streaming and remote control notes
└── lock_in+pid_plus/    # the App (this folder is what is installed on the board)
    ├── Makefile             # controller, c tools, FPGA, target/, zip, tar, upload
    ├── index.html           # web interface (HTML + JS in one file)
    ├── css/  js/            # styles, jquery.mousewheel, js.cookie
    ├── info/info.json       # name and version shown by the Ecosystem; icon.png
    ├── nginx.conf           # extra HTTP endpoints (Lua): /lock, /osc, /streaming, ..., /data (v2.2.3)
    ├── lua/data.lua         # v2.2.3: POST /lock_in+pid_plus/data (common to the lock-in Apps)
    ├── fpga.sh              # Ecosystem 2.0: loads fpga.bit.bin with fpgautil when the App starts
    ├── fpga.conf            # path of the .bit (Ecosystem 0.9x)
    ├── fpga.bit.bin, red_pitaya.bit, fpga.bit   # FPGA images (built)
    ├── controllerhf.so      # C controller (built, versioned)
    ├── src/                 # C controller sources
    │   ├── main.c / main.h  # parameter table, rp_set_params / rp_get_params / rp_get_signals
    │   ├── worker.c / .h    # scope worker thread, auto-set, measurements
    │   ├── fpga.c / fpga.h  # scope registers (0x40100000)
    │   ├── lock.c / .h, fpga_lock.c / .h   # lock registers (0x40600000)
    │   ├── calib.c, generate.c, fpga_awg.c, pid.c, fpga_pid.c   # from the original scope App
    │   ├── lua_data.c, lua_json.c / .h   # v2.2.3: rp_lua_data() of lua/data.lua (common to the lock-in Apps: canonical copy in rp_lock-in_pid_h, its resources/sync_transport.sh)
    │   └── Makefile
    ├── c/                   # tools run on the board: lock, osc, streaming, stream_tcp_osc_cmd
    │   ├── *.c, Makefile, lock.txt, osc.txt, load_bit.sh, stream_start.sh
    ├── py/                  # Python scripts run on the board (hugo.py, lock_from_registers.py, ...)
    ├── fpga/                # FPGA project (Vivado 2020.1, RedPitaya-FPGA structure)
    │   ├── Makefile  README.md  red_pitaya_vivado_Z10.tcl  synCheck.sh
    │   ├── rtl/rtl/         # common Red Pitaya RTL (classic/rp_scope_*.v modified by this App)
    │   ├── prj/v0.94/rtl/   # red_pitaya_top.sv, red_pitaya_ps.sv, lock.v, lock/*.v
    │   │                    #   lock/lia_ref.v (reference of the lock-in), nco32.v, DDS_mem.v, adpll*.v (pruebas/DDS)
    │   ├── prj/v0.94/{ip,sdc}, prj/barebones/ip, sdc/, brd/
    │   └── prj/v0.94/out/   # build products (not versioned)
    ├── doc/                 # design notes: lock_control.md, lock_capture.md, lock_latency.md (+ Doxygen setup)
    ├── test/                # simulations (xsim, node, native C)
    ├── upload_app.sh        # upload the App to a board through SSH (from an extracted package)
    └── target/              # staging folder for the packages (built, not versioned)
```

## Software requirements

| Tool | Version | Used for | Path on the development PC |
|---|---|---|---|
| Xilinx Vivado | **2020.1** | FPGA (synthesis, implementation, `bootgen`, xsim) | `/tools/Xilinx/Vivado/2020.1` (`VIVADO_SETTINGS`) |
| Xilinx Vivado (SDK) | 2015.2 | environment of the C build (`settings.sh`) | `/opt/Xilinx/Vivado/2015.2` |
| Linaro ARM toolchain | gcc-linaro-4.9-2015.02-3 (or 2014.11) `arm-linux-gnueabihf` | cross compiling the controller and the `c/` tools | `/opt/linaro/` |
| GNU make, zip, tar, sed | — | build and packaging | — |
| node.js | any recent (v22 used) | UI simulations in `test/` | — |
| gcc (PC) | — | `test/auto_set_c_sim` | — |
| Python 3 + numpy | — | `resources/config_tool.py`, remote control | — |

The Vivado 2015.2 installation is only needed because `settings.sh` sources it; the C code is compiled
with the Linaro toolchain (`CROSS_COMPILE=arm-linux-gnueabihf-`). Installation notes (kept from the README
of the 0.3.x series, tested on Ubuntu 16.04 at the time):

```bash
# development packages
sudo apt-get install make u-boot-tools curl xz-utils nano zip
# Linaro toolchain in /opt/linaro (settings.sh looks for 2015.02-3 or 2014.11)
TOOLCHAIN="http://releases.linaro.org/15.02/components/toolchain/binaries/arm-linux-gnueabihf/gcc-linaro-4.9-2015.02-3-x86_64_arm-linux-gnueabihf.tar.xz"
#TOOLCHAIN="http://releases.linaro.org/14.11/components/toolchain/binaries/arm-linux-gnueabihf/gcc-linaro-4.9-2014.11-x86_64_arm-linux-gnueabihf.tar.xz"
curl -O $TOOLCHAIN
sudo mkdir -p /opt/linaro && sudo chown $USER:$USER /opt/linaro
tar -xpf *linaro*.tar.xz -C /opt/linaro
# Vivado needs a gmake executable
sudo ln -s /usr/bin/make /usr/bin/gmake
# 32-bit libraries needed by old toolchains on 64-bit Ubuntu
sudo apt-get install libc6-dev-i386
```

Vivado 2015.2 (with the SDK) and Vivado 2020.1 are installed from the Xilinx installers. Only the C part
needs the 2015.2 environment; to build only user-space software Vivado is not needed if `settings.sh` is
adapted (it sources `/opt/Xilinx/Vivado/2015.2/settings64.sh`).

Load the C environment:

```bash
cd rp_lock-in_pid_plus
source settings.sh          # sources /opt/Xilinx/Vivado/2015.2/settings64.sh, adds Linaro to PATH,
                            # exports TOOLCHAIN_PATH and CROSS_COMPILE=arm-linux-gnueabihf-
```

The FPGA Makefile loads Vivado 2020.1 by itself in a clean environment (`env -i`), so it does not matter
whether `settings.sh` was sourced: both environments never mix.

## Building everything

```bash
cd rp_lock-in_pid_plus
source settings.sh
LANG=C make
```

This builds the controller, the `c/` tools and, if any FPGA source changed, the FPGA (about 30 min), then
`target/` and the packages `archive/lock_in+pid_plus-<version>-<build>-devbuild.{zip,tar.gz}`.

A typical rebuild after changing only C or the web page (as devAgent does, FPGA untouched):

```bash
source settings.sh
make -C lock_in+pid_plus clean_app && LANG=C make
```

`clean_app` and `clean_fpga` increment the build number in `_build_number`.

## Makefiles and targets

Root `Makefile`:

| Target | Action |
|---|---|
| `make` / `make all` | `make -C lock_in+pid_plus all zip tar` (packages in `archive/`) |
| `make clean` | `make -C lock_in+pid_plus clean` |
| `make upload` | `make -C lock_in+pid_plus upload` |

`lock_in+pid_plus/Makefile`:

| Target | Action |
|---|---|
| `all` | `controllerhf.so` + `c_tools` + `fpga` |
| `app` | `controllerhf.so` + `c_tools` |
| `controllerhf.so` | builds three variants of the controller: `controllerhf_dbg.so` (DEBUG on), `controllerhf_rld.so` (RELOAD dock) and `controllerhf.so` (the one packaged), editing `src/main.h` / `src/main.c` with `sed` between builds |
| `c_tools` | `make -C c all` (cross compiled `lock`, `osc`, `streaming`, `stream_tcp_osc_cmd`) |
| `fpga` | `red_pitaya.bit` (from `fpga/`), `fpga.bit` (copy) and `fpga.bit.bin` (bootgen) |
| `target/lock_in+pid_plus` | staging of the installable folder (also copies `upload_app.sh`, `resources/`, README, CHANGELOG; sets the version in `info.json` and `index.html`; removes `__pycache__`/`*.pyc`) |
| `zip`, `tar` | packages in `../archive/` (only the App entries of `target/`; `pkg_check` stops on anything else; `tar` also writes `<package>.md5`, the md5 of every file in it) |
| `clean`, `clean_app`, `clean_fpga`, `clean_target` | clean all / C (`src`, `c`, `*.so`, target) / FPGA / target |
| `upload`, `upload_bit`, `upload_html`, `upload_py` | copy to the board by SSH (needs `RPIP`, on the command line or in `../_settings.env`, see below; `check_rpip` stops if it is empty). Since v2.3.15 they depend only on `target/` (`upload_html` sends the `index.html` of `target/`, with the version), make the file system writable with the `rw` script of the OS (`/opt/redpitaya/sbin/rw` with `PATH_REDPITAYA` exported on 2.0, `/boot/sbin/rw` on 0.9x), `upload` keeps `fpga.sh` at 755 and `upload_bit` also sends `fpga.bit.bin`. Never run by the build |

`lock_in+pid_plus/fpga/Makefile`: see [FPGA](#fpga-vivado-20201).

Settings file `_settings.env` (root, not versioned), read by both Makefiles:

```make
RPIP=rp-XXXXXX.local
RPOPTS=-l root -p 22
RPSCP=-P 22
```

## C controller (`controllerhf.so`)

- Sources in `lock_in+pid_plus/src/`, `src/Makefile`: `$(CROSS_COMPILE)gcc`, `-Wall -Werror -g -fPIC`,
  linked with `-shared -lm -lpthread`; `VERSION` and `REVISION` come from `info/info.json` and the build
  number through `CFLAGS`.
- Build: `make -C lock_in+pid_plus controllerhf.so` (with `settings.sh` loaded). The files
  `src/main_controllerhf.so_.c` and `src/main_controllerhf_rld.so_.c` are copies left by the Makefile.
- To install a new `.so` on a running board: copy it and **stop + start the App**
  (`/bazaar?stop=` then `/bazaar?start=lock_in+pid_plus`), so that nginx loads the new library.
- Debug output (`TRACE`) goes to the nginx log when built with `DEBUG` (`controllerhf_dbg.so`).

## Tools of `c/` (`lock`, `osc`, streaming)

| Tool | Source | Purpose |
|---|---|---|
| `lock` | `c/lock.c` | read/write the lock registers by name (`/lock_in+pid_plus/lock`) |
| `osc` | `c/osc.c` | read/write the scope registers by name, `dump` of both buffers (`/lock_in+pid_plus/osc`) |
| `streaming` | `c/streaming.c` | waits for `stream_cmd`, launches `stream_tcp_osc_cmd` (`/lock_in+pid_plus/streaming`, through `stream_start.sh`) |
| `stream_tcp_osc_cmd` | `c/stream_tcp_osc_cmd.c` | reads the scope buffers continuously and sends them over TCP: `stream_tcp_osc_cmd <host> <port> <send_min_len>` |

**From the development PC (cross compilation, since v2.3.10).** `c/Makefile` uses `$(CROSS_COMPILE)gcc`
with its own flags (`-g -std=gnu11 -fstack-protector-strong`, plus `-Wno-overflow` for `lock`/`osc`), the
same as the original binaries built on the board, independent of the `CFLAGS` of the App Makefile:

```bash
cd rp_lock-in_pid_plus
source settings.sh                       # CROSS_COMPILE=arm-linux-gnueabihf-
make -C lock_in+pid_plus c_tools     # or: make -C lock_in+pid_plus/c all
make -C lock_in+pid_plus/c clean
```

`make all`, `make app` and the packages include `c_tools`, so the binaries in `target/` always match their
sources. Extra flags: `make -C lock_in+pid_plus/c EXTRA_CFLAGS=-Wall`.

**On the board (as before v2.3.10).** With `CROSS_COMPILE` empty the same Makefile uses the native `gcc`:

```bash
ssh root@rp-XXXXXX.local
export PATH_REDPITAYA=/opt/redpitaya; /opt/redpitaya/sbin/rw     # read-write file system (Ecosystem 2.0)
cd /opt/redpitaya/www/apps/lock_in+pid_plus/c
make clean && make all
```

The original binaries were built with gcc 5.4 on a 0.9x board. Whether RedPitaya_OS 2.04 still ships
`gcc` and `make` has **not been checked (a confirmar)**; cross compilation is the supported way.

## FPGA (Vivado 2020.1)

`lock_in+pid_plus/fpga/` follows the structure of
[RedPitaya-FPGA](https://github.com/RedPitaya/RedPitaya-FPGA) (project `v0.94`, model `Z10`), with the
`lock` module of the App. Details: `fpga/README.md`.

```bash
cd rp_lock-in_pid_plus/lock_in+pid_plus/fpga
make            # prj/v0.94/out/red_pitaya.bit + prj/v0.94/out/fpga.bit.bin (bootgen)
make bit        # only the bitstream
make bin        # only fpga.bit.bin from an existing red_pitaya.bit
make project    # create prj/v0.94/build/redpitaya.xpr and open it in the Vivado GUI (no synthesis)
make clean      # remove the build products of PRJ
make help
```

Variables: `VIVADO_SETTINGS` (default `/tools/Xilinx/Vivado/2020.1/settings64.sh`), `PRJ` (`v0.94`),
`MODEL` (`Z10`), `DEFINES`. Any change in `rtl/`, `prj/v0.94/{rtl,ip,sdc}`, `sdc/`, `brd/` or the tcl
rebuilds the bitstream. After a build `synCheck.sh` writes a report (timing, critical warnings) to
`prj/v0.94/out/`; the log is `prj/v0.94/out/vivado.log`.

From the App folder, `make fpga` builds through this Makefile and copies `red_pitaya.bit`, `fpga.bit` and
`fpga.bit.bin` to the App. On Ecosystem 2.0 only `fpga.bit.bin` is used (by `fpga.sh`).

Where to change things:

| What | File |
|---|---|
| Lock module (registers, muxers, lock-in, outputs) | `prj/v0.94/rtl/lock.v` (bus decoder generated by `config_tool.py`) |
| Submodules (PID, filters, ramp, lock control) | `prj/v0.94/rtl/lock/*.v` |
| Lock-in reference (DDS, harmonic, ADPLL) | `prj/v0.94/rtl/lock/lia_ref.v` (instance `i_lia_ref` in `lock.v`), `nco32.v`, `DDS_mem.v`, `adpll.v` + `adpll_*.v` (from `pruebas/DDS`); test `test/lia_ref_sim.sh` |
| Connections to ADC/DAC/scope/PWM/DIO | `prj/v0.94/rtl/red_pitaya_top.sv` |
| Scope (decimation, `osc_ctrl_i`, bus read) | `rtl/rtl/classic/rp_scope_com.v`, `rp_scope_cfg.v`, `rp_decim.v` |
| Constraints | `sdc/red_pitaya.xdc`, `prj/v0.94/sdc/` |

Known: timing does not fully close; the App works. This App: 2.1.0-rc2 WNS −0.816 ns (544 endpoints), 2.1.0-rc1
−0.925 ns, 2.0.0-rc4 −0.914 ns, all in paths inherited from the base App (PID A/B, LPF X/Y, scope); the new logic
(`lia_ref`, ADPLL, harmonic multiplier: +0.679 ns worst) has no negative slack (CHANGELOG v2.1.0). Base App: the timing
of the v2.3.23 image (new `lock_ctrl.v`) is not in the CHANGELOG (**a confirmar**). v2.3.20: WNS −0.888 ns, TNS −217.4 ns (762 endpoints; the
references reach the lock-in 1 clock later than the outputs, so that the phase through the DAC is the one of v2.3.18).
v2.3.19: WNS −1.099 ns, TNS −207.5 ns (774 endpoints) after
adding pipeline registers to the lock-in, PIDs, generator and outputs ([`lock_latency.md`](../lock_in+pid_plus/doc/lock_latency.md));
v2.3.17: WNS −8.954 ns, TNS −9565 ns (v2.3.15: −10.035 / −8637), the worst paths were the long combinational paths of
the loop (PID → scope muxes, outputs). If you add logic between two registers of the loop, keep it short (8 ns) or
add a register and document its latency; the bus read of the lock module meets timing (+1.892 ns) with the 2-cycle multicycle constraint
of `prj/v0.94/sdc/red_pitaya.xdc` l. 82-83 (CHANGELOG v2.3.17, `devAgent.md`). If you add a register to the read
mux of `lock.v`, keep it a register of `adc_clk` held during `sys_ren` (as the `*_rd` copies), or the multicycle
constraint is no longer valid ([FPGA.md](FPGA.md#lock-module-0x40600000)). Simulations of `lock_ctrl.v` and of
the bus reads: see [test/](#simulations-and-tests-test).

## Web interface (`index.html`)

- Everything (HTML, CSS overrides, JavaScript) is in `index.html`; it uses jQuery, Bootstrap and Flot from
  the Ecosystem (`../assets/`) and `js/jquery.mousewheel.js`, `js/js.cookie.min.js` of the App.
- The version shown in the title is set when packaging (`var app_version = 'VERSION'` is replaced in
  `target/`): test with the file from `target/`, not from the source folder.
- To try a change on the board without rebuilding the rest, copy `index.html` (and `js/`, `css/`) to
  `/opt/redpitaya/www/apps/lock_in+pid_plus/` (`upload_app.sh -w <host>` does it) and reload the page;
  `nginx.conf` serves `index.html` with `Cache-Control: no-cache`.
- Syntax check: extract the scripts and run `node --check` (as devAgent does), and run the node
  simulations of `test/`, which load the functions of `index.html`.
- Blocks marked with comments like `[LOCK CAPTURE BEGIN]` / `[TRIG FROM GRAPH BEGIN]` are used by the
  simulations; keep the markers. Those of 2.2.0: `[RAMP CALC]` (l. 3719-3945) and `[RAMP UI]` (l. 3947-4257), the
  Ramp Controller; `[RESET ZOOM]` (l. 3602-3717, with the whole / half cycle of rc3); `[FORCEX]` (l. 330-463, rc4, extended in 2.2.1:
  retried POSTs, check of the window sent; see [Structure.md](Structure.md#time-window-of-the-plot-and-force-x)).

## Registers and `config_tool.py`

`resources/config_tool.py` keeps the list of the lock registers (name, width, sign, reset value,
description, UI widget) and of the scope registers, and regenerates the code between "dock" markers:

| Output | Docks |
|---|---|
| `fpga/prj/v0.94/rtl/lock.v` | `[WIREREG DOCK]`, `[FPGA MEMORY DOCK]` |
| `src/fpga_lock.h`, `src/lock.c`, `src/main.c`, `src/main.h` | register struct, `[FPGAUPDATE DOCK]`, `[MAINDEFH DOCK]`, parameter table |
| `index.html` | fields and selectors |
| `c/lock.c`, `c/osc.c`, `c/lock.txt`, `c/osc.txt` | `[LOCKREGS DOCK]`, `[OSCREGS DOCK]`, CSV files |
| `py/hugo.py` | register tables |

Usage (from inside `rp_lock-in_pid_plus/`): `python3 resources/config_tool.py` (verilog, main, html, py), or
with arguments `verilog|fpga`, `main`, `html`, `py`, `rp_c`, `all`, `clean`. Each run moves the modified
files to `name_YYYYMMDD_HHmmss.ext` backups. Hand-written blocks inside a dock (e.g. the `c_block` of
`lock_control` in `[FPGAUPDATE DOCK]`) are kept in the table of the tool; review the diff after running it.
Updated for the v0.94 tree in v2.3.13; v2.3.15: `index=` of each register (for `TrgUnlock`, index 37 of the
scope) and the ranges of `lock.txt`/`osc.txt`; v2.3.17: the generated read mux of `lock.v` uses the `*_rd` copies
and loads `sys_rdata` only on reads. **The `html` output is out of date** (its `input_buttons` list is the one of
v2.3.13): `index.html` has been edited by hand since v2.3.15, do not regenerate it (`devAgent.md`, 2026-10-09 12:14).

After adding or changing a register: run the tool, rebuild FPGA + controller + tools, and update
[FPGA.md](FPGA.md).

## Simulations and tests (`test/`)

| Test | Command | What it checks |
|---|---|---|
| `lock_ctrl_tb.v` | `test/lock_ctrl_sim.sh [work_dir]` (Vivado 2020.1 xsim) | the lock state machine `lock_ctrl.v`; prints `TB RESULT: PASS` |
| `lock_ctrl_ui_sim.js` | `node test/lock_ctrl_ui_sim.js` | UI ↔ controller ↔ FPGA model of the lock control (v2.3.13) |
| `lock_capture_ui_sim.js` | `node test/lock_capture_ui_sim.js` | Capture Lock, Fire on click, restore, AUTO (v2.3.14) |
| `trig_from_graph_sim.js` | `node test/trig_from_graph_sim.js` | click → time conversion of *Choose from graph* (v2.3.12) |
| `trig_input_units_sim.js` | `node test/trig_input_units_sim.js [--old]` | Time / Level trigger fields with units, empty fields not sent as 0 (v2.3.16) |
| `lock_bus_read_tb.sv` | `test/lock_bus_read_sim.sh [work_dir [lock.v]]` (Vivado 2020.1 xsim) | bus reads of `lock.v` through `sys_bus_cdc` with asynchronous clocks: `sys_rdata` stable when the PS takes it (v2.3.17); prints `TB RESULT: PASS` |
| `config_load_window_sim.js` | `node test/config_load_window_sim.js [--old]` | Config → load of the time window: conversion, and the real chunked send of `index.html` against a model of `rp_set_params()` (forceX handshake) plus a GET poll (v2.3.17) |
| `last_config_sim.js` | `node test/last_config_sim.js [index.html]` | "Load last config on init" (default checked, localStorage), restore of the last config / defaults on init, hold of the last config, Load last config / Reset to defaults, Restart and recoveries restore the tab state, Lock Control below Outputs (v2.3.27, 35 checks) |
| `config_load_block_sim.js` | `node test/config_load_block_sim.js [index.html]` | the option "Don't turn on PIDs and Ramp on config loading": unchecked by default, Config → load and Restart restore ramp / Scan enable / PIDs as saved, checked keeps them off, lock requests always 0 (v2.3.26, 10 checks) |
| `lock_latency_tb.sv` | `test/lock_latency_sim.sh [work_dir [old_ref]]` (Vivado 2020.1 xsim) | `lock.v` of the working tree side by side with the one of a commit (default v2.3.18): every signal is the old one delayed by the latency of [`lock_latency.md`](../lock_in+pid_plus/doc/lock_latency.md), bit by bit (v2.3.19); prints `TB RESULT: PASS` |
| `auto_set_c_sim/` | `test/auto_set_c_sim/run.sh [src dir]` | the real C controller compiled for the PC with fake `/dev/mem` (`fake_hw.h`, `harness.c`): AUTO after a capture, forceX; since v2.3.23 also a model of the circular scope buffer and of the lock pulse (slow windows, Capture Lock with history, time trigger after a stopped ramp); since v2.3.26 section 10: Auto waits for the trigger, forced after its time limit (`SIM_AUTO=1` runs only it); since v2.3.29 section 11: Raw Mode trigger level (threshold registers, AUTO in Raw Mode; since v2.3.30 also the AUTO level at the middle with a calibration offset and a normalized full scale other than 1 V, volts and Raw, and half counts; since 2.2.2 the EEPROM is an image written by the harness (`fake_fopen()`, old layout with the defaults of `calib.c` up to 2.2.1) and 11.17-11.24: Measure in Raw Mode without the calibration offset, scale of the signal of each scope channel (`src/sig_scale.h`), the `calib_*` params, pidA_in with PID input in1 (nominal since 2.2.2 3rd commit, `RP_SIG_PID_IN_CALIB` 0; built with 1: the IN1 calibration) and out1 (plus); 72 checks) |
| `calib_test.c` | `gcc -Wall -Werror -Isrc -o /tmp/calib_test test/calib_test.c src/calib.c src/fpga.c -lm && /tmp/calib_test [dir]` | the calibration reader of `src/calib.c` (2.2.2, the file of lock_in+pid 2.2.17) on EEPROM images built from real dumps (Gen2 Pro v2.0 format 6, RP2 format 1) and on garbage / corrupt images: full scales, offsets (LV / HV, sign), DAC full scale from `hw_rev`, factory zone and nominal fall-backs, and the scope volts equal to the official formula (38 checks) |
| `calib_display_sim.js` | `node test/calib_display_sim.js [index.html]` (needs `gcc`) | the `[CALIB DISPLAY]` block of the page (2.2.2): scales of inputs / internal signals / outputs with no calibration, Gen1 (RP2) and Gen2 values, HV, mixed ranges, probe, routing of Out1 / Out2, PID inputs (in1 / in2 / in1-in2 of plus), out1 / out2; 800 random cases compared with `src/sig_scale.h` (`test/sig_scale_dump.c` compiled with gcc); unit parsers; the real label functions (ramp, PID set point, level trigger) with Raw Mode on / off; static checks of the C (Raw Measure without offset, `calib_*` params as the last 13 of the table, `PARAMS_TAIL_NUM` 17 and `resources/config_tool.py`) (52 checks; 2.2.2, 2nd commit: the one-line switch of the PID inputs in1 / in2 / in1-in2, page = C in both positions; 3rd commit: default 0, nominal, decision of the user 2026-11-27) |
| `disp_labels_sim.js` | `node test/disp_labels_sim.js [index.html]` | titles of the lock-in displays (X, Y, R, ϕ) with Raw Mode on / off / on / off through the real `display_update()` (2.2.2: they stayed `X [int]` after Raw Mode off; 7 checks, 2.2.1 fails 4); bug 11 (2.2.2, 2nd commit, checks 11.1-11.3): the real `format_oom()` through the real `display_update()`, the case of the board (in2 HV, 97 counts) and a sweep of 331 integers × 2 signs × 12 scales: no exponential notation (10 checks; the page before fails 3) |
| `minor_ui_sim.js` | `node test/minor_ui_sim.js [index.html]` | wheel → τ/f text, X+ up to 68.72 s, labels (v2.3.18) |
| `ramp_mod_period_tb.v` | `test/ramp_mod_period_sim.sh [work_dir]` (Vivado 2020.1 xsim) | periods of the ramp floor/ceil triggers and of the harmonic modulation trigger on the RTL, the formulas used by Reset zoom (v2.3.21); prints `TB RESULT: PASS` |
| `reset_zoom_sim.js` | `node test/reset_zoom_sim.js [index.html] [--old]` | the real `resetZoom()` against a model of the time range code of `src/main.c` (v2.3.21; 0.98 × T and trace clearing since v2.3.23); since 2.2.0-rc3 cases C1-C15: whole period / rising half alternation with Scan floor and a triangle, Dec, break of the cycle by hand / window / ramp / trigger, sawtooth, Scan ceil, Source, slow scan, Lock osc. screen, handlers that call the break (57 checks) |
| `plot_wheel_sim.js` | `node test/plot_wheel_sim.js [index.html]` | mouse wheel on the plot: no key / SHIFT / ALT, limits, debounce, Capture Lock (v2.3.22) |
| `osc_presets_sim.js` | `node test/osc_presets_sim.js [index.html]` | the OscA\|OscB presets, the `usr` dialog and the Ext Trig → Trigger panel rule (v2.3.24) |
| `lock_quick_trig_sim.js` | `node test/lock_quick_trig_sim.js [index.html]` | the quick trigger buttons time / level / time+level of Lock Control: type set, pending click without POST, one click on the graph → values + one Trigger Lock (Capture Lock), cancel, ARMED / LOCKED, POST in flight (also LOCKED + POST in flight: release then request), message without layout shift, buttons in one centered flex row; uses the harness of `lock_capture_ui_sim.js` (v2.3.28, 57 checks) |
| `raw_trigger_sim.js` | `node test/raw_trigger_sim.js [index.html]` | the scope trigger level in Raw Mode (ADC counts): `[RAW TRIGGER]` block, Level field, Raw Mode button, Config → load, code checks of the page and of `src/` (v2.3.29, 45 checks; v2.3.30: half counts rounded as the controller and AUTO code checks, 53 checks; 2.2.2: the Level field rounded with `trigLevelDecimals()`, the same text keeps the level, 58 checks) |
| `lia_ref_tb.sv` | `test/lia_ref_sim.sh [work_dir]` (Vivado 2020.1 xsim) | the lock-in reference `lia_ref.v` inside `lock.v`: frequency of the DDS, `x_ref` = `cos_ref` with N = 0, ADPLL locked to IN1 / DIO0_P / IN2, change of source (2.0.0-rc4), harmonics N = 0, 1, 2, 31 against a model of the phase on every clock, R of a sine at (N+1)·f, −N·`pll_phase_off` with a reference on IN2 (case 7c, 2.1.0-rc2), 0x1D0 reads 0; prints `TB RESULT: PASS` |
| `lia_ref_ui_sim.js` | `node test/lia_ref_ui_sim.js [index.html]` | the `[LIA REF]` block of the page: Frequency (units, ftw hi/lo, wheel), Demod. phase, ADPLL status text and warning, *Harmonic* (parse, apply, reject + restore, wheel limits 1 / 32, N+1 shown), Reset zoom with ref. period (95/95 in 2.1.0-rc1) |
| `ramp_ui_sim.js` | `node test/ramp_ui_sim.js [index.html]` | the `[RAMP CALC]` / `[RAMP UI]` blocks of the page (2.2.0; 73 checks in rc4): cycle model of `gen_ramp.v` (period and value after the scan floor, triangle / sawtooth, both directions; the triangle rises after the floor in both directions), f → step (nearest frequency, float32 steps, limits), amplitude / offset round trip and clamps, parsers, wheel targets (1/10/100/1000 Hz, minimum move), zoom → limits (rising half of the triangle), UI flows (tabs, no drift on amplitude changes, sawtooth, Lock osc. screen on / zoom / follow / slow scan / capture / off / Single); part 6 (rc2): *Ramp period* in s / ms, clamp, "-0 mV"; part 7 (rc3 / rc4): half window, no tooltips, box of the tabs, tolerance $10^{-4}$ of the window |
| `forcex_race_sim.js` | `node test/forcex_race_sim.js [index.html] [--old]` | the `[FORCEX]` block (2.2.0-rc4, 2.2.1): harness of `lock_capture_ui_sim.js` with the real `sendParams()` / `doGetData()` / `loadParams()` / `resetZoom()` / `postParamsChunks()` and a model of the time range code of `src/main.c` (since 2.2.1 it follows `main.c`: `forcex_state`, ratio 0.03, `FORCEX_STALE_MS` 1500 ms, `GUI_XMIN` / `GUI_XMAX` compared as float32, POST without a window; GET answers carry the server params of when they started). Cases 1-4 (rc4): 2nd Reset zoom at 25 moments of the polling, wheel zoom from t = 0 at 25 moments, forceX of another client, forceX of the POST answer. Case 5 (2.2.1): the POST of the 1st click times out (nginx hung 2.5 s) and is retried, the 2nd click comes during the wait, 12 runs (timed-out POST lost / served at the end of the hang / plus a GET in the new units), the retry goes without `xmin` / `xmax`, kp changed during the wait, also back to the old value. Case 6 (2.2.1, 2nd round): the POST is served at once and only its answer is lost (hook `__serve = true` of the board test), from s and from µs, 2nd click at 100 / 350 / 1000 / 1900 ms with 1 lost answer and at 2300 / 3000 ms with 2, plus 2 runs not served (16 runs); no units on the other side of ms, at most 12 POSTs per run. Case 7: a zoom 100× smaller right after a forceX, ignored by the server and sent again after `forcex_hold_ms`. **19 checks**, 19/19; `--old` on the first round of 2.2.1 fails 6b, 6c and 7b, on 2.2.0 5 checks (5c, 5e …), on rc3 4/25 and 25/25 |
| `trig_level_test.c` | `gcc -Wall -Werror -Isrc -o /tmp/trig_level_test test/trig_level_test.c src/fpga.c -lm && /tmp/trig_level_test` | `osc_fpga_cnv_cnt_to_trig_v()` is the inverse of `osc_fpga_cnv_v_to_cnt()` for every 14-bit level (real `src/fpga.c`, v2.3.29); levels with a fraction rounded as the page, Math.round (v2.3.30) |

Run them from `lock_in+pid_plus/`. All exit with code 1 on failure. `--old` runs a check against the code of
the previous version (it must fail). `lock_ctrl_tb.v` covers 32-bit time triggers ≥ $2^{31}$ since v2.3.15 (cases
14-15). Results of v2.3.17 (`devAgent.md`, `build_logs/rp_lock-in_pid_h_20261009_2124_v2317c_sim.txt`):
`lock_ctrl_sim` 35/35, `lock_bus_read_sim` PASS (0 unstable reads of 4000), `lock_ctrl_ui_sim` 28/28,
`lock_capture_ui_sim` 63/63, `trig_input_units_sim` 38/38, `trig_from_graph_sim` 0 failures,
| `lua_data_test.py` | `python3 -I test/lua_data_test.py` (needs `gcc`, `requests`, `numpy`) | v2.2.3, POST `<App>/data`: host build of `src/lua_data.c` + `lua_json.c` + `test/lua_api_mock.c` reached with ctypes as `lua/data.lua` does (no LuaJIT on the PC): `dlopen(RTLD_NOLOAD)` (NULL before / after the load, same instance through a symlink), answers of `rp_lua_data()` (probe, cJSON numbers, strings, broken bodies, a 6 kB Config load in one body, more than `PARAMS_NUM` params), `control_finn.py` against a local server (100 calls, 0 `POST /data`; 404 / 405 → `/data`; the `control_finn.py` of 2.2.2 (commit `d59222b`) → `/data`; App not loaded / another App), static checks of `data.lua` / `nginx.conf` / Makefiles, App id from the URI, the same sources built for another App, only `rp_lua_data` exported, frozen FFI contract equal to 3.0.0; the App loaded / unloaded by `test/rp_module_mock.c` (`rp_module_ctx` with the layouts of 2.00-35 and 2025.2), section G: running App only (a mapped, not running copy is never called; `app.id` `main_menu` with a resident foreign `.so`; another instance refused; failed start; no `rp_module_ctx` → 404; header layout vs `study_refs` and the `.dynsym` of the board nginx) (47 checks) |
| `lua_data_page_sim.js` | `node test/lua_data_page_sim.js [index.html] [--old]` | v2.2.3: the real `[LUA DATA]` block, `probeApp()` and `postParamsChunks()` against an nginx model: everything through `<App>/data` (100 sends, 0 `POST /data`), 404 / 405 → `/data` and kept until the next `probeApp()`, retry of a timed-out chunk on `<App>/data` without `xmin` / `xmax`, 500 = failure, probe answers (another App, none, none in time, first Lua request of 3.5 s), static checks (only POSTs of the page). 26 checks; the page of 2.2.2 (`--old`) fails 22 |
`config_load_window_sim` 21/21; `auto_set_c_sim` 14/14 (v2.3.15). Counts reported in the CHANGELOG for later
versions: `lock_ctrl_sim` 45/45, `auto_set_c_sim` 44/44, `lock_capture_ui_sim` 79/79, `reset_zoom_sim` 29/29 (v2.3.23);
`plot_wheel_sim` 59 checks (v2.3.22); `ramp_mod_period_sim` 10 checks (v2.3.21); `minor_ui_sim` 7 checks (v2.3.18);
`osc_presets_sim` 37 checks (v2.3.24). A full run of all the tests on 2.3.24 is **a confirmar** (not in this page's sources).
This App, 2.1.0 (CHANGELOG rc1 / rc2): `lia_ref_sim` PASS (cases 7, 7b, 7c of the harmonic), `lock_bus_read_sim` PASS,
`lia_ref_ui_sim` 95/95, `auto_set_c_sim` 64/64. `minor_ui_sim` and `trig_input_units_sim` failed from 2.0.2 to 2.1.0
(their extraction of the page did not define `input_wrap`); fixed in 2.2.0, they now take the real `input_wrap`.
2.2.0-rc1 (CHANGELOG, `devAgent.md` 2026-11-12 15:57): all 15 node sims pass, `ramp_ui_sim` 44/44, also against
the `index.html` of the package. 2.2.0-rc4 (CHANGELOG, `devAgent.md` 2026-11-13 11:55): all **16** node sims pass
(new `forcex_race_sim` 7/7), `ramp_ui_sim` 73/73, `reset_zoom_sim` 57/57 (rc3), `trig_input_units_sim` with case 10
(*Ramp period* typed as `10 ms`, 43 checks, rc2); `config_load_window_sim`, `lock_capture_ui_sim`, `lock_ctrl_ui_sim`
and `osc_presets_sim` take the `[FORCEX]` block (they use the real `sendParams()`). 2.2.1 (CHANGELOG, `devAgent.md`
2026-11-13 18:45 and 23:05): `forcex_race_sim` **19/19** (cases 5-7 new); the other node sims pass, also against the
`index.html` of the package; `node --check` OK. The C and RTL tests were not run again (no C nor FPGA change). Board test
of 2.2.1: PASS (`reportes/lock-in_pid_plus/2026-11-13_2312_forcex_retry2.md`, Apps folder; see
[Structure.md](Structure.md#a-post-retried-after-a-timeout-and-a-window-that-the-server-does-not-take-221)).
2.2.2 (calibration, port of lock_in+pid 2.2.17; CHANGELOG, `devAgent.md` 2026-11-26): `calib_test` 38/38,
`calib_display_sim` 49/49 (800 cases page = C), `disp_labels_sim` 7/7, `raw_trigger_sim` 58/58, `auto_set_c_sim` 72/72,
`trig_level_test` PASS and the other 15 node sims with their counts of 2.2.1, also against the `index.html` of the
package. The RTL testbenches (xsim) were not run (FPGA unchanged).

The Python client `control_finn.py` was tested by devAgent against a fake HTTP server of the board (Lua argument
order, `c/lock`/`c/osc`, 2.0 scope with trigger lock, a model of the C worker, `/data` that only answers a body
sent with the headers). Those scripts are not in the repository (devAgent scratchpad); the board tests are in
`reportes/lock-in_pid_h.md`.

On the board the reference test is the LOCK MODE procedure of `test_files/lock_test.md` (Apps root),
with `dummy_simulator` on a second board; reports in `reportes/lock-in_pid_h_lock_test/`.

## Installing on the board

From a package (`archive/*.tar.gz` or `.zip`), extracted **on the PC**:

```bash
tar -xzf lock_in+pid_plus-2.2.3-<build>-devbuild.tar.gz
cd <extracted folder>                    # it has upload_app.sh and the folder lock_in+pid_plus/
./upload_app.sh [-w] [-p port_number] rp-XXXXXX.local
#   -w              upload only the web interface (index.html, css, js)
#   -p port_number  SSH port (default 22)
#   -h              help
ssh root@rp-XXXXXX.local systemctl restart redpitaya_nginx   # 2.2.3: nginx reads the new location <App>/data
```

**2.2.3: restart nginx after installing** (or after changing `nginx.conf` / `lua/data.lua`): nginx reads the
`nginx.conf` of the Apps only when it starts. Until then `/lock_in+pid_plus/data` answers 404 and the page and
`control_finn.py` use `POST /data` (they work, but every POST leaves a connection open, as before). The console of the
page says so (`appDataPost: ... answered 404 ...`). Restarting nginx unloads the App: open the page again.

`upload_app.sh` (restructured in 2.0.2, same behavior; it can be run from any directory): creates an SSH key if there
is none and copies it to the board (`ssh-copy-id`, asks the root password once), makes the file system writable
(`/opt/redpitaya/sbin/rw` on Ecosystem 2.0, `/boot/sbin/rw` on 0.9x), replaces
`/opt/redpitaya/www/apps/lock_in+pid_plus/` and copies the App (with `-w`, only the web interface). By hand: copy the folder
`lock_in+pid_plus/` of the package (not the source folder) to `/opt/redpitaya/www/apps/` with the
file system in read-write mode, keeping `fpga.sh` executable (755).

After installing: open the App page, or stop + start it (`/bazaar?stop=`, `/bazaar?start=lock_in+pid_plus`)
if an older version was running. If `nginx.conf` changed, restart nginx
(`systemctl restart redpitaya_nginx`). On Ecosystem 2.0 `reload_fpga` is not supported: restarting the App
reloads the FPGA.

Notes for Ecosystem 2.0 (`testAgent.md`):

- In a non-interactive SSH, `rw` needs `PATH_REDPITAYA`: `export PATH_REDPITAYA=/opt/redpitaya; /opt/redpitaya/sbin/rw`.
  The `upload*` targets of the Makefile do so since v2.3.15, and `upload_app.sh` since v2.3.18 (l. 117-119:
  `/opt/redpitaya/sbin/rw` on Ecosystem 2.0, `/boot/sbin/rw` on 0.9x).
- Each `POST /data` (page, `curl`, `control_finn.py`) leaves an open connection in the nginx of the board; after
  long test sessions restart it with `systemctl restart redpitaya_nginx` (then start the App again)
  ([Remote.md](Remote.md#known-issue-of-the-ecosystem-post-data-leaves-connections-open)).
- Close any browser tab with the main menu of the board before testing: it can relaunch the main menu and
  unload the App.

## Versioning and packages

- Version: `lock_in+pid_plus/info/info.json` (`"version": "2.2.1-BUILD_NUMBER"`), `CHANGELOG.md`, `README.md`
  ("Current version"). Since v2.3.19 the build writes the version of `info.json` in `<title>` and in the page title
  of `target/…/index.html` (Makefile l. 101-102); the title in the source `index.html` (`Lock-in+PID plus (v2.2.0)`, l. 19) does
  not matter. Build number: `_build_number`.
  Revision: `REVISION` (default `devbuild`).
- Package name: `lock_in+pid_plus-<VER>-<BUILD_NUMBER>-<REVISION>.{zip,tar.gz}` in `archive/`.
- Branch `master`. Tags of this App: `v0.9.0`, `v0.9.1` (development builds), `v2.0.0-rc1` .. `rc4`, `v2.0.0`,
  `v2.0.1` .. `v2.0.3`, `v2.1.0-rc1` .. `rc3`, `v2.1.0`, `v2.2.0-rc1` .. `rc4`, `v2.2.0`, `v2.2.1`. The tags `v0.1` .. `v2.3.30`
  without a suffix of the 0.x / 2.3.x series are the history of `lock_in+pid_harmonic` (the base App). Local repository
  only (no GitHub repository yet).
- Packages in `archive/`: 2.1.0 `lock_in+pid_plus-2.1.0-9-devbuild` (rc1), `-11-devbuild` (rc2), `-14-devbuild` (rc3);
  2.2.0 `lock_in+pid_plus-2.2.0-15-devbuild` (rc1), `-16-` (rc2), `-17-` (rc3), **`-18-devbuild` (rc4 = 2.2.0)**; 2.2.1
  **`lock_in+pid_plus-2.2.1-19-devbuild`** (tar.gz md5 `366737f3…`, the build of the second round); all with the same
  `fpga.bit.bin` as 2.1.0 (`f4a55f64…`), only the web page changed.
