#!/bin/sh
# T368 S9: the word layer 2 gives the A/V port's scan-out (VDC_AV_O). layer2_c128.v is the whole core, so the block that makes the word is cut out of it (from its
# synchroniser's declaration to the end of its always block) and put into a module with the same names (tb_avword.v). Run from the repository root (iverilog).
set -e
out=${TMPDIR:-/tmp}/c128_avword
mkdir -p "$out"
awk '/ASYNC_REG.*avv_s/ { on = 1 } on { print } on && /^    end/ { done = 1; exit } END { exit !done }' cores/c128/layer2_c128.v > "$out/block.v" \
    || { echo "bench failed: the block is not in layer2_c128.v"; exit 1; }
{
    echo '`timescale 1ns / 1ps'
    echo 'module avword (input wire sys_clk, input wire rg_av_vdc, input wire [7:0] pw_latest, input wire pw_ftgl, input wire [31:0] rg_fb_base,'
    echo '               input wire [31:0] rg_fb_stride, output wire [24:0] VDC_AV_O);'
    cat "$out/block.v"
    echo 'endmodule'
} > "$out/avword.v"
iverilog -g2012 -o "$out/tb" -s tb cores/c128/sim/tb_avword.v "$out/avword.v"
vvp -n "$out/tb" | tee "$out/log" | grep -E "^(ok|FAIL|PASS)"
grep -q "^PASS tb_avword" "$out/log" || { echo "bench failed"; exit 1; }
echo "PASS run_avword"
