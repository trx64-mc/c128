// T368 S2: the digi level of each SID of the reDIP block, on the C128's slice (c64_redip_sid_pot_c128 with sid_api_c128 and the engine). No voice plays; $D418 goes from
// volume 0 to 15 and the step of the SID's output word is taken 100 machine cycles later: what a program that plays samples through $D418 is heard by.
//   8580: Auto = Off, Low / Medium / High lie a quarter, a half and all of High's step above it; 6581: Auto = High; one SID's level leaves the other's step alone.
`timescale 1ns/1ps
module tb_digi;
  localparam CPC = 32;
  reg clk = 0; always #5 clk = ~clk;
  reg tmds = 0; always #7 tmds = ~tmds;
  reg reset = 1;
  integer cc = 0;
  reg phi = 1, strobe = 0;
  always @(posedge clk) begin
    cc <= (cc == CPC-1) ? 0 : cc + 1;
    phi <= (cc < CPC/2 - 1 || cc == CPC-1);
    strobe <= (cc == CPC/2 - 2);
  end
  reg cen = 1, we = 0; reg [8:0] addr = 0; reg [7:0] din = 0;
  reg [1:0] m = 2'b00;                           // {SID 2, SID 1}: 1 = 8580
  reg [2:0] d1 = 3'b100, d2 = 3'b100;
  c64_redip_sid_pot_c128 sid0 (.clk(clk), .reset(reset), .clk_phi(phi), .phi2_n(strobe), .clk_sample(tmds), .reset_sample(reset),
    .cen(cen), .we(we), .addr(addr), .din(din), .dout(), .audio_sample_en(1'b0), .audio_sample_word_0(), .audio_sample_word_1(),
    .sid_model(m[0]), .sid2_model(m[1]), .sid1_digi(d1), .sid2_digi(d2), .sid_dual(1'b1), .sid_pan(1'b0), .sid_auto_mono(1'b0),
    .fc1_base(9'd245), .fc1_offset(-11'sd780), .fc2_base(9'd245), .fc2_offset(-11'sd780), .pot_x(1'b0), .pot_y(1'b0), .pot_dis());

  task cycles(input integer n); integer k; begin for (k = 0; k < n; k = k + 1) @(posedge strobe); end endtask
  task wr(input [8:0] a, input [7:0] d);
    begin
      @(posedge clk); while (cc != 4) @(posedge clk);
      cen <= 0; we <= 1; addr <= a; din <= d;
      @(posedge strobe); @(posedge clk); @(posedge clk); cen <= 1; we <= 0;
    end
  endtask
  integer s1, s2, a1, a2;
  task steps;                                    // s1, s2: the steps of SID 1 and SID 2
    begin
      wr(9'h018, 8'h00); wr(9'h038, 8'h00); cycles(20000);
      a1 = $signed(sid0.wave_0); a2 = $signed(sid0.wave_1);
      wr(9'h018, 8'h0F); wr(9'h038, 8'h0F); cycles(100);
      s1 = $signed(sid0.wave_0) - a1; s2 = $signed(sid0.wave_1) - a2;
      $display("INFO models %b, digi {%b %b}: step SID 1 %0d, SID 2 %0d", m, d2, d1, s1, s2);
    end
  endtask
  integer fails = 0;
  task near(input [8*44-1:0] name, input integer got, input integer want, input integer tol);
    begin
      if (got - want <= tol && want - got <= tol) $display("ok   %0s: %0d (%0d)", name, got, want);
      else begin $display("FAIL %0s: %0d, expected %0d +- %0d", name, got, want, tol); fails = fails + 1; end
    end
  endtask
  integer off, au, lo, me, hi, tol, x1, x2;
  initial begin
    repeat (40) @(posedge clk); reset = 0; cycles(2000);
    m = 2'b11;
    d1 = 3'b100; d2 = 3'b000; steps; au = s1; off = s2;
    d1 = 3'b000; d2 = 3'b100; steps; x1 = s1; x2 = s2;
    d1 = 3'b001; d2 = 3'b010; steps; lo = s1 - x1; me = s2 - x2;
    d1 = 3'b011; d2 = 3'b011; steps; hi = s1 - x1;
    tol = (hi < 0 ? -hi : hi) / 30;
    if (tol < 100) begin $display("FAIL the step of High is %0d: not audible", hi); fails = fails + 1; end
    near("8580 SID 1 Auto = Off", au, x1, tol);
    near("8580 SID 2 Auto = Off", off, x2, tol);
    near("8580 Auto, no step against High", au, 0, tol);
    near("8580 Low = 1/4 of High", lo * 4, hi, tol * 2);
    near("8580 Medium = 1/2 of High", me * 2, hi, tol * 2);
    near("8580 High, SID 2 = SID 1", s2 - x2, hi, tol);
    d1 = 3'b010; d2 = 3'b001; steps;             // the other way round: each level reaches its own SID
    near("8580 SID 1 Medium", (s1 - x1) * 2, hi, tol * 2);
    near("8580 SID 2 Low", (s2 - x2) * 4, hi, tol * 2);
    m = 2'b00;
    d1 = 3'b100; d2 = 3'b011; steps;
    near("6581 Auto = High", s1, s2, tol);
    x1 = s1; d1 = 3'b000; steps;
    near("6581 SID 2 is not moved by SID 1's level", s2, x1, tol);
    if (s1 - x1 <= tol && x1 - s1 <= tol) begin $display("FAIL 6581 Off has the step of Auto"); fails = fails + 1; end
    else $display("ok   6581 Off is another step than Auto: %0d against %0d", s1, x1);
    if (fails == 0) $display("PASS tb_digi"); else $display("FAIL tb_digi: %0d checks", fails);
    $finish;
  end
  initial begin #2000000000; $display("FAIL tb_digi: timeout"); $finish; end
endmodule
