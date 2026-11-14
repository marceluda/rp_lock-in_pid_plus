# RP Lock-in+PID plus — documentation

Documentation of `lock_in+pid_plus` **v2.2.1** (package 2.2.1-19, branch `master`, Ecosystem 2.0, FPGA built with
Vivado 2020.1; the FPGA is the one of 2.1.0, 2.2.0 and 2.2.1 change only the web page). Back to the [project README](../README.md) · [CHANGELOG](../CHANGELOG.md).

The App is `lock_in+pid_harmonic` v2.3.30 with a new lock-in reference (32-bit DDS by frequency, external reference
through an ADPLL, demodulation on a harmonic ×1 … ×32) and without F1..F3. The lock-in reference is described in
[App.md](App.md#lock-in-reference), [Usage.md](Usage.md#lock-in-reference), [FPGA.md](FPGA.md#lock-in-reference-lock_inpid_plus)
and [Remote.md](Remote.md#lock-in-reference-frequency-harmonic-external-reference); the other instruments work as in
the base App, and some screenshots of `.Usage/` were taken with it (`lock_in+pid_harmonic` v2.3.24; the panels are the
same except *Lock-in modules* and *Ramp Controller*).

New in 2.2.0: the *Ramp Controller* of the web page sets the ramp by period (steps, or the whole period in `s` / `ms`)
or by frequency / amplitude / offset, and *Lock osc. screen* shows the rising half of a triangle (one period of a
sawtooth) and turns a time zoom of the scope into new ramp limits: [Usage.md](Usage.md#ramp-controller), formulas in
[App.md](App.md#ramp-generator-scan). *Reset zoom* with Scan floor and a triangle alternates whole period / rising half
([Usage.md](Usage.md#reset-zoom-whole-period--rising-half)); the *Force X* of the server is applied once
([Structure.md](Structure.md#time-window-of-the-plot-and-force-x)).

New in 2.2.1: a POST retried after a timeout of nginx no longer undoes a time window set meanwhile (the second click
of *Reset zoom*), the page checks that the server took the window it sent and sends it again if not, and a value changed
back during a POST in flight is kept ([Structure.md](Structure.md#a-post-retried-after-a-timeout-and-a-window-that-the-server-does-not-take-221)).

| Document | Contents |
|---|---|
| [App.md](App.md) | The instruments of the App and their technical data: frequencies, filters, gains, ranges, time spans, measured lock performance |
| [Usage.md](Usage.md) | The web interface panel by panel, and the procedures: scan, lock-in, close and check a lock, configs |
| [Structure.md](Structure.md) | How the web page, the server (nginx + `controllerhf.so`) and the FPGA work together; block diagrams of the FPGA |
| [FPGA.md](FPGA.md) | Register map of the lock module and of the oscilloscope, bit fields and selector values |
| [Remote.md](Remote.md) | Remote control over HTTP (`/lock`, `/osc`, `/data`) with Python (`control_finn.py`) examples; known issue of `POST /data`; tools and scripts on the board |
| [Devel.md](Devel.md) | Source tree, requirements, building (C, `c/` tools, FPGA), tests, installation |

Design notes kept with the sources (`lock_in+pid_plus/doc/`):

- [`lock_control.md`](../lock_in+pid_plus/doc/lock_control.md): the lock control of v2.3.13
  (`lock_control` / `lock_status`, state machine in the FPGA, locking from Python).
- [`lock_capture.md`](../lock_in+pid_plus/doc/lock_capture.md): *Capture Lock* and *Fire on click* (v2.3.14).

The register table that this file had before (a copy of `lock_in+pid_plus/c/lock.txt`) is now
[FPGA.md](FPGA.md), checked against the RTL.

Screenshots of the web interface are in the hidden folder `.Usage/`, and the figures of the remote control in `.Remote/`.
