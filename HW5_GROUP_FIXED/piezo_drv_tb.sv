`timescale 1ns/1ps
module piezo_drv_tb;
  logic clk=0,rst_n=0,batt_low=0,too_fast=0,en_steer=0;
  wire piezo,piezo_n;
  integer checks=0;
  localparam integer EIGHTH=131072, SIXTEENTH=65536;
  localparam integer DOTTED=196608, HALF=262144, REPEAT_WAIT=2343750;
  piezo_drv #(.FAST_SIM(1)) iDUT(.*);
  always #10 clk=~clk;

  task automatic reset_dut;
    @(negedge clk);
    rst_n=0; batt_low=0; too_fast=0; en_steer=0;
    repeat(3) @(negedge clk);
    rst_n=1;
    repeat(2) @(negedge clk);
    if(piezo!==0 || piezo_n!==1 || iDUT.curr_note_freq!==0)
      $fatal(1,"Expected silence after reset");
  endtask

  task automatic check_note(input integer state_number,frequency,duration);
    if(iDUT.state!==state_number[3:0] ||
       iDUT.curr_note_freq!==frequency[17:0] ||
       iDUT.note_dur_tmr!==duration[24:0])
      $fatal(1,"Expected state/frequency/duration %0d/%0d/%0d, got %0d/%0d/%0d",
        state_number,frequency,duration,iDUT.state,
        iDUT.curr_note_freq,iDUT.note_dur_tmr);
    checks=checks+1;
  endtask

  task automatic next_note;
    wait(iDUT.note_dur_tmr==0);
    @(posedge clk);
    @(negedge clk);
  endtask

  initial begin
    reset_dut();
    repeat(20) @(negedge clk);
    if(piezo!==0 || piezo_n!==1) $fatal(1,"Idle must be silent");

    en_steer=1; @(negedge clk);
    check_note(2,1568,EIGHTH);
    next_note(); check_note(3,2093,EIGHTH);
    next_note(); check_note(4,2637,EIGHTH);
    next_note(); check_note(5,3136,DOTTED);
    next_note(); check_note(6,2637,SIXTEENTH);
    next_note(); check_note(7,3136,HALF);
    next_note();
    if(iDUT.state!==1 || iDUT.tmr_3sec!==REPEAT_WAIT)
      $fatal(1,"Wrong repeat wait after normal tune");
    wait(iDUT.tmr_3sec==0);
    @(posedge clk);
    @(negedge clk); check_note(2,1568,EIGHTH);
    $display("PASS: normal six-note sequence, durations and repeat wait");

    reset_dut(); batt_low=1; @(negedge clk);
    check_note(2,3136,HALF);
    next_note(); check_note(3,2637,SIXTEENTH);
    next_note(); check_note(4,3136,DOTTED);
    next_note(); check_note(5,2637,EIGHTH);
    next_note(); check_note(6,2093,EIGHTH);
    next_note(); check_note(7,1568,EIGHTH);
    next_note();
    if(iDUT.state!==1) $fatal(1,"Battery warning should enter repeat wait");
    $display("PASS: backwards sequence and reversed durations with en_steer=0");

    too_fast=1; @(negedge clk); check_note(2,1568,EIGHTH);
    en_steer=1;
    repeat(2) begin
      next_note(); check_note(3,2093,EIGHTH);
      next_note(); check_note(4,2637,EIGHTH);
      next_note(); check_note(2,1568,EIGHTH);
    end
    $display("PASS: immediate overspeed from wait and continuous priority over battery/steering");

    reset_dut(); en_steer=1; @(negedge clk);
    next_note(); next_note(); next_note(); check_note(5,3136,DOTTED);
    too_fast=1; @(negedge clk); check_note(2,1568,EIGHTH);
    $display("PASS: overspeed interrupts NOTE4 immediately");

    // Assert reset away from a rising edge to check asynchronous reset.
    #3; rst_n=0; #1;
    if(iDUT.state!==0 || iDUT.curr_note_freq!==0 || piezo!==0)
      $fatal(1,"Asynchronous reset failed");
    $display("ALL PIEZO TESTS PASSED (%0d note checks)",checks);
    $stop;
    $finish;
  end
  always @(negedge clk)
    if(rst_n && piezo_n!==~piezo) $fatal(1,"Piezo outputs are not complementary");
  initial begin #180000000; $fatal(1,"Piezo test timeout"); end
endmodule
