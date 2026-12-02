////////////////
// UART_rx    //
////////////////
module UART_rx (
    input logic clk,
    input logic rst_n,          // active low async rst 
    input logic RX,            // serial data input 
    input logic clr_rdy,        // knocks down rdy when asserted
    output logic [7:0] rx_data, // byte received
    output logic rdy            // asserted on receive, high until next byte start or clr_rdy
);

// wait half a baud period to sample, then sample every baud period 
// 9 bit shift register to hold value, shift 10 times, initial start bit will fall off
// take lower 8 bits for data

logic [8:0] rx_shft_reg;        // 9-bit shift register, static 1’b1 (line is high during idle)
logic [3:0] bit_cnt;            // 4-bit counter
logic [12:0] baud_cnt;          // 13-bit counter     
logic start, shift, receiving, finished;

/*
RX is an asynchronous input, must be double flopped before used
*/
logic rx_ff1, rx_ff2;
always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        rx_ff1 <= 1'b1;
    else 
        rx_ff1 <= RX;

always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        rx_ff2 <= 1'b1;
    else 
        rx_ff2 <= rx_ff1;

/*
Bit counter

10 bits in a frame to receive
→ 4-bit counter
• Start from 0, increment every time we transmit a new bit
• Keep track of which bit so we know when the frame is done
*/
always_ff @(posedge clk)
    if (start)
        bit_cnt <= 4'b0;
    else if (shift)
        bit_cnt <= bit_cnt +1;

always_comb begin
    finished = 1'b0;        // initial value to avoid latching 
    if (bit_cnt == 4'd10)
        finished = 1'b1;    // has the count reached 10?
end

/*
Baud counter

Baud rate = 9600
System clk = 50MHz
 → 50MHz / 9600 = 5208
 → 13-bit counter
• on start, load half a period (2604), so first sample in the middle of start bit
• then every shift, load a full period
*/
always_ff @(posedge clk)
    if (start)
        baud_cnt <= 13'd2604;
    else if (shift)
        baud_cnt <= 13'd5208;
    else if (receiving)
        baud_cnt <= baud_cnt -1; 

assign shift = receiving && (baud_cnt == 13'b0); // shift high when receiving high and count done

/*
Shift register 
*/
always_ff @(posedge clk)
    if (shift)
        rx_shft_reg <= {rx_ff2, rx_shft_reg[8:1]}; // shift rx data in 

assign rx_data = rx_shft_reg[7:0];

/*
FSM
*/
localparam IDLE  = 1'b0;
localparam RCV = 1'b1;

logic state, nxt_state, set_rdy;

// state register
always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        state <= IDLE;
    else
        state <= nxt_state;

// next state and output logic
always_comb begin
    nxt_state = IDLE;    // default outputs to avoid latches
    start = 1'b0;
    receiving = 1'b0;
    set_rdy = 1'b0;
    case (state)
        IDLE: if (!rx_ff2) begin // byte is starting -> start bit is 0
                   nxt_state = RCV;
                   start = 1'b1; end         // load frame, clear counters
               else
                   nxt_state = IDLE;
        RCV: begin
                    receiving = 1'b1;       // baud counter runs
                    if (finished) begin
                        nxt_state = IDLE;
                        set_rdy = 1'b1;    // stop bit sent
                    end else
                        nxt_state = RCV;    // stay in RCV until finished
                end
        default: nxt_state = IDLE;
    endcase
end

/*
SR_FF
*/
    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n)     // async rst
            rdy <= 1'b0;
        else if (start | clr_rdy)   // sync rst
            rdy <= 1'b0; 
        else if (set_rdy)   // sync set
            rdy <= 1'b1;
        else 
            rdy <= rdy;
    end

endmodule