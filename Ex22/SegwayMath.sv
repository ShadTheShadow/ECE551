/*
Implementation of math used to compute the desired speed of left and right motors of a segway
*/
module SegwayMath(
    clk,
    rst_n,
    PID_cntrl,
    ss_tmr,
    steer_pot,
    en_steer,
    pwr_up,
    lft_spd,
    rght_spd,
    too_fast
);

input clk;
input rst_n;

// Scaling with soft start

input signed [11:0] PID_cntrl; // To be scaled by ss_tmr
input [7:0] ss_tmr;
logic signed [11:0] PID_ss; // Multiplied output is signed

logic signed [19:0] PID_cntrl_scaled; // 20 bit output as per block diagram
// Zero extend, cast to signed for multiplication
assign PID_cntrl_scaled = PID_cntrl * $signed({1'b0, ss_tmr}); 
assign PID_ss = PID_cntrl_scaled >>> 8; // Divide by 256 (2^8) -> Shift right 8 bits

// Steering input

input [11:0] steer_pot;

// Clip steer_pot to 0x200 to 0xE00
logic [11:0] steer_pot_clipped;
assign steer_pot_clipped = (steer_pot < 12'h200) ? 12'h200 : 
                            (steer_pot > 12'hE00) ? 12'hE00 :
                            steer_pot;

// Subtract 12'h7ff to convert to a signed number
logic signed [12:0] steer_pot_signed;
assign steer_pot_signed = $signed({1'b0, steer_pot_clipped}) - $signed({1'b0, 12'h7ff});

// Multiply by 3/16 to form 13-bit sign extended steering term
// 13-bit range (-2047, 2048) multiplied by 3 -> (-6141, 6144)
logic signed [14:0] steering_term_mult;
assign steering_term_mult = (steer_pot_signed << 1) + steer_pot_signed; // * 3
// Shift by 4 to get 1/16th of value
// 10-bit range covers 2^9 (9 bits with 1 bit sign), but scale to 13-bit for steering
logic signed [12:0] steering_term_div, steering_term_div_pipeline; 
assign steering_term_div = steering_term_mult >>> 4; 

// Sign extend PID_ss to 13-bits
logic signed [12:0] PID_ss_sext, PID_ss_sext_pipeline;
assign PID_ss_sext =  {PID_ss[11], PID_ss};

// Mult/Div, PID_ss Pipeline //
always_ff @(posedge clk) begin

    if (!rst_n) begin

        steering_term_div_pipeline <= 0;
        PID_ss_sext_pipeline <= 0;

    end else begin

        steering_term_div_pipeline <= steering_term_div;
        PID_ss_sext_pipeline <= PID_ss_sext;

    end

end

// Add/subtract steering term conditonally
logic signed [12:0] lft_torque_pipeline, lft_torque;
logic signed [12:0] rght_torque_pipeline, rght_torque;
input en_steer;

assign lft_torque = en_steer ? (PID_ss_sext_pipeline + steering_term_div_pipeline) : PID_ss_sext_pipeline;
assign rght_torque = en_steer ? (PID_ss_sext_pipeline - steering_term_div_pipeline) : PID_ss_sext_pipeline;

// Torque Pipeline //

always_ff @(posedge clk) begin

    if (!rst_n) begin

        lft_torque_pipeline <= 0;
        rght_torque_pipeline <= 0;

    end else begin

        lft_torque_pipeline <= lft_torque;
        rght_torque_pipeline <= rght_torque;

    end

end

// Deadzone Shaping 

localparam MIN_DUTY = 13'h0A8;
localparam LOW_TORQUE_BAND = 7'h2A;
localparam GAIN_MULT = 4'h4;
input pwr_up;

// LEFT
logic signed [12:0] lft_torque_comp;
// If lft_torque_pipeline is negative (MSB set) then the compensated torque is:
// lft_torque_pipeline - MIN_DUTY, otherwise it is lft_torque_pipeline + MIN_DUTY
assign lft_torque_comp = (lft_torque_pipeline[12] == 1'b1) ? (lft_torque_pipeline - MIN_DUTY)
                            : (lft_torque_pipeline + MIN_DUTY);

logic signed [12:0] lft_torque_abs;
logic signed [12:0] lft_torque_shaped;
// If the abs(lft_torque_pipeline) < LOW_TORQUE_BAND (i.e., we are inside the deadzone), we need to use
// lft_torque_pipeline*$signed(GAIN_MULT) to form the shaped torque
assign lft_torque_abs = lft_torque_pipeline[12] ? -lft_torque_pipeline : lft_torque_pipeline;
assign lft_torque_shaped = lft_torque_abs < LOW_TORQUE_BAND 
                            ? (lft_torque_pipeline * $signed(GAIN_MULT)) : lft_torque_comp;

logic signed [12:0] lft_shaped;
// If segway not powered up, we set the shaped torque to zero
assign lft_shaped = ~pwr_up ? 13'h0000 : lft_torque_shaped;

// RIGHT
logic signed [12:0] rght_torque_comp;
// If rght_torque_pipeline is negative (MSB set) then the compensated torque is:
// rght_torque_pipeline - MIN_DUTY, otherwise it is rght_torque_pipeline + MIN_DUTY
assign rght_torque_comp = (rght_torque_pipeline[12] == 1'b1) ? (rght_torque_pipeline - MIN_DUTY)
                            : (rght_torque_pipeline + MIN_DUTY);

logic signed [12:0] rght_torque_abs;
logic signed [12:0] rght_torque_shaped;
// If the abs(rght_torque_pipeline) < LOW_TORQUE_BAND (i.e., we are inside the deadzone), we need to use
// rght_torque_pipeline*$signed(GAIN_MULT) to form the shaped torque
assign rght_torque_abs = rght_torque_pipeline[12] ? -rght_torque_pipeline : rght_torque_pipeline;
assign rght_torque_shaped = rght_torque_abs < LOW_TORQUE_BAND ? (rght_torque_pipeline * $signed(GAIN_MULT)) 
                            : rght_torque_comp;

logic signed [12:0] rght_shaped;
// If segway not powered up, we set the shaped torque to zero
assign rght_shaped = ~pwr_up ? 13'h0000 : rght_torque_shaped;

// Saturation and Over Speed Detection

output signed [11:0] lft_spd;
output signed [11:0] rght_spd;

// The signed 12-bit signals lft_spd and rght_spd are formed by signed 12-bit
// saturation of lft_shaped/right_shaped
// Bounds of 13-bit signed (-2048, 2047)
assign lft_spd = (lft_shaped > 13'sd2047) ? 12'sd2047 
                    : (lft_shaped < -13'sd2048) ? -12'sd2048
                    : lft_shaped[11:0];

assign rght_spd = (rght_shaped > 13'sd2047) ? 12'sd2047 
                    : (rght_shaped < -13'sd2048) ? -12'sd2048
                    : rght_shaped[11:0];       

output too_fast;         
// The signal too_fast is formed to inform the rider they are going forward too fast
// and pushing the control limits of the Segway
assign too_fast = (lft_spd > $signed(12'd1536)) || (rght_spd > $signed(12'd1536));

endmodule 
