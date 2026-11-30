//////////////
// Auth_blk //
//////////////
// Authentication block: receives bytes from the BLE121LR module over UART.
// 'G' (0x47) means an authorized phone connected -> power up the Segway.
// 'S' (0x53) means the phone disconnected -> power down, but only once the
// rider is off (we never power down with a rider on the platform).
// Claude Opus 5.5 was used as inspiration to simplify a previously overcomplicated FSM.
module Auth_blk (
    input logic clk,
    input logic rst_n,          // active low async rst
    input logic RX,             // serial data from BLE121LR module
    input logic rider_off,      // asserted when no rider detected (from steer_en_SM)
    output logic pwr_up         // asserted when Segway is authorized to be powered
);

    logic [7:0] rx_data;        // byte received by UART_rx
    logic rx_rdy;               // high when a new byte is ready in rx_data
    logic clr_rx_rdy;           // knocks down rx_rdy once the byte is consumed

    localparam G_CODE = 8'h47;  // 'G' : authorization code received
    localparam S_CODE = 8'h53;  // 'S' : phone disconnected

    ///////////////////
    // UART receiver //
    ///////////////////
    UART_rx iRX (
        .clk(clk), .rst_n(rst_n), .RX(RX), .clr_rdy(clr_rx_rdy),
        .rx_data(rx_data), .rdy(rx_rdy)
    );

    /*
    FSM
    */
    localparam OFF    = 2'b00;  // not authorized, pwr_up low, waiting for 'G'
    localparam PWR    = 2'b01;  // authorized and phone connected, pwr_up high
    localparam DSCNCT = 2'b10;  // got 'S' with rider still on, pwr_up held high until rider_off

    logic [1:0] state, nxt_state;

    // state register
    always_ff @(posedge clk, negedge rst_n)
        if (!rst_n)
            state <= OFF;
        else
            state <= nxt_state;

    // next state and output logic
    always_comb begin
        nxt_state = state;      // default: stay in current state
        pwr_up = 1'b0;          // default outputs to avoid latches
        clr_rx_rdy = 1'b0;
        case (state)
            OFF: if (rx_rdy) begin              // new byte received
                clr_rx_rdy = 1'b1;              // consume it whatever it is
                if (rx_data == G_CODE)          // authorized, power up
                    nxt_state = PWR;
            end

            PWR: begin
                pwr_up = 1'b1;
                if (rx_rdy) begin
                    clr_rx_rdy = 1'b1;
                    if (rx_data == S_CODE)      // phone disconnected
                        if (rider_off)          // nobody on, safe to power down
                            nxt_state = OFF;
                        else                    // rider still on, wait for them to get off
                            nxt_state = DSCNCT;
                end
            end

            DSCNCT: begin
                pwr_up = 1'b1;                  // stay powered while rider is on
                if (rider_off)                  // rider stepped off, power down
                    nxt_state = OFF;
                else if (rx_rdy) begin
                    clr_rx_rdy = 1'b1;
                    if (rx_data == G_CODE)      // phone reconnected
                        nxt_state = PWR;
                end
            end

            default: nxt_state = OFF;           // unused encoding, recover to OFF
        endcase
    end

endmodule
