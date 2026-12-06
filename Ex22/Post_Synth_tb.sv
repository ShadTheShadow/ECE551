`timescale 1ns/1ps

module Post_Synth_tb;

    reg clk, RST_n;
    reg [7:0] cmd;
    reg send_cmd;
    reg signed [15:0] rider_lean;
    reg [11:0] ld_cell_lft, ld_cell_rght, steerPot, batt;
    reg OVR_I_lft, OVR_I_rght;

    wire INERT_SS_n, INERT_MOSI, INERT_SCLK;
    wire A2D_SS_n, A2D_MOSI, A2D_SCLK;
    wire PWM1_lft, PWM2_lft, PWM1_rght, PWM2_rght;
    wire piezo_n, piezo;
    wire INERT_MISO, INERT_INT, A2D_MISO;
    wire RX, tx_rst_n, cmd_sent;

    always #10 clk = ~clk;

    SegwayModel phys_model(
        .clk(clk), .RST_n(RST_n),
        .SS_n(INERT_SS_n), .SCLK(INERT_SCLK),
        .MISO(INERT_MISO), .MOSI(INERT_MOSI), .INT(INERT_INT),
        .PWM1_lft(PWM1_lft), .PWM2_lft(PWM2_lft),
        .PWM1_rght(PWM1_rght), .PWM2_rght(PWM2_rght),
        .rider_lean(rider_lean)
    );

    ADC128S_FC adc_model(
        .clk(clk), .rst_n(RST_n),
        .SS_n(A2D_SS_n), .SCLK(A2D_SCLK),
        .MISO(A2D_MISO), .MOSI(A2D_MOSI),
        .ld_cell_lft(ld_cell_lft), .ld_cell_rght(ld_cell_rght),
        .steerPot(steerPot), .batt(batt)
    );


    Segway dut(
        .clk(clk), .RST_n(RST_n),
        .INERT_SS_n(INERT_SS_n), .INERT_MOSI(INERT_MOSI),
        .INERT_SCLK(INERT_SCLK), .INERT_MISO(INERT_MISO),
        .INERT_INT(INERT_INT),
        .A2D_SS_n(A2D_SS_n), .A2D_MOSI(A2D_MOSI),
        .A2D_SCLK(A2D_SCLK), .A2D_MISO(A2D_MISO),
        .PWM1_lft(PWM1_lft), .PWM2_lft(PWM2_lft),
        .PWM1_rght(PWM1_rght), .PWM2_rght(PWM2_rght),
        .OVR_I_lft(OVR_I_lft), .OVR_I_rght(OVR_I_rght),
        .piezo_n(piezo_n), .piezo(piezo), .RX(RX)
    );


    rst_synch tx_reset_sync(.clk(clk), .RST_n(RST_n), .rst_n(tx_rst_n));

    UART_tx uart_source(
        .clk(clk), .rst_n(tx_rst_n), .TX(RX),
        .trmt(send_cmd), .tx_data(cmd), .tx_done(cmd_sent)
    );

    initial begin
        clk = 0;
        RST_n = 0;
        send_cmd = 0;
        cmd = 0;

        rider_lean = 0;
        ld_cell_lft = 12'h300;
        ld_cell_rght = 12'h300;
        steerPot = 12'h800;
        batt = 12'hFFF;

        OVR_I_lft = 0;
        OVR_I_rght = 0;


        repeat (10) @(posedge clk);
        RST_n = 1;


        repeat (100000) @(posedge clk);

        $display("SPI: INERT_SCLK=%b, A2D_SCLK=%b",
                 INERT_SCLK, A2D_SCLK);

        @(negedge clk);
        cmd = 8'h47;
        send_cmd = 1;

        @(negedge clk);
        send_cmd = 0;

        wait(cmd_sent);
        repeat (300000) @(posedge clk);

        rider_lean = 16'sh0400;
        repeat (100000) @(posedge clk);

        $display("Motor PWM: L=(%b,%b), R=(%b,%b)",
                 PWM1_lft, PWM2_lft, PWM1_rght, PWM2_rght);

        $display("Piezo: piezo=%b, piezo_n=%b", piezo, piezo_n);

        if ((^{PWM1_lft, PWM2_lft, PWM1_rght, PWM2_rght,
               piezo, piezo_n}) === 1'bx)
            $display("ERROR: Unknown output detected!");
        else
            $display("YAHOO! All tests passed!");

        $finish;
    end

endmodule