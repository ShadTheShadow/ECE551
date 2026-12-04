`timescale 1ns/1ps
module A2D_Intf_tb;
  logic clk=0, rst_n=0, nxt=0;
  wire SS_n,SCLK,MOSI,MISO;
  wire [11:0] lft_ld,rght_ld,steer_pot,batt;
  logic [11:0] expected[0:3];
  integer i,j,frames=0;

  A2D_Intf iDUT(.*);
  ADC128S iADC(.clk(clk),.rst_n(rst_n),.SS_n(SS_n),
    .SCLK(SCLK),.MOSI(MOSI),.MISO(MISO));
  always #10 clk=~clk;
  always @(negedge SS_n) if(rst_n) frames=frames+1;

  initial begin
    for(j=0;j<4;j=j+1) expected[j]=0;
    repeat(4) @(negedge clk);
    rst_n=1;
    for(i=0;i<12;i=i+1) begin
      @(negedge clk); nxt=1;
      @(negedge clk); nxt=0;
      // update marks the cycle in which the selected result is captured.
      // This is an RTL testbench for A2D_Intf, not a flattened-netlist test.
      wait(iDUT.update===1'b1);
      @(posedge clk); #1;
      if(frames!=2*(i+1)) $fatal(1,"Expected two SPI frames per conversion");
      // The supplied ADC model starts at C00 and decrements by 10 hex
      // after each pair of SPI frames; its low bits encode the channel.
      case(i%4)
        0: expected[0]=(12'hC00-i*16)|0;
        1: expected[1]=(12'hC00-i*16)|4;
        2: expected[2]=(12'hC00-i*16)|5;
        3: expected[3]=(12'hC00-i*16)|6;
      endcase
      if({lft_ld,rght_ld,steer_pot,batt} !==
         {expected[0],expected[1],expected[2],expected[3]})
        $fatal(1,"Conversion %0d: got %h,%h,%h,%h; expected %h,%h,%h,%h",
          i,lft_ld,rght_ld,steer_pot,batt,
          expected[0],expected[1],expected[2],expected[3]);
    end
    $display("PASS: A2D interface, 12 conversions, all four channels and retained outputs");
    $stop;
    $finish;
  end
  initial begin #1000000; $fatal(1,"A2D test timeout"); end
endmodule
