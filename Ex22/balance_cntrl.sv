///////////////////
// balance_cntrl //
///////////////////
module balance_cntrl #(parameter fast_sim = 0) (    // make fast_sim a parameter
    input logic clk,
    input logic rst_n,              // active low async rst 
    input logic vld,                // high when new inertial sensor reading is ready
    input logic [15:0] ptch,        // serial data input 
    input logic [15:0] ptch_rt,     // serial data input 
    input logic pwr_up,             // when segway balance control is on, keeps ss_tmr at zero before
    input logic rider_off,          // asserted when no rider detected. Zeros out integrator.
    input logic [11:0] steer_pot,   // from A2D_intf (converted from steering potentiometer)
    input logic en_steer,           // enables steering control
    output logic [11:0] lft_spd,    // 12-bit signed speed of left motor
    output logic [11:0] rght_spd,   // 12-bit signed speed of right motor
    output logic too_fast           // Rider approaching point of minimal control margin
);

    logic signed [11:0] PID_cntrl, PID_cntrl_pipeline;
    logic [7:0] ss_tmr, ss_tmr_pipeline;

    PID #(.fast_sim(fast_sim)) iPID (
        .clk(clk), .rst_n(rst_n), .vld(vld), .ptch(ptch), .ptch_rt(ptch_rt),
        .pwr_up(pwr_up), .rider_off(rider_off),
        .PID_cntrl(PID_cntrl), .ss_tmr(ss_tmr)
    );

    // PID Cntrl Pipeline //
    always_ff @(posedge clk) begin

        if (!rst_n) begin

            PID_cntrl_pipeline <= 0;
            ss_tmr_pipeline <= 0;

        end else begin

            PID_cntrl_pipeline <= PID_cntrl;
            ss_tmr_pipeline <= ss_tmr;

        end

    end

    SegwayMath iMATH (
        .clk(clk), .rst_n(rst_n),
        .PID_cntrl(PID_cntrl_pipeline), .ss_tmr(ss_tmr_pipeline), .steer_pot(steer_pot),
        .en_steer(en_steer), .pwr_up(pwr_up),
        .lft_spd(lft_spd), .rght_spd(rght_spd), .too_fast(too_fast)
    );

endmodule