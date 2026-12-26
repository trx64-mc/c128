// T368 S9: the block of layer2_c128.v that makes VDC_AV_O = {show, 480 rows, DDR2 address 26:4} (run_avword.sh cuts it out): the address of buffers 0, 1 and 2, the valid
// bit (AV_VDC and a complete picture), the 480 bit, and AV_VDC (cpu_clk) through two flops into sys_clk.
`timescale 1ns/1ps
module tb;
    reg sys_clk = 0;
    always #15.86 sys_clk = ~sys_clk;
    reg         en = 0, ftgl = 0;
    reg  [7:0]  latest = 0;
    reg  [31:0] base = 32'h01D00000, stride = 32'h00100000;
    wire [24:0] q;
    avword dut (.sys_clk(sys_clk), .rg_av_vdc(en), .pw_latest(latest), .pw_ftgl(ftgl), .rg_fb_base(base), .rg_fb_stride(stride), .VDC_AV_O(q));
    integer red = 0;
    task expect_word(input [8*40-1:0] name, input show, input tall, input [31:0] addr);
        begin
            if (q !== {show, tall, addr[26:4]}) red = red + 1;
            $display("%0s %0s: show %b, 480 rows %b, address %08x", q === {show, tall, addr[26:4]} ? "ok  " : "FAIL", name, q[24], q[23], {5'd0, q[22:0], 4'd0});
        end
    endtask
    task clocks(input integer n); begin repeat (n) @(posedge sys_clk); #1; end endtask
    // the writer reports a picture: the word and the toggle in one clock
    task picture(input tall, input [1:0] b); begin @(negedge sys_clk); latest = {1'b1, 4'd0, tall, b}; ftgl = ~ftgl; clocks(1); end endtask
    integer i, moved;
    initial begin
        clocks(4);
        expect_word("off, no picture yet", 0, 0, 32'h01D00000);
        @(negedge sys_clk); en = 1; clocks(4);
        expect_word("on, no picture yet", 0, 0, 32'h01D00000);
        picture(0, 2'd0); expect_word("buffer 0", 1, 0, 32'h01D00000);
        picture(0, 2'd1); expect_word("buffer 1", 1, 0, 32'h01E00000);
        picture(0, 2'd2); expect_word("buffer 2", 1, 0, 32'h01F00000);
        @(negedge sys_clk); base = 32'h02345670; stride = 32'h00096000; clocks(1);
        expect_word("buffer 2, another base and stride", 1, 0, 32'h02471670);
        picture(0, 2'd1); expect_word("buffer 1, another base and stride", 1, 0, 32'h023DB670);
        base = 32'h01D00000; stride = 32'h00100000;
        picture(1, 2'd0); expect_word("480 rows, buffer 0", 1, 1, 32'h01D00000);
        picture(1, 2'd2); expect_word("480 rows, buffer 2", 1, 1, 32'h01F00000);
        // AV_VDC: two flops and the word's register
        @(negedge sys_clk); en = 0; clocks(2);
        expect_word("switched off, 2 clocks", 1, 1, 32'h01F00000);
        clocks(1); expect_word("switched off, 3 clocks", 0, 1, 32'h01F00000);
        @(negedge sys_clk); en = 1; clocks(2);
        expect_word("switched on, 2 clocks", 0, 1, 32'h01F00000);
        clocks(1); expect_word("switched on, 3 clocks", 1, 1, 32'h01F00000);
        // the 480 bit is held for 50 pictures
        moved = 0;
        for (i = 0; i < 200; i = i + 1) begin picture(i % 2 == 0, i % 3); clocks(20); if (!q[23]) moved = moved + 1; end
        if (moved != 0) red = red + 1;
        $display("%0s 200 and 240 lines in turn: %0d of 200 pictures without the 480 bit", moved == 0 ? "ok  " : "FAIL", moved);
        picture(1, 2'd0); clocks(20);
        for (i = 0; i < 49; i = i + 1) begin picture(0, 2'd1); clocks(20); end
        expect_word("49 pictures of 200 lines", 1, 1, 32'h01E00000);
        picture(0, 2'd2); clocks(20);
        expect_word("the 50th: 400 rows", 1, 0, 32'h01F00000);
        clocks(5000); picture(0, 2'd0);
        expect_word("and it stays", 1, 0, 32'h01D00000);
        if (red == 0) $display("PASS tb_avword"); else $display("FAIL tb_avword: %0d cases", red);
        $finish;
    end
endmodule
