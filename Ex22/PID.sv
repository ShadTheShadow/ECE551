module PID #(parameter fast_sim = 1) (
    input logic clk,                        // 50MHz clock
    input logic rst_n,                      // active low asynchronous reset
    input logic vld,                        // High when new inertial sensor reading (ptch) is ready
    input logic signed [15:0] ptch,         // signed 16-bit pitch from inertial_interface
    input logic signed [15:0] ptch_rt,      // signed 16-bit pitch rate from inertial_interface
    input logic pwr_up,                     // Asserted when segway balance control is powered up
    input logic rider_off,                  // Asserted when no rider detected
    output logic signed [11:0] PID_cntrl,   // 12-bit signed result of PID control
    output logic [7:0] ss_tmr               // soft start timer, scales drive in SegwayMath
);

    // P_COEFF = signed 5'h09 (subject to change)
    localparam signed [4:0] P_COEFF = 5'sh09;

    logic signed [9:0]  ptch_err_sat;   // saturated 10-bit error term
    logic signed [14:0] P_term;
    logic signed [14:0] I_term;
    logic signed [12:0] D_term;

    logic signed [15:0] P_term_ext;
    logic signed [15:0] I_term_ext;
    logic signed [15:0] D_term_ext;
    logic signed [15:0] sum;

    // integrator signals
    logic signed [17:0] integrator; // 18-bit accululator register
    logic signed [17:0] ptch_err_ext; // ptch_err_sat sign extended to 18 bits
    logic signed [17:0] integ_sum; // integrator + ptch_err_ext
    logic signed [17:0] integ_nxt; // next value of integrator
    logic ov; // overflow 

    // soft start signals
    logic [26:0] long_tmr;
    logic [26:0] long_tmr_nxt;

    // Saturate incoming signed 16-bit ptch to a signed 10-bit ptch_err_sat
    // (10-bit signed range: -512 to 511)
    always_comb begin
        if (ptch > 16'sd511)
            ptch_err_sat = 10'sd511;
        else if (ptch < -16'sd512)
            ptch_err_sat = -10'sd512;
        else
            ptch_err_sat = ptch[9:0];
    end

    // P Term
    assign P_term = ptch_err_sat * P_COEFF;

    // I term
    assign ptch_err_ext = {{8{ptch_err_sat[9]}}, ptch_err_sat};
    assign integ_sum = integrator + ptch_err_ext;
    // Overflow
    assign ov = (ptch_err_ext[17] == integrator[17]) && (integ_sum[17] != integrator[17]);
    // Accumulate on vld with no ov
    assign integ_nxt = rider_off ? 18'b0 : (vld && !ov) ? integ_sum : integrator;

    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n)
            integrator <= 18'b0;
        else
            integrator <= integ_nxt;
    end

    // Normal: take [17:6] and sign extend
    // Fast Sim: take [15:1] and saturate based on [17:15]
    assign I_term = !fast_sim ? {{3{integrator[17]}}, integrator[17:6]} :
                    (!integrator[17] && |integrator[16:15]) ? 15'h3FFF :
                    (integrator[17] && !(&integrator[16:15])) ? 15'h4000 :
                    integrator[15:1];
    // D_term
    assign D_term = -(ptch_rt >>> 6);

    // Sign extend terms to 16 bits and sum
    assign P_term_ext = {{1{P_term[14]}}, P_term};
    assign I_term_ext = {{1{I_term[14]}}, I_term};
    assign D_term_ext = {{3{D_term[12]}}, D_term};

    assign sum = P_term_ext + I_term_ext + D_term_ext;

    // Saturate 16-bit sum to signed 12-bit PID_cntrl
    // (12-bit signed range: -2048 to 2047)
    always_comb begin
        if (sum > 16'sd2047)
            PID_cntrl = 12'sd2047;
        else if (sum < -16'sd2048)
            PID_cntrl = -12'sd2048;
        else
            PID_cntrl = sum[11:0];
    end

    // Soft start timer 
    assign long_tmr_nxt = !pwr_up ? 27'b0 :
                          &long_tmr[26:19] ? long_tmr :
                          long_tmr + (fast_sim ? 27'd256 : 27'd1);
                          
    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n)
            long_tmr <= 27'b0;
        else 
            long_tmr <= long_tmr_nxt;
    end

    assign ss_tmr = long_tmr[26:19];

endmodule