module PID #(
    parameter fast_sim = 0
    )
    (
    input clk,
    input rst_n,
    input vld,
    input pwr_up,
    input rider_off,
    input signed [15:0] ptch,
    input signed [15:0] ptch_rt,

    output [11:0] PID_cntrl,
    output [7:0] ss_tmr
);

logic signed [17:0] integrator;

localparam signed_pos_saturated = {0, {9{1'b1}}}; // +511
localparam signed_neg_saturated = {1, {9{1'b0}}}; // 1 in MSB (-512)

localparam P_COEFF = 5'sh09;

wire signed [14:0] P_term, I_term;
wire signed [12:0] D_term;
wire signed [9:0] pitch_err_sat_pos, pitch_err_sat_neg, pitch_err_sat;
wire signed [15:0] PID_sum;

// Pitch saturation //

// If negative, & bits 15:9 to see if input < -512, if true leave signed_err[9:0] alone, else saturate
assign pitch_err_sat_neg[9:0] = (&ptch[15:9]) ? ptch[9:0] : signed_neg_saturated[9:0];

// If positive, saturate or leave bits 8-0 alone (bit 9 would flip sign)
assign pitch_err_sat_pos[9:0] = (|ptch[14:9]) ? signed_pos_saturated[9:0] : {1'b0, ptch[8:0]};

// Choose signed_err_sat based on signs
assign pitch_err_sat = (ptch[15]) ? pitch_err_sat_neg : pitch_err_sat_pos;

// Integrator Logic //

// Sign extend pitch_err_sat
logic [17:0] integrator_input, integrator_add;
logic acc_enable, overflow;

assign integrator_input = {{8{pitch_err_sat[9]}}, pitch_err_sat[9:0]};
assign integrator_add = integrator_input + integrator;

// Check for overflow
assign overflow = (integrator_input[17] ^ integrator[17]) ?
                    1'b0 : // Different sign, can't overflow
                    ~(integrator[17] == integrator_add[17]); // Same sign, check for overflow

// Accumulator enable, set to valid and not overflowed
assign acc_enable = vld && ~(overflow);

// Integrator flip flop
always_ff @(posedge clk) begin

    if (!rst_n) begin

        integrator <= 0;

    end else if (rider_off) begin

        integrator <= 0;

    end else begin

        if (acc_enable) begin

            integrator <= integrator_add;

        end

        // Else keep value

    end

end

// Compute Terms //

assign P_term = pitch_err_sat * P_COEFF;

generate
        
        if (fast_sim) begin
            // Fast Sim cuts I-term down to bits 15:1 of integrator
            logic [15:0] I_term_pos, I_term_neg;

            localparam I_term_pos_sat = 15'h3FFF; // 1 for 13:0
            localparam I_term_neg_sat = 15'h4000; // 1 in MSB

            assign I_term_pos = (|integrator[16:15]) ? I_term_pos_sat : integrator[15:1];
            assign I_term_neg = (&integrator[17:15]) ? integrator[15:1] : I_term_neg_sat;

            assign I_term = (integrator[17]) ? I_term_neg : I_term_pos;

        end else begin

            assign I_term = {{3{integrator[17]}}, integrator[17:6]}; // divide by 64, sign extend

        end

endgenerate

assign D_term = -(ptch_rt >>> 6);

// Sum Terms //

assign PID_sum = {{3{D_term[12]}}, D_term[12:0]} + {I_term[14], I_term[14:0]} + {P_term[14], P_term[14:0]};

// Saturate final PID_cntrl

localparam pid_pos_saturated = {0, {11{1'b1}}}; // +2047
localparam pid_neg_saturated = {1, {11{1'b0}}}; // 1 in MSB (-2048)

wire [11:0] PID_cntrl_neg, PID_cntrl_pos;

assign PID_cntrl_neg[11:0] = (&PID_sum[15:11]) ? PID_sum[11:0] : pid_neg_saturated;
assign PID_cntrl_pos[11:0] = (|PID_sum[14:11]) ? pid_pos_saturated : PID_sum[11:0];

assign PID_cntrl = (PID_sum[15]) ? PID_cntrl_neg : PID_cntrl_pos;

// Soft Start Timer //
logic [26:0] long_tmr, long_tmr_nxt;

generate

        if (fast_sim) begin
            // Fast sim increments by 256
            assign long_tmr_nxt = long_tmr + 256; // Inc by 256 for fast sim

        end else begin

            assign long_tmr_nxt = long_tmr + 1; // Inc normally else

        end

endgenerate

// Timer Flip Flip: Load 0 unless pwr_up = 1
always_ff @(posedge clk) begin

    if (~rst_n) begin

        long_tmr <= 0;

    end else if (~pwr_up) begin

        long_tmr <= 0;

    end else if (pwr_up) begin

        // If significant bits are not all 1
        if (~&long_tmr[26:0]) begin

            // Count long tmr
            long_tmr <= long_tmr_nxt;

        end

        // Else keep value

    end

end

assign ss_tmr[7:0] = long_tmr[26:19];

endmodule