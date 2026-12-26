#!/bin/sh
# T368 S9: the VDC's picture on the A/V port while HDMI shows the VIC (tb_c128_avalt.v on mono/host/av_rgb.v). Run from the repository root (iverilog).
set -e
out=${TMPDIR:-/tmp}/c128_avalt
mkdir -p "$out"
iverilog -g2012 -o "$out/tb" -s tb cores/c128/sim/tb_c128_avalt.v cores/c128/mono/host/av_rgb.v cores/common/av_port.v
vvp -n "$out/tb" | tee "$out/log" | grep -E "^(ok|FAIL|PASS)"
grep -q "^PASS tb_c128_avalt" "$out/log" || { echo "bench failed"; exit 1; }
echo "PASS run_avalt"
