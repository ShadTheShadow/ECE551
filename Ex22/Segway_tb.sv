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
localparam RIDER_WT = 12'h300; 	// load on each cell with rider on TODO subject to change given steer_en
localparam LEAN = 16'sh0FFF; 	// maximum lean allowed
localparam LEAN_CLKS = 1000000;	// how long a lean is held
localparam THETA_SETTLED = 500;	// value sits above theta settling values as a check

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
		repeat (2) @(negedge clk);
		RST_n = 1;
		repeat (10) @(negedge clk);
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

// Apply a rider_lean step and hold it for hold_clks
// lean != 0: wheels must drive in direction of lean, theta_platform disturbed then settles
// lean == 0: theta_platform must return to near level
task CheckThetaPlatform(input signed [15:0] lean, input integer hold_clks, input integer test_num);
	integer i, theta, peak;
	reg dir_ok;
		begin
			rider_lean = lean;
			peak = 0; 
			dir_ok = 0;
			for (i = 0; i < hold_clks; i = i + 1) begin
				@(negedge clk);
				theta = iPHYS.theta_platform;
				if (theta < 0) theta = -theta; 
				if (theta > peak) peak = theta;
				if ((lean > 0) && (iDUT.lft_spd > 0) && (iDUT.rght_spd > 0)) dir_ok = 1;
				if ((lean < 0) && (iDUT.lft_spd < 0) && (iDUT.rght_spd < 0)) dir_ok = 1;
			end 
			theta = iPHYS.theta_platform;
			if (theta < 0) theta = -theta;
			$display("Test %0d: lean = %0d, peak |theta| = %0d, final |theta| = %0d", test_num, lean, peak, theta);
			if (lean != 0) begin
				if (!dir_ok) begin
					$display("ERROR: Test %0d, wheels did not drive in direction of lean", test_num);
					$stop();
				end 
				if (peak < THETA_SETTLED) begin
					$display("ERROR: Test %0d, theta_platform was never disturbed by lean", test_num);
					$stop();
				end
				if (theta > peak/2) begin
					$display("ERROR: Test %0d, theta_platform did not settle toward 0", test_num);
					$stop();
				end
			end
			else if (theta > THETA_SETTLED) begin
				$display("ERROR: Test %0d, theta_platform did not return to level", test_num);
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

initial begin
  
	/// Your magic goes here ///
	Initialize;
	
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
	CheckThetaPlatform(LEAN, LEAN_CLKS, 4);

	// Test 5: step release 
	CheckThetaPlatform(16'sh0000, LEAN_CLKS, 5);

	// Test 6: step lean backward
	CheckThetaPlatform(-LEAN, LEAN_CLKS, 6);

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

	$display("All tests passed");

	$stop();
end

always
  #10 clk = ~clk;

endmodule	
