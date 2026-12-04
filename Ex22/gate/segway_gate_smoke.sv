`timescale 1ns/1ps
module segway_gate_smoke;
  reg clk = 0, RST_n = 1;
  wire INERT_SS_n, INERT_SCLK, INERT_MOSI, A2D_SS_n, piezo, piezo_n;
  reg [15:0] command = 0;
  integer bits = 0;
  always #10 clk = ~clk;
  Segway dut (
    .clk(clk), .RST_n(RST_n), .RX(1'b1),
    .INERT_MISO(1'b0), .INERT_INT(1'b0), .A2D_MISO(1'b0),
    .OVR_I_lft(1'b0), .OVR_I_rght(1'b0),
    .INERT_SS_n(INERT_SS_n), .INERT_SCLK(INERT_SCLK),
    .INERT_MOSI(INERT_MOSI), .A2D_SS_n(A2D_SS_n),
    .piezo(piezo), .piezo_n(piezo_n)
  );
  always @(posedge INERT_SCLK)
    if (INERT_SS_n === 1'b0) begin
      command = {command[14:0], INERT_MOSI};
      bits = bits + 1;
    end
  initial begin
    #1 RST_n = 0;
    repeat (10) @(negedge clk);
    if ({INERT_SS_n, A2D_SS_n, piezo, piezo_n} !== 4'b1101)
      $fatal(1, "Unexpected reset outputs");
    RST_n = 1;
    wait (INERT_SS_n === 1'b0);
    wait (INERT_SS_n === 1'b1);
    if (bits != 16 || command !== 16'h0D02)
      $fatal(1, "First SPI frame: bits=%0d command=%h", bits, command);
    $display("PASS: reset outputs and first inertial SPI command 0D02");
    $finish;
  end
  initial begin
    #1500000;
    $fatal(1, "Timed out waiting for the first inertial SPI frame");
  end
endmodule
