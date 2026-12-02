module SegwayMath(
    input signed [11:0] PID_cntrl,
    input [7:0] ss_tmr,
    input [11:0] steer_pot,
    input en_steer,
    input pwr_up,
    output [11:0] lft_spd,
    output [11:0] right_spd,
    output too_fast
);

// Soft-Start Scaling //
logic signed [19:0] ss_x_cntrl;
logic signed [11:0] PID_ss;

// Signed Multiply, divide by 256
assign ss_x_cntrl = PID_cntrl * ($signed({1'b0, ss_tmr}));
assign PID_ss = ss_x_cntrl >>> 8;

// Steering Input //
logic [11:0] steer_pot_sat;
logic signed [11:0] steer_pot_sum;

localparam steer_pot_sat_high =  12'hE00;
localparam steer_pot_sat_low =  12'h200;

assign steer_pot_sat = (&steer_pot[11:9]) ? steer_pot_sat_high :
                       (~(|steer_pot[11:9])) ? steer_pot_sat_low :
                       steer_pot[11:0];

localparam signed steer_pot_sum_const = 12'h7ff;
logic signed [13:0] steer_pot_product;
logic signed [12:0] steer_pot_out;

assign steer_pot_sum = steer_pot_sat - steer_pot_sum_const;

// Product = (3/16) * sum -> (1/16)sum + (2/16)sum
assign steer_pot_product[13:0] = (steer_pot_sum * 3 ) >>> 4;
assign steer_pot_out[12:0] = steer_pot_product[12:0];

logic signed [12:0] lft_torque;
logic signed [12:0] rght_torque;

assign lft_torque = (en_steer) ? {PID_ss[11], PID_ss} + steer_pot_out : {PID_ss[11], PID_ss};
assign rght_torque = (en_steer) ? {PID_ss[11], PID_ss} - steer_pot_out : {PID_ss[11], PID_ss};

// Deadzone Shaping //
localparam MIN_DUTY = 13'h0A8;
localparam LOW_TORQUE_BAND = 7'h2A;
localparam GAIN_MULT = 4'h4;

wire signed [12:0] lft_torque_comp, lft_torque_gained, lft_torque_calc, lft_shaped;
wire signed [12:0] rght_torque_comp, rght_torque_gained, rght_torque_calc, rght_shaped;

// Left side dead zone

assign lft_torque_comp = (lft_torque[12]) ? lft_torque - MIN_DUTY : lft_torque + MIN_DUTY;

assign lft_torque_gained = lft_torque * $signed(GAIN_MULT);

assign lft_torque_calc = ( (lft_torque[12] ? -(lft_torque) : lft_torque) > LOW_TORQUE_BAND ) ?
                         lft_torque_comp : lft_torque_gained;

assign lft_shaped = (pwr_up) ? lft_torque_calc : 13'h0000;

// Right side dead zone

assign rght_torque_comp = (rght_torque[12]) ? rght_torque - MIN_DUTY : rght_torque + MIN_DUTY;

assign rght_torque_gained = rght_torque * $signed(GAIN_MULT);

assign rght_torque_calc = ( (rght_torque[12] ? -(rght_torque) : rght_torque) > LOW_TORQUE_BAND ) ?
                         rght_torque_comp : rght_torque_gained;

assign rght_shaped = (pwr_up) ? rght_torque_calc : 13'h0000;

// Saturation & Over-Speed Detection //
wire signed [11:0] lft_shaped_sat, rght_shaped_sat;

localparam signed TOO_FAST_SPEED = 12'd1536;

localparam spd_sat_pos = {1'b0, {11{1'b1}}};
localparam spd_sat_neg = {1'b1, {11{1'b0}}};

assign lft_shaped_sat = (lft_shaped[12]) ? 
                        ( (&lft_shaped[12:11]) ? lft_shaped[11:0] : spd_sat_neg ) :
                        ( (lft_shaped[11]) ? spd_sat_pos : lft_shaped[11:0] );

assign rght_shaped_sat = (rght_shaped[12]) ? 
                        ( (&rght_shaped[12:11]) ? rght_shaped[11:0] : spd_sat_neg ) :
                        ( (rght_shaped[11]) ? spd_sat_pos : rght_shaped[11:0] );

assign lft_spd = lft_shaped_sat;
assign right_spd = rght_shaped_sat;

assign too_fast = ( lft_shaped_sat > $signed(TOO_FAST_SPEED) ) ||
                  ( rght_shaped_sat > $signed(TOO_FAST_SPEED) );

endmodule