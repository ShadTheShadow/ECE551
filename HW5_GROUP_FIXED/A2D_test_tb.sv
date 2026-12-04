`timescale 1ns/1ps
module A2D_test_tb;
  logic clk=0,RST_n=0,SEL=1;
  wire MISO,SS_n,SCLK,MOSI;
  wire [7:0] LED;
  integer pulses=0,frames=0;
  logic previous_full=0;
  A2D_test iDUT(.*);
  ADC128S iADC(.clk(clk),.rst_n(iDUT.rst_n),.SS_n(SS_n),
    .SCLK(SCLK),.MOSI(MOSI),.MISO(MISO));
  always #10 clk=~clk;
  always @(negedge SS_n) if(RST_n) frames=frames+1;
  always @(posedge clk) begin
    #1;
    if(iDUT.rst_n) begin
      if(iDUT.full && previous_full) $fatal(1,"Trigger lasted longer than one clock");
      if(iDUT.full) pulses=pulses+1;
      previous_full=iDUT.full;
    end else previous_full=0;
  end
  initial begin
    repeat(5) @(negedge clk); RST_n=1;
    repeat(1052000) @(negedge clk);
    if(pulses!=2 || frames!=4) $fatal(1,"Expected two pulses/four SPI frames, got %0d/%0d",pulses,frames);
    if(iDUT.lft_ld!==12'hC00 || iDUT.rght_ld!==12'hBF4)
      $fatal(1,"Board wrapper captured wrong ADC values");
    $display("PASS: board wrapper, two timer periods, one-clock triggers and ADC results");
    $stop;
    $finish;
  end
endmodule
