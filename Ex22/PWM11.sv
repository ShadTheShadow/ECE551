module PWM11(
    input clk,
    input rst_n,
    input [10:0] duty,
    output PWM1, PWM2,
    output PWM_synch,
    output ovr_I_blank
);

localparam NONOVERLAP = 11'h040;

logic [10:0] cnt;

assign ovr_I_blank = ( (NONOVERLAP < cnt) && (cnt < NONOVERLAP + 128) ) |
                     ( (NONOVERLAP + duty) < cnt ) && (cnt < (NONOVERLAP + duty + 128));

assign PWM_synch = ~|cnt;

logic pwm1_s, pwm1_r, pwm2_s, pwm2_r;

assign pwm1_s = (cnt >= NONOVERLAP);
assign pwm1_r = (cnt >= duty);

reg pwm1_out;
assign PWM1 = pwm1_out;

// PWM1 SR-ff
always_ff @(posedge clk or negedge rst_n) begin

    if (!rst_n) begin

        // Async reset
        pwm1_out <= 0;

    end else if (pwm1_r) begin

        // Set r, priority over s
        pwm1_out <= 0;

    end else if (pwm1_s) begin

        // Set s if r = 0
        pwm1_out <= 1;

    end

end

assign pwm2_s = (cnt >= duty + NONOVERLAP);
assign pwm2_r = &cnt;

reg pwm2_out;
assign PWM2 = pwm2_out;

// PWM2 SR-ff
always_ff @(posedge clk or negedge rst_n) begin

    if (!rst_n) begin

        // Async reset
        pwm2_out <= 0;

    end else if (pwm2_r) begin

        // Set r, priority over s
        pwm2_out <= 0;

    end else if (pwm2_s) begin

        // Set s if r = 0
        pwm2_out <= 1;

    end

end

// Counter
always_ff @(posedge clk or negedge rst_n) begin

    if (!rst_n) begin

        cnt <= 0;

    end else begin

        cnt <= cnt + 1;

    end

end

endmodule