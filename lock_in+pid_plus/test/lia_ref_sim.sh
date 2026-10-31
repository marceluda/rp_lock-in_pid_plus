#!/bin/bash
# lock_in+pid_plus v0.9.0: simulates the DDS reference of the lock-in (lock/lia_ref.v) inside
# fpga/prj/v0.94/rtl/lock.v with test/lia_ref_tb.sv in Vivado 2020.1 xsim.
# Usage: test/lia_ref_sim.sh [work_dir]   (default: a temporary directory, removed at the end)
# mult_dsp_14.v instantiates DSP48E1: elaborated with the unisims_ver library and glbl.
# Exit status 0 if the testbench prints "TB RESULT: PASS".
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
PRJ="$HERE/../fpga/prj/v0.94/rtl"
TB="$HERE/lia_ref_tb.sv"
VIVADO_SETTINGS="${VIVADO_SETTINGS:-/tools/Xilinx/Vivado/2020.1/settings64.sh}"
WORK="${1:-$(mktemp -d)}"
mkdir -p "$WORK"
# lock/abs_val.v is not used by lock.v (and has a trailing comma that xvlog rejects): not compiled
env -i HOME="$HOME" PATH=/usr/local/bin:/usr/bin:/bin LANG=C LC_ALL=C bash -c "
  . '$VIVADO_SETTINGS' > /dev/null &&
  cd '$WORK' &&
  xvlog '$PRJ/lock.v' \$(ls '$PRJ'/lock/*.v | grep -v '/abs_val.v\$') &&
  xvlog -sv '$TB' &&
  xvlog \$XILINX_VIVADO/data/verilog/src/glbl.v &&
  xelab -debug typical --timescale 1ns/1ps -L unisims_ver lia_ref_tb glbl -s lia_ref_tb_sim &&
  xsim lia_ref_tb_sim -R
" 2>&1 | tee "$WORK/lia_ref_sim.log"
RC=1
grep -q "TB RESULT: PASS" "$WORK/lia_ref_sim.log" && RC=0
[ -z "$1" ] && rm -rf "$WORK"
exit $RC
