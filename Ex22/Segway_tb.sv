module Segway_tb();
			
//// Interconnects to DUT/support defined as type wire /////
wire SS_n,SCLK,MOSI,MISO,INT;				// to inertial sensor
wire A2D_SS_n,A2D_SCLK,A2D_MOSI,A2D_MISO;	// to A2D converter
wire RX_TX;
wire PWM1_rght, PWM2_rght, PWM1_lft, PWM2_lft;
wire piezo,piezo_n;
wire cmd_sent;
wire rst_n;					// synchronized global reset

////// Stimulus is declared as type reg ///////
reg clk, RST_n;
reg [7:0] cmd;				// command host is sending to DUT
reg send_cmd;				// asserted to initiate sending of command
reg signed [15:0] rider_lean;
reg [11:0] ld_cell_lft, ld_cell_rght,steerPot,batt;	// A2D values
reg OVR_I_lft, OVR_I_rght;

///// Internal registers for testing purposes??? /////////
localparam G_CODE = 8'h47;		// 'G' authorisation code
localparam S_CODE = 8'h53;		// 'S' phone disconnected
localparam JUNK_CODE = 8'h41;	// 'A' junk byte
localparam RIDER_WT = 12'h300; 	// load on each cell with rider
localparam LEAN = 16'sh0FFF; 	// maximum lean allowed
localparam THETA_SETTLED = 500;	// value sits above theta settling values as a check
localparam MAX_UPDATES = 1000;  // timeout for however many updates to theta
localparam SETTLE_UPDATES = 50; // |theta| must stay in band this many updates in a row 

////////////////////////////////////////////////////////////////
// Instantiate Physical Model of Segway with Inertial sensor //
//////////////////////////////////////////////////////////////	
SegwayModel iPHYS(.clk(clk),.RST_n(RST_n),.SS_n(SS_n),.SCLK(SCLK),
                  .MISO(MISO),.MOSI(MOSI),.INT(INT),.PWM1_lft(PWM1_lft),
				  .PWM2_lft(PWM2_lft),.PWM1_rght(PWM1_rght),
				  .PWM2_rght(PWM2_rght),.rider_lean(rider_lean));				  

/////////////////////////////////////////////////////////
// Instantiate Model of A2D for load cell and battery //
///////////////////////////////////////////////////////
ADC128S_FC iA2D(.clk(clk),.rst_n(RST_n),.SS_n(A2D_SS_n),.SCLK(A2D_SCLK),
             .MISO(A2D_MISO),.MOSI(A2D_MOSI),.ld_cell_lft(ld_cell_lft),.ld_cell_rght(ld_cell_rght),
			 .steerPot(steerPot),.batt(batt));			
	 
////// Instantiate DUT ////////
Segway iDUT(.clk(clk),.RST_n(RST_n),.INERT_SS_n(SS_n),.INERT_MOSI(MOSI),
            .INERT_SCLK(SCLK),.INERT_MISO(MISO),.INERT_INT(INT),.A2D_SS_n(A2D_SS_n),
			.A2D_MOSI(A2D_MOSI),.A2D_SCLK(A2D_SCLK),.A2D_MISO(A2D_MISO),
			.PWM1_lft(PWM1_lft),.PWM2_lft(PWM2_lft),.PWM1_rght(PWM1_rght),
			.PWM2_rght(PWM2_rght),.OVR_I_lft(OVR_I_lft),.OVR_I_rght(OVR_I_rght),
			.piezo_n(piezo_n),.piezo(piezo),.RX(RX_TX));

//// Instantiate UART_tx (mimics command from BLE module) //////
UART_tx iTX(.clk(clk),.rst_n(rst_n),.TX(RX_TX),.trmt(send_cmd),.tx_data(cmd),.tx_done(cmd_sent));

/////////////////////////////////////
// Instantiate reset synchronizer //
///////////////////////////////////
rst_synch iRST(.clk(clk),.RST_n(RST_n),.rst_n(rst_n));

///////////////////////////////////////////////////////////////
// Standalone instances for focused mtr_drv and piezo_drv tests
///////////////////////////////////////////////////////////////
reg module_rst_n;
reg signed [11:0] test_lft_spd, test_rght_spd;
reg test_OVR_I_lft, test_OVR_I_rght;
wire test_PWM1_lft, test_PWM2_lft, test_PWM1_rght, test_PWM2_rght;
wire test_OVR_I_shtdwn;

mtr_drv iMTR_TEST(
    .clk(clk), .rst_n(module_rst_n),
    .lft_spd(test_lft_spd), .rght_spd(test_rght_spd),
    .OVR_I_lft(test_OVR_I_lft), .OVR_I_rght(test_OVR_I_rght),
    .PWM1_lft(test_PWM1_lft), .PWM2_lft(test_PWM2_lft),
    .PWM1_rght(test_PWM1_rght), .PWM2_rght(test_PWM2_rght),
    .OVR_I_shtdwn(test_OVR_I_shtdwn)
);

reg test_batt_low, test_too_fast, test_en_steer;
wire test_piezo, test_piezo_n;

piezo_drv #(.FAST_SIM(1)) iPIEZO_TEST(
    .batt_low(test_batt_low), .too_fast(test_too_fast),
    .en_steer(test_en_steer), .clk(clk), .rst_n(module_rst_n),
    .piezo(test_piezo), .piezo_n(test_piezo_n)
);

/////////////////////////////////////////////
// Tasks for Auth_blk, balance_cntrl tests //
/////////////////////////////////////////////

// Set all inputs to initial state
task Initialize;
	begin
		clk = 0;
		RST_n = 0;
		send_cmd = 0;
		cmd = 8'h00;
		rider_lean = 16'h0000;
		ld_cell_lft = 12'h000;
		ld_cell_rght = 12'h000;
		steerPot = 12'h800;
		batt = 12'hFFF;
		OVR_I_lft = 0;
		OVR_I_rght = 0;
        module_rst_n = 0;
        test_lft_spd = 0;
        test_rght_spd = 0;
        test_OVR_I_lft = 0;
        test_OVR_I_rght = 0;
        test_batt_low = 0;
        test_too_fast = 0;
        test_en_steer = 0;
		repeat (2) @(negedge clk);
		

        #1;
        if (iDUT.rst_n !== 1'b0)
            $fatal(1, "rst_synch: reset must assert while RST_n is low");

        // Release between clock edges. The DUT releases after two falling edges.
        @(posedge clk);
        #1 RST_n = 1'b1;
        #1;
        if (iDUT.rst_n !== 1'b0)
            $fatal(1, "rst_synch: reset released between edges");
        @(negedge clk);
        #1;
        if (iDUT.rst_n !== 1'b0)
            $fatal(1, "rst_synch: reset released on the first falling edge");
        @(posedge clk);
        #1;
        if (iDUT.rst_n !== 1'b0)
            $fatal(1, "rst_synch: reset released on the rising edge");
        @(negedge clk);
        #1;
        if (iDUT.rst_n !== 1'b1)
            $fatal(1, "rst_synch: reset did not release on the second falling edge");
        $display("rst_synch test passed: reset assertion and two-edge release");
		repeat (8) @(negedge clk);



        module_rst_n = 1;
        repeat (5) @(negedge clk);
	end
endtask

// Send one byte to Segway and wait for Auth_blk to respond
task SendCmd(input [7:0] data);
	begin
		@(negedge clk);
		cmd = data;
		send_cmd = 1;
		@(negedge clk);
		send_cmd = 0;
		@(posedge cmd_sent);
		repeat (5) @(negedge clk);
	end
endtask

// Set left/right load cells (0,0 means rider stepped off)
task LoadCells(input [11:0] lft, input [11:0] rght);
	begin
		ld_cell_lft = lft;
		ld_cell_rght = rght;
	end
endtask 

// Wait for pwr_up to reach an expected value within a time limit (for whenever pwr_up should change)
task WaitPwrUp(input expected, input integer max_clk, input integer test_num);
	integer n; 
	begin
		n = 0;
		while ((iDUT.pwr_up !== expected) && (n < max_clk)) begin
			@(negedge clk);
			n = n + 1;
		end
		if (iDUT.pwr_up !== expected) begin
			$display("ERROR: Test %0d, pwr_up = %b, expected %b", test_num, iDUT.pwr_up, expected);
			$stop();
		end 
	end 
endtask

// Check pwr_up at this point in time (No power up on a junk byte, staying on after 'S' with rider on, or reconnect)
task CheckPwrUp(input expected, input integer test_num);
	begin
		if (iDUT.pwr_up !== expected) begin
			$display("ERROR: Test %0d, pwr_up = %b, expected %b", test_num, iDUT.pwr_up, expected);
			$stop();
		end
	end
endtask

// Check that lft_spd, rght_spd are both zero (for power up and power down)
task CheckSpdZero(input integer test_num);
	begin
		if ((iDUT.lft_spd !== 12'h000) || (iDUT.rght_spd !== 12'h000)) begin
			$display("ERROR: Test %0d, lft_spd = %h rght_spd = %h, expected 0", test_num, iDUT.lft_spd, iDUT.rght_spd);
			$stop();
		end
	end
endtask

// Apply a rider_lean step and check the response, sampled once per physics update
// lean != 0: wheels must drive in direction of lean, theta_platform disturbed then settles below half its peak
// lean == 0: theta_platform must return to near level
task CheckThetaPlatform(input signed [15:0] lean, input integer test_num);
	integer n, theta, peak, in_band;
	reg dir_ok;
		begin
			rider_lean = lean;
			peak = 0; 
			in_band = 0;
			n = 0;
			dir_ok = (lean == 0);
			while ((in_band < SETTLE_UPDATES) && (n < MAX_UPDATES)) begin
				@(posedge iPHYS.calc_physics);
				@(negedge clk);
				n = n + 1;
				theta = iPHYS.theta_platform;
				if (theta < 0) theta = -theta; 
				if (theta > peak) peak = theta;
				if ((lean > 0) && (iDUT.lft_spd > 0) && (iDUT.rght_spd > 0)) dir_ok = 1;
				if ((lean < 0) && (iDUT.lft_spd < 0) && (iDUT.rght_spd < 0)) dir_ok = 1;
				if ((lean == 0) && (theta < THETA_SETTLED))
					in_band = in_band + 1;
				else if ((lean != 0) && (peak >= THETA_SETTLED) && (theta < peak/2))
					in_band = in_band + 1;
				else
					in_band = 0;
			end
			$display("Test %0d: lean = %0d, peak |theta| = %0d, final |theta| = %0d, %0d updates", test_num, lean, peak, theta, n);
			if ((lean != 0) && (peak < THETA_SETTLED)) begin
				$display("ERROR: Test %0d, theta_platform was not disturbed by lean", test_num);
				$stop();
			end
			if (in_band < SETTLE_UPDATES) begin
				$display("ERROR: Test %0d, theta_platform did not settle", test_num);
				$stop();
			end
			if (!dir_ok) begin
				$display("ERROR: Test %0d, wheels did not drive in direction of lean", test_num);
				$stop();
			end
		end
endtask

// Move the steering pot, wheel speeds must split the right way
task CheckSteer(input [11:0] pot, input integer test_num);
	integer n;
	begin
		steerPot = pot;
		n = 0;
		while ((iDUT.en_steer !== 1) && (n < 1000000)) begin
			@(negedge clk);
			n = n + 1;
		end 
		if (iDUT.en_steer !== 1) begin
			$display("ERROR: Test %0d, en_steer never set with rider on", test_num);
			$stop();
		end
		repeat (50000) @(negedge clk); // wait for new pot reading to get through A2D
		if ((pot > 12'h800) && !(iDUT.lft_spd > iDUT.rght_spd)) begin
			$display("ERROR: Test %0d, steer right: lft_speed = %0d should be > rght_spd = %0d", test_num, iDUT.lft_spd, iDUT.rght_spd);
			$stop(); 
		end
		if((pot < 12'h800) && !(iDUT.lft_spd < iDUT.rght_spd)) begin
			$display("ERROR: Test %0d, steer left: lft_spd = %0d should be < rght_spd = %0d", test_num, iDUT.lft_spd, iDUT.rght_spd);
			$stop();
		end
	end 
endtask


// Wait until all four ADC channels have acquired the requested values.
// The A2D interface updates one channel per completed conversion.
task WaitA2DValues(
    input [11:0] exp_lft,
    input [11:0] exp_rght,
    input [11:0] exp_steer,
    input [11:0] exp_batt,
    input integer max_clk,
    input integer test_num
);
    integer n;
    begin
        n = 0;
        while (((iDUT.lft_ld !== exp_lft) ||
                (iDUT.rght_ld !== exp_rght) ||
                (iDUT.steer_pot !== exp_steer) ||
                (iDUT.batt !== exp_batt)) && (n < max_clk)) begin
            @(negedge clk);
            n = n + 1;
        end

        if ((iDUT.lft_ld !== exp_lft) ||
            (iDUT.rght_ld !== exp_rght) ||
            (iDUT.steer_pot !== exp_steer) ||
            (iDUT.batt !== exp_batt)) begin
            $display("ERROR: A2D Test %0d timed out after %0d clocks", test_num, n);
            $display("  left=%h (expected %h)", iDUT.lft_ld, exp_lft);
            $display("  right=%h (expected %h)", iDUT.rght_ld, exp_rght);
            $display("  steer=%h (expected %h)", iDUT.steer_pot, exp_steer);
            $display("  batt=%h (expected %h)", iDUT.batt, exp_batt);
            $stop();
        end
        $display("A2D Test %0d passed: L=%h R=%h steer=%h batt=%h",
                 test_num, iDUT.lft_ld, iDUT.rght_ld,
                 iDUT.steer_pot, iDUT.batt);
    end
endtask

task TestA2D;
    begin
        $display("\n--- A2D_intf tests ---");

        // Use distinct values so channel swaps are easy to detect.
        ld_cell_lft = 12'h135;
        ld_cell_rght = 12'h579;
        steerPot = 12'h9AB;
        batt = 12'hDEF;
        WaitA2DValues(12'h135, 12'h579, 12'h9AB, 12'hDEF, 1000000, 1);

        // Change every channel to ensure the interface is not only
        // returning stale data from its first scan.
        ld_cell_lft = 12'h246;
        ld_cell_rght = 12'h68A;
        steerPot = 12'hB5C;
        batt = 12'hE12;
        WaitA2DValues(12'h246, 12'h68A, 12'hB5C, 12'hE12, 1000000, 2);
    end
endtask

// Wait for the standalone motor driver to latch both speed commands
// at a PWM synchronization boundary.
task WaitMotorDuty(input [10:0] exp_lft, input [10:0] exp_rght,
                   input integer max_clk, input integer test_num);
    integer n;
    begin
        n = 0;
        while (((iMTR_TEST.lft_spd_synch[11:1] !== exp_lft) ||
                (iMTR_TEST.rght_spd_synch[11:1] !== exp_rght)) &&
               (n < max_clk)) begin
            @(negedge clk);
            n = n + 1;
        end
        if ((iMTR_TEST.lft_spd_synch[11:1] !== exp_lft) ||
            (iMTR_TEST.rght_spd_synch[11:1] !== exp_rght)) begin
            $display("ERROR: mtr_drv Test %0d timed out waiting for PWM-synchronized duty", test_num);
            $display("  left duty=%h expected=%h; right duty=%h expected=%h",
                     iMTR_TEST.lft_spd_synch[11:1], exp_lft,
                     iMTR_TEST.rght_spd_synch[11:1], exp_rght);
            $stop();
        end
        $display("mtr_drv Test %0d passed: left duty=%0d right duty=%0d",
                 test_num, iMTR_TEST.lft_spd_synch[11:1],
                 iMTR_TEST.rght_spd_synch[11:1]);
    end
endtask

task TestMotorDriver;
    integer i;
    integer transitions;
    reg [3:0] prev_pwm;
    begin
        $display("\n--- mtr_drv tests ---");

        // Reset the standalone instance and allow its PWM synchronizer
        // to establish a known state.
        module_rst_n = 0;
        test_lft_spd = 0;
        test_rght_spd = 0;
        test_OVR_I_lft = 0;
        test_OVR_I_rght = 0;
        repeat (3) @(negedge clk);
        module_rst_n = 1;
        repeat (3000) @(negedge clk);

        // Signed speed is offset by 0x800, then divided by two
        // to produce the 11-bit PWM duty command.
        test_lft_spd = 12'sd512;
        test_rght_spd = -12'sd512;
        WaitMotorDuty(11'h500, 11'h300, 10000, 1);

        // Reverse the directions independently.
        test_lft_spd = -12'sd512;
        test_rght_spd = 12'sd512;
        WaitMotorDuty(11'h300, 11'h500, 10000, 2);

        // Zero speed maps to the midpoint of the signed PWM range.
        test_lft_spd = 12'sd0;
        test_rght_spd = 12'sd0;
        WaitMotorDuty(11'h400, 11'h400, 10000, 3);

        // Confirm both bridges produce changing PWM outputs rather than
        // remaining stuck at 0 or 1.
        transitions = 0;
        prev_pwm = {test_PWM1_lft, test_PWM2_lft,
                    test_PWM1_rght, test_PWM2_rght};
        for (i = 0; i < 5000; i = i + 1) begin
            @(negedge clk);
            if ({test_PWM1_lft, test_PWM2_lft,
                 test_PWM1_rght, test_PWM2_rght} !== prev_pwm)
                transitions = transitions + 1;
            prev_pwm = {test_PWM1_lft, test_PWM2_lft,
                        test_PWM1_rght, test_PWM2_rght};
        end
        if (transitions == 0) begin
            $display("ERROR: mtr_drv Test 4, PWM outputs did not toggle");
            $stop();
        end
        $display("mtr_drv Test 4 passed: observed %0d PWM output transitions", transitions);

        // Exercise synchronized overcurrent detection. Wait until the
        // PWM blanking window is inactive before applying the event.
        i = 0;
        while (((iMTR_TEST.ovr_I_blank_L !== 1'b0) ||
                (iMTR_TEST.OVR_I_inc_blank_n !== 1'b1)) && (i < 10000)) begin
            @(negedge clk);
            i = i + 1;
        end
        if (i == 10000) begin
            $display("ERROR: mtr_drv Test 5 could not find a valid overcurrent sampling window");
            $stop();
        end

        test_OVR_I_lft = 1;
        repeat (5) @(negedge clk);
        if (iMTR_TEST.OVR_I_ff2 !== 1'b1) begin
            $display("ERROR: mtr_drv Test 5, overcurrent input was not synchronized");
            $stop();
        end
        if (iMTR_TEST.OVR_I_cnt == 0) begin
            $display("ERROR: mtr_drv Test 5, overcurrent event was not counted");
            $stop();
        end
        if ({test_PWM1_lft, test_PWM2_lft, test_PWM1_rght, test_PWM2_rght} !== 4'b0000) begin
            $display("ERROR: mtr_drv Test 5, bridge outputs were not inhibited during overcurrent");
            $stop();
        end
        $display("mtr_drv Test 5 passed: overcurrent synchronized and bridge outputs inhibited");

        test_OVR_I_lft = 0;
        repeat (3000) @(negedge clk);
    end
endtask

task ResetPiezoTest;
    begin
        module_rst_n = 0;
        test_batt_low = 0;
        test_too_fast = 0;
        test_en_steer = 0;
        repeat (3) @(negedge clk);
        module_rst_n = 1;
        repeat (3) @(negedge clk);
    end
endtask

task TestPiezo;
    integer i;
    integer transitions;
    reg prev_piezo;
    begin
        $display("\n--- piezo_drv tests ---");

        ResetPiezoTest;
        if ((test_piezo !== 1'b0) || (test_piezo_n !== 1'b1)) begin
            $display("ERROR: piezo Test 1, reset/idle output should be piezo=0 piezo_n=1");
            $stop();
        end
        $display("piezo Test 1 passed: silent after reset");

        // Normal steering indication should begin with G6.
        test_en_steer = 1;
        repeat (3) @(negedge clk);
        if (iPIEZO_TEST.curr_note_freq !== 18'd1568) begin
            $display("ERROR: piezo Test 2, normal steering note was %0d, expected G6 (1568)",
                     iPIEZO_TEST.curr_note_freq);
            $stop();
        end

        transitions = 0;
        prev_piezo = test_piezo;
        for (i = 0; i < 5000; i = i + 1) begin
            @(negedge clk);
            if (test_piezo !== prev_piezo)
                transitions = transitions + 1;
            prev_piezo = test_piezo;
            if (test_piezo_n !== ~test_piezo) begin
                $display("ERROR: piezo Test 2, differential output is not complementary");
                $stop();
            end
        end
        if (transitions == 0) begin
            $display("ERROR: piezo Test 2, piezo output did not toggle");
            $stop();
        end
        $display("piezo Test 2 passed: steering note G6 generated (%0d transitions)", transitions);

        // Low battery selects G7 when overspeed is not asserted.
        ResetPiezoTest;
        test_batt_low = 1;
        repeat (3) @(negedge clk);
        if (iPIEZO_TEST.curr_note_freq !== 18'd3136) begin
            $display("ERROR: piezo Test 3, low-battery note was %0d, expected G7 (3136)",
                     iPIEZO_TEST.curr_note_freq);
            $stop();
        end
        $display("piezo Test 3 passed: low-battery warning selects G7");

        // Overspeed has highest priority, including when low battery and
        // steering indication are also requested.
        ResetPiezoTest;
        test_batt_low = 1;
        test_en_steer = 1;
        test_too_fast = 1;
        repeat (3) @(negedge clk);
        if (iPIEZO_TEST.curr_note_freq !== 18'd1568) begin
            $display("ERROR: piezo Test 4, overspeed priority failed; note=%0d expected G6 (1568)",
                     iPIEZO_TEST.curr_note_freq);
            $stop();
        end
        if (test_piezo_n !== ~test_piezo) begin
            $display("ERROR: piezo Test 4, differential output is not complementary");
            $stop();
        end
        $display("piezo Test 4 passed: overspeed overrides low-battery/steering modes");

        ResetPiezoTest;
    end
endtask

// Sample the actual inertial SPI pins, one edge per bit while selected.
reg watch_inert_frame = 0;
integer inert_bits;
reg [15:0] inert_tx, inert_rx;
always @(posedge SCLK) begin
    if (watch_inert_frame && (SS_n === 1'b0)) begin
        inert_tx = {inert_tx[14:0], MOSI};
        inert_rx = {inert_rx[14:0], MISO};
        inert_bits = inert_bits + 1;
    end
end

task ReadInertFrame(input [15:0] expected_cmd, input integer start_limit,
                   output reg [7:0] response);
    integer n;
    begin
        inert_bits = 0;
        inert_tx = 0;
        inert_rx = 0;
        watch_inert_frame = 1;
        n = 0;
        while ((SS_n !== 1'b0) && (n < start_limit)) begin
            if (iDUT.vld !== 1'b0)
                $fatal(1, "inert_intf: vld before SPI frame %h started", expected_cmd);
            @(negedge clk);
            n = n + 1;
        end
        if (SS_n !== 1'b0)
            $fatal(1, "inert_intf: timed out waiting for command %h", expected_cmd);
        if ((expected_cmd == 16'hA200) && (INT !== 1'b1))
            $fatal(1, "inert_intf: pitch read started without a sensor interrupt");

        n = 0;
        while ((SS_n === 1'b0) && (n < 1024)) begin
            if (iDUT.vld !== 1'b0)
                $fatal(1, "inert_intf: vld before SPI frame %h finished", expected_cmd);
            @(negedge clk);
            n = n + 1;
        end
        watch_inert_frame = 0;
        if ((SS_n !== 1'b1) || (inert_bits != 16) || (inert_tx !== expected_cmd))
            $fatal(1, "inert_intf: command %h expected, got %h with %0d bits",
                   expected_cmd, inert_tx, inert_bits);
        response = inert_rx[7:0];
    end
endtask

task TestInertialInterface;
    integer n, sample;
    reg [7:0] unused_response, pitch_lo, pitch_hi, az_lo, az_hi;
    begin
        ReadInertFrame(16'h0D02, 75000, unused_response);
        ReadInertFrame(16'h1053, 2048, unused_response);
        ReadInertFrame(16'h1150, 2048, unused_response);
        ReadInertFrame(16'h1460, 2048, unused_response);

        for (sample = 0; sample < 2; sample = sample + 1) begin
            ReadInertFrame(16'hA200, 20000, pitch_lo);
            ReadInertFrame(16'hA300, 2048, pitch_hi);
            ReadInertFrame(16'hAC00, 2048, az_lo);
            ReadInertFrame(16'hAD00, 2048, az_hi);
            n = 0;
            while ((iDUT.vld !== 1'b1) && (n < 2048)) begin
                @(negedge clk);
                n = n + 1;
            end
            if (iDUT.vld !== 1'b1)
                $fatal(1, "inert_intf: missing valid pulse for sample %0d", sample);
            if ((^{pitch_hi, pitch_lo, az_hi, az_lo} === 1'bx) ||
                (iDUT.ptch_rt !== {pitch_hi, pitch_lo}) ||
                (iDUT.iNEMO.AZ !== {az_hi, az_lo}))
                $fatal(1, "inert_intf: wrong sample %0d, rate %h expected %h, AZ %h expected %h",
                       sample, iDUT.ptch_rt, {pitch_hi, pitch_lo},
                       iDUT.iNEMO.AZ, {az_hi, az_lo});
            @(negedge clk);
            if (iDUT.vld !== 1'b0)
                $fatal(1, "inert_intf: vld lasted more than one cycle");
        end
        $display("inert_intf test passed: four setup frames and two interrupt-driven samples");
    end
endtask

task WaitSteeringState(input expected_enable, input expected_off,
                       input integer max_clks, input integer phase);
    integer n;
    begin
        n = 0;
        while (({iDUT.en_steer, iDUT.rider_off} !== {expected_enable, expected_off}) &&
               (n < max_clks)) begin
            @(negedge clk);
            n = n + 1;
        end
        if ({iDUT.en_steer, iDUT.rider_off} !== {expected_enable, expected_off})
            $fatal(1, "steer_en: phase %0d, en_steer=%b rider_off=%b, expected %b %b",
                   phase, iDUT.en_steer, iDUT.rider_off, expected_enable, expected_off);
    end
endtask

task TestSteerEnable;
    begin
        // Drive the ADC model, not the DUT load registers.
        LoadCells(12'h000, 12'h000);
        WaitA2DValues(12'h000, 12'h000, 12'h800, 12'hFFF, 100000, 1);
        WaitSteeringState(0, 1, 16, 1);

        LoadCells(RIDER_WT, 12'h000);
        WaitA2DValues(RIDER_WT, 12'h000, 12'h800, 12'hFFF, 100000, 2);
        WaitSteeringState(0, 0, 16, 2);
        // More than the entire fast-sim qualification interval.
        repeat (33000) begin
            @(negedge clk);
            if ({iDUT.en_steer, iDUT.rider_off} !== 2'b00)
                $fatal(1, "steer_en: sustained imbalance qualified as stable");
        end

        LoadCells(RIDER_WT, RIDER_WT);
        WaitA2DValues(RIDER_WT, RIDER_WT, 12'h800, 12'hFFF, 100000, 3);
        repeat (512) begin
            @(negedge clk);
            if (iDUT.en_steer !== 1'b0)
                $fatal(1, "steer_en: balanced load enabled steering immediately");
        end
        WaitSteeringState(1, 0, 40000, 3);

        // The same imbalance now revokes steering, while the rider is still on.
        LoadCells(RIDER_WT, 12'h000);
        WaitA2DValues(RIDER_WT, 12'h000, 12'h800, 12'hFFF, 100000, 4);
        WaitSteeringState(0, 0, 16, 4);

        LoadCells(RIDER_WT, RIDER_WT);
        WaitA2DValues(RIDER_WT, RIDER_WT, 12'h800, 12'hFFF, 100000, 5);
        repeat (512) begin
            @(negedge clk);
            if (iDUT.en_steer !== 1'b0)
                $fatal(1, "steer_en: steering re-enabled without requalification");
        end
        WaitSteeringState(1, 0, 40000, 5);

        LoadCells(12'h000, 12'h000);
        WaitA2DValues(12'h000, 12'h000, 12'h800, 12'hFFF, 100000, 6);
        WaitSteeringState(0, 1, 16, 6);
        $display("steer_en test passed: rider detection, qualification, and dismount");
    end
endtask


initial begin
  
	/// Your magic goes here ///
	Initialize;
    TestInertialInterface;
    TestSteerEnable;
	
	// Test 1: rider on, steering, no 'G', stays off:
	//		 pwr_up low, ss_tmr 0, no drive
	LoadCells(RIDER_WT, RIDER_WT);
	steerPot = 12'hC00;
	begin: wait_en_steer
		integer n;
		n = 0;
		while ((iDUT.en_steer !== 1) && (n < 1000000)) begin
			@(negedge clk);
			n = n + 1;
		end
	end
	repeat (50000) @(negedge clk);
	SendCmd(JUNK_CODE);
	CheckPwrUp(0, 1);
	CheckSpdZero(1);
	if (iDUT.iBAL.ss_tmr !== 8'h00) begin
		$display("ERROR: Test 1, ss_tmr = %h, expected 0 before power up", iDUT.iBAL.ss_tmr);
		$stop();
	end
	steerPot = 12'h800;

	// Test 2: 'G' powers up (OFF->PWR)
	SendCmd(G_CODE);
	WaitPwrUp(1, 1000, 2);

	// Test 3: soft start, ss_tmr ramps to full  (let segway settle before a lean)
	begin: soft_start
		integer n;
		n = 0;
		while ((iDUT.iBAL.ss_tmr !== 8'hFF) && (n < 600000)) begin
			@(negedge clk);
			n = n + 1;
		end
		if (iDUT.iBAL.ss_tmr !== 8'hFF) begin
			$display("ERROR: Test 3, ss_tmr only reached %h", iDUT.iBAL.ss_tmr);
			$stop();
		end
	end

	// Test 4: step lean forward
	CheckThetaPlatform(LEAN, 4);

	// Test 5: step release 
	CheckThetaPlatform(16'sh0000, 5);

	// Test 6: step lean backward
	CheckThetaPlatform(-LEAN, 6);

	rider_lean = 16'sh0000;

	// Test 7: steering, pot to right splits wheel speeds  (lft > rght)
	CheckSteer(12'hC00, 7);
	steerPot = 12'h800;

	// Test 8: 'S' with rider still must not power down (PWR->DSTNCT)
	SendCmd(S_CODE);
	repeat (1000) @(negedge clk);
	CheckPwrUp(1, 8);

	// Test 9: 'G' reconnects (DSTNCT->PWR), rider stepping off must not power down
	SendCmd(G_CODE);
	LoadCells(12'h000, 12'h000);
	begin: wait_rider_off
		integer n;
		n = 0;
		while ((iDUT.rider_off !== 1) && (n < 1000000)) begin
			@(negedge clk);
			n = n + 1;
		end
	end
	repeat (1000) @(negedge clk);
	CheckPwrUp(1, 9);
	if (iDUT.iBAL.iPID.integrator !== 18'h00000) begin
		$display("ERROR: Test 9, integrator not cleared with rider off");
		$stop();
	end

	// Test 10: 'S' with rider off power straight down (PWR->OFF), no drive, ss_tmr back to 0
	SendCmd(S_CODE);
	WaitPwrUp(0, 1000, 10);
	repeat (10) @(negedge clk);
	CheckSpdZero(10);
	if (iDUT.iBAL.ss_tmr !== 8'h00) begin
		$display("ERROR: Test 10, ss_tmr = %h, expected 0 after power down", iDUT.iBAL.ss_tmr);
		$stop();
	end

	// Test 11: rider on, 'G', 'S' (DSCNCT), then rider steps off powers down (DSCNT->OFF)
	LoadCells(RIDER_WT, RIDER_WT);
	SendCmd(G_CODE);
	WaitPwrUp(1, 1000, 11);
	repeat (100000) @(negedge clk); // let A2D pick up the rider again
	SendCmd(S_CODE);
	repeat (1000) @(negedge clk);
	CheckPwrUp(1, 11);
	LoadCells(12'h000, 12'h000);
	WaitPwrUp(0, 1000000, 11);


	//Evan tests
    TestA2D;
    TestMotorDriver;
    TestPiezo;

	$display("All tests passed");

	$stop();
end

always
  #10 clk = ~clk;

endmodule	
