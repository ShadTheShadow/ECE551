`timescale 1ns/1ps

module balance_cntrl(
    input clk,
    input rst_n,
    input vld,
    input [15:0] ptch,
    input [15:0] ptch_rt,
    input pwr_up,
    input rider_off,
    input [11:0] steer_pot,
    input en_steer,

    output signed [11:0] lft_spd,
    output signed [11:0] rght_spd,
    output too_fast
);

parameter fast_sim = 0;

// PID Produced Signals //
wire [11:0] PID_cntrl;
wire [7:0] ss_tmr;

PID #(.fast_sim(fast_sim)) pid(
    .clk(clk),
    .rst_n(rst_n),
    .vld(vld),
    .pwr_up(pwr_up),
    .rider_off(rider_off),
    .ptch(ptch),
    .ptch_rt(ptch_rt),

    .PID_cntrl(PID_cntrl),
    .ss_tmr(ss_tmr)
);

SegwayMath math(
    .PID_cntrl(PID_cntrl),
    .ss_tmr(ss_tmr),
    .steer_pot(steer_pot),
    .en_steer(en_steer),
    .pwr_up(pwr_up),

    .lft_spd(lft_spd),
    .right_spd(rght_spd),
    .too_fast(too_fast)
);

endmodule