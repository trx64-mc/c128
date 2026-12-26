// T368 S9: the A/V port's scan-out (mono/host/av_rgb.v, PORT 0) with its second picture `alt` (the VDC's newest buffer while the pixel layer shows the VIC's
// capture, format 3). Checked per frame, from the fetch requests and the words that leave the module: which picture is fetched (first address, bytes a row, words a
// row), that all of it is shown (rows, first and last source line) and its colour in the window, the length of every line and where the window starts in it. Cases at 50 and 60 Hz and in the System Modes NTSC, PAL-60 and NTSC-50: 400 and 480 rows; the menu (format 1) over
// `alt`; format 3 without `alt` (nothing is fetched, the port's words are black: the VIC's raster is c128_avout's); a new buffer address in the middle of a frame.
`timescale 1ps/1ps
module tb;
    reg cpu_clk = 0, ui_clk = 0, clk = 0;
    always #5000 cpu_clk = ~cpu_clk;
    always #6667 ui_clk = ~ui_clk;
    integer half = 15860;                   // the clock of the System Mode: PAL 31.528, NTSC 32.726, PAL-60 32.765, NTSC-50 31.585 MHz
    always #(half) clk = ~clk;

    localparam [31:0] FB0 = 32'h01D00000, FB1 = 32'h01E00000, MENU = 32'h03000000;
    reg  [6:0]  r_ctrl = 7'd0;
    reg  [15:0] r_w = 16'd0, r_h = 16'd0, r_stride = 16'd0;
    reg  [31:0] r_front = 32'd0;
    reg         cfg = 1'b0, fr = 1'b0;
    reg  [24:0] alt = 25'd0;
    reg  [1:0]  std = 2'd1, vmode = 2'd0;
    wire        rq, two, pair;
    wire [26:4] rq_a;
    wire [15:0] rq_s;
    wire [7:0]  rq_n;
    reg         done = 1'b0, we_a = 1'b0, we_b = 1'b0;
    reg  [8:0]  wa = 9'd0;
    reg  [127:0] wd = 128'd0;
    wire        x_hs, x_cs, x_de, x_v60;
    wire [23:0] x_rgb;
    av_rgb #(.PORT(0)) dut (.cpu_clk(cpu_clk), .r_mode(2'd1), .r_std(std), .r_col(2'd0), .r_ctrl(r_ctrl), .r_w(r_w), .r_h(r_h), .r_stride(r_stride),
        .r_front(r_front), .r_back(32'd0), .cfg_tgl(cfg), .front_tgl(fr), .back_tgl(1'b0), .alt(alt), .pix_y(9'd0), .vmode(vmode),
        .a_rq_tgl(rq), .a_rq_addr(rq_a), .a_rq_stride(rq_s), .a_rq_n(rq_n), .a_rq_two(two), .a_rq_pair(pair), .a_done_tgl(done), .ui_clk(ui_clk),
        .a_we_a(we_a), .a_we_b(we_b), .a_wa(wa), .a_wd(wd), .clk(clk), .r_o(), .g_o(), .b_o(), .syn_n(), .fb(),
        .x_hs(x_hs), .x_cs(x_cs), .x_de(x_de), .x_v60(x_v60), .x_rgb(x_rgb));

    // the fetcher: every word of the menu is green, every word below it (the VDC's buffers) red
    reg [2:0] s_rq = 3'd0;
    integer w, l;
    always @(posedge ui_clk) s_rq <= {s_rq[1:0], rq};
    initial forever begin
        @(posedge ui_clk);
        if (s_rq[2] != s_rq[1]) begin
            for (l = 0; l < (two ? 2 : 1); l = l + 1)
                for (w = 0; w < rq_n; w = w + 1) begin
                    we_a <= l == 0; we_b <= l == 1; wa <= {pair, w[7:0]};
                    wd <= {8{({rq_a, 4'd0} >= MENU[26:0]) ? 16'h07E0 : 16'hF800}};
                    @(posedge ui_clk);
                end
            we_a <= 1'b0; we_b <= 1'b0; done <= ~done;
        end
    end

    // one frame, from the line the settings are taken in (3) to the next
    integer nrq = 0, nde = 0, nbad = 0, nwrong = 0, red = 0;
    reg [26:0] first = 0, last = 0;
    reg [23:0] colour = 24'd0;
    reg rq_d = 1'b0;
    // clocks from one hsync to the next, and from the hsync to the window
    integer len = 2016, start = 418, cnt = 0, nline = 0;
    reg hs_q = 1'b0, de_q = 1'b0;
    always @(posedge clk) begin
        hs_q <= x_hs; de_q <= x_de; cnt = cnt + 1;
        if (x_hs && !hs_q) begin if (cnt != len) nline = nline + 1; cnt = 0; end
        if (x_de && !de_q && cnt != start) nline = nline + 1;
    end
    always @(posedge clk) begin
        rq_d <= rq;
        if (rq != rq_d) begin
            if (nrq == 0) first = {rq_a, 4'd0};
            else if ({rq_a, 4'd0} != last + 2 * rq_s && {rq_a, 4'd0} != last + 3 * rq_s) nwrong = nwrong + 1;
            last = {rq_a, 4'd0}; nrq = nrq + 1;
        end
        if (x_de) begin nde = nde + 1; if (x_rgb != colour) nbad = nbad + 1; end
    end
    task frame_start; begin
        @(posedge clk); while (!(dut.ly == 9'd4 && dut.hc == 12'd0)) @(posedge clk);
    end endtask
    // `rows` shown rows of the source at `base`: `h` lines of `st` bytes, `n` words fetched a line
    task check(input [8*40-1:0] name, input integer rows, input [31:0] base, input integer h, input integer st, input integer n, input [23:0] rgb, input integer flip);
        integer ok;
        begin
            frame_start;                                            // the frame that is running may still have the settings of before
            frame_start; nrq = 0; nde = 0; nbad = 0; nwrong = 0; nline = 0; colour = rgb;
            if (flip) begin repeat (400000) @(posedge clk); alt[22:0] <= FB1[26:4]; end
            frame_start;
            ok = nrq == rows && nde == rows * 1440 && nbad == 0 && nline == 0;
            if (rows != 0) ok = ok && nwrong == 0 && first == base[26:0] && rq_s == st && rq_n == n && last + st <= base[26:0] + (h - 1) * st && last + st >= base[26:0] + (h - 3) * st;
            if (!ok) red = red + 1;
            $display("%0s %0s: %0d rows, first %08x, last line %0d of %0d, %0d bytes a row, %0d words, %0d samples, %0d of another colour, %0d wrong steps, %0d lines not %0d clocks with the window at %0d", ok ? "ok  " : "FAIL", name,
                     nrq, {5'd0, first}, (last - base[26:0]) / st + 1, h - 1, rq_s, rq_n, nde, nbad, nwrong, nline, len, start);
        end
    endtask
    task mode(input [1:0] vm, input [1:0] st, input integer hp, input integer l, input integer w0); begin
        @(posedge clk); vmode <= vm; std <= st; half = hp; len = l; start = w0;
    end endtask
    task layer(input [2:0] fmt, input [15:0] w_, input [15:0] h_, input [15:0] st, input [31:0] front); begin
        @(posedge cpu_clk); r_ctrl <= {3'd0, fmt, 1'b1}; r_w <= w_; r_h <= h_; r_stride <= st; r_front <= front;
        repeat (4) @(posedge cpu_clk); cfg <= ~cfg; fr <= ~fr;
    end endtask
    initial begin
        layer(3'd3, 16'd400, 16'd270, 16'd208, 32'h05050000);
        check("format 3, no other picture, 50 Hz", 0, 0, 1, 1, 0, 24'd0, 0);
        alt = {1'b1, 1'b0, FB0[26:4]};
        check("VDC 400 rows, 50 Hz", 200, FB0, 400, 1280, 80, 24'hFF0000, 0);
        check("a new buffer in the middle of the frame", 200, FB0, 400, 1280, 80, 24'hFF0000, 1);
        check("the new buffer in the next frame", 200, FB1, 400, 1280, 80, 24'hFF0000, 0);
        alt = {1'b1, 1'b1, FB0[26:4]};
        check("VDC 480 rows, 50 Hz", 240, FB0, 480, 1280, 80, 24'hFF0000, 0);
        layer(3'd1, 16'd960, 16'd540, 16'd1920, MENU);
        check("the menu over it, 50 Hz", 270, MENU, 540, 1920, 120, 24'h00FF00, 0);
        mode(2'd0, 2'd2, 15860, 2004, 418);                          // 60 Hz on the PAL clock
        check("the menu over it, 60 Hz", 224, MENU, 540, 1920, 120, 24'h00FF00, 0);
        layer(3'd3, 16'd400, 16'd240, 16'd208, 32'h05050000);
        check("VDC 480 rows, 60 Hz", 224, FB0, 480, 1280, 80, 24'hFF0000, 0);
        alt = {1'b1, 1'b0, FB0[26:4]};
        check("VDC 400 rows, 60 Hz", 200, FB0, 400, 1280, 80, 24'hFF0000, 0);
        alt[24] = 1'b0;
        check("format 3, no other picture, 60 Hz", 0, 0, 1, 1, 0, 24'd0, 0);
        mode(2'd1, 2'd2, 15278, 2080, 461);                          // NTSC
        check("NTSC, no other picture", 0, 0, 1, 1, 0, 24'd0, 0);
        alt = {1'b1, 1'b0, FB1[26:4]};
        check("NTSC, VDC 400 rows", 200, FB1, 400, 1280, 80, 24'hFF0000, 0);
        alt[23] = 1'b1;
        check("NTSC, VDC 480 rows", 224, FB1, 480, 1280, 80, 24'hFF0000, 0);
        mode(2'd2, 2'd2, 15260, 2080, 463);                          // PAL-60
        check("PAL-60, VDC 480 rows", 224, FB1, 480, 1280, 80, 24'hFF0000, 0);
        alt[23] = 1'b0;
        check("PAL-60, VDC 400 rows", 200, FB1, 400, 1280, 80, 24'hFF0000, 0);
        mode(2'd3, 2'd1, 15830, 2016, 420);                          // NTSC-50
        check("NTSC-50, VDC 400 rows", 200, FB1, 400, 1280, 80, 24'hFF0000, 0);
        layer(3'd1, 16'd960, 16'd540, 16'd1920, MENU);
        mode(2'd1, 2'd2, 15278, 2080, 461);
        check("NTSC, the menu over it", 224, MENU, 540, 1920, 120, 24'h00FF00, 0);
        if (red == 0) $display("PASS tb_c128_avalt"); else $display("FAIL tb_c128_avalt: %0d cases", red);
        $finish;
    end
    initial begin #(64'd3000000000000); $display("FAIL tb_c128_avalt: timeout"); $finish; end
endmodule
