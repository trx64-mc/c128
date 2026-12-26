#!/bin/sh
# T368 S2: the digi level of the C128's SIDs (tb_digi.sv). Run from the repository root (Verilator).
set -e
root=$(pwd)
out=${TMPDIR:-/tmp}/c128_digi
rm -rf "$out"; mkdir -p "$out/run"
ic=$root/vendor/icepi
g=$ic/c64_redip_sid/reDIP-SID/gateware
ln -sf $g/*.mem "$out/run/"
verilator --binary --timing -j 2 -O1 --x-assign 0 --x-initial 0 -Wno-fatal -Wno-lint -Wno-style -Wno-WIDTH -Wno-TIMESCALEMOD \
  --top-module tb_digi -I$g --Mdir "$out/obj" -o tb_digi \
  $g/sid_pkg.sv $(ls $g/sid_*.sv | grep -v sid_pkg.sv) \
  $root/cores/c128/sid_api_c128.sv $ic/c64_redip_sid/sid_multi.sv $ic/c64_redip_sid/muladd.sv $ic/c64_redip_sid/dc_blocker.v \
  $ic/cdc/cdc_sync.v $ic/cdc/cdc_handshake.v $root/cores/c128/c64_redip_sid_pot_c128.v \
  $root/cores/c128/sim/tb_digi.sv > "$out/verilator.log" 2>&1 || { tail -40 "$out/verilator.log"; echo "FAIL build"; exit 1; }
(cd "$out/run" && "$out/obj/tb_digi") | tee "$out/log" | grep -E "^(FAIL|PASS|INFO|ok)" || true
grep -q "^PASS tb_digi" "$out/log" || { echo "bench failed"; exit 1; }
echo "PASS run_digi"
