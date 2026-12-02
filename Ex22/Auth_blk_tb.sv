module Auth_blk_tb();

logic clk, rst_n;
logic RX;
logic rider_off;
logic pwr_up;

logic trmt;
logic [7:0] tx_data;
logic tx_done;

Auth_blk iDUT(
    .clk(clk),
    .rst_n(rst_n),
    .RX(RX),
    .rider_off(rider_off),

    .pwr_up(pwr_up)
);

UART_tx tx_UART(
    .clk(clk),
    .rst_n(rst_n),
    .trmt(trmt),
    .tx_data(tx_data),

    .TX(RX),
    .tx_done(tx_done)
);

initial begin

    clk = 0;
    rst_n = 0;

    @(posedge clk);

    rst_n = 1;
    rider_off = 0;
    trmt = 0;
    tx_data = 8'h47; // G signal

    @(posedge clk);

    $display("TEST 1: Setting pwr_up signal");

    trmt = 1;
    @(posedge clk);
    trmt = 0;

    @(posedge iDUT.rx_rdy);
    repeat (5) @(posedge clk);
    

    if (pwr_up !== 1) begin

        $display("TEST 1 FAIL: pwr_up NOT set!");
        $stop();

    end else begin

        $display("TEST 1 PASS");

    end

    @(posedge clk);

    $display("TEST 2: Clearing pwr_up with rider_off");

    rider_off = 1;

    repeat (5) @(posedge clk);

    if (pwr_up !== 0) begin

        $display("TEST 0 FAIL: pwr_up NOT reset!");
        $stop();

    end else begin

        $display("TEST 2 PASS");

    end

    rider_off = 0;

    @(posedge clk);

    $display("TEST 3: Random garbage data, should do nothing");

    trmt = 0;
    tx_data = 8'hF2; // Garbage data

    // init transmission
    @(posedge clk);
    trmt = 1;
    @(posedge clk);
    trmt = 0;

    @(posedge iDUT.rx_rdy);
    repeat (5) @(posedge clk);
    

    if (pwr_up !== 0) begin

        $display("TEST 3 FAIL: pwr_up falsely set!");
        $stop();

    end else begin

        $display("TEST 3 PASS");

    end

    @(posedge clk);

    $display("TEST 4: Setting then Clearing pwr_up with only UART signals");

    trmt = 0;
    tx_data = 8'h47; // G Signal

    // init transmission
    @(posedge clk);
    trmt = 1;
    @(posedge clk);
    trmt = 0;

    // Note: If test 1 passes, this is okay to assume working
    @(posedge iDUT.rx_rdy);
    repeat (5) @(posedge clk);

    if (pwr_up !== 1) begin

        $display("TEST 4 FAIL: pwr_up NOT set!");
        $stop();

    end else begin

        $display("pwr_up set");

    end

    @(posedge clk);

    trmt = 0;
    tx_data = 8'h53; // S Signal

    // init transmission
    @(posedge clk);
    trmt = 1;
    @(posedge clk);
    trmt = 0;

    @(posedge iDUT.rx_rdy);
    repeat (5) @(posedge clk);
    

    if (pwr_up !== 0) begin

        $display("TEST 4 FAIL: pwr_up still set!");
        $stop();

    end else begin

        $display("TEST 4 PASS");

    end

    $display("YAHOO! All tests pass!");

    $stop();
    
end

always #10 clk = ~clk;

endmodule