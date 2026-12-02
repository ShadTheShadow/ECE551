////////////////
// UART_tx    //
////////////////
module UART_tx (
    input logic clk,
    input logic rst_n,          // active low async rst 
    output logic TX,            // serial data output 
    input logic trmt,           // asserted for 1 clock to initiate transmission
    input logic [7:0] tx_data,  // byte to transmite
    output logic tx_done         // asserted done transmitting. Stays high until next transmit
);

logic [8:0] tx_shft_reg;        // 9-bit shift register, static 1’b1 (line is high during idle)
logic [3:0] bit_cnt;            // 4-bit counter
logic [12:0] baud_cnt;          // 13-bit counter     
logic load, shift, transmitting, finished;

/*
Bit counter

10 bits in a frame to transmit
→ 4-bit counter
• Start from 0, increment every time we transmit a new bit
• Keep track of which bit so we know when the frame is done
*/
always_ff @(posedge clk)
    if (load)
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
• When enabled, keep counting from 0 to 5208
• Send out a signal every time the Baud period is reached
*/
always_ff @(posedge clk)
    if (load | shift)
        baud_cnt <= '0;
    else if (transmitting)
        baud_cnt <= baud_cnt +1; 

always_comb begin
  shift = 1'b0;     // default to avoid a latch
  if (transmitting && (baud_cnt == 13'd5208))
    shift = 1'b1;   // baud period reached
end

/*
Shift register 
*/
always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        tx_shft_reg <= '1; // high on idle, fill up extras with 1s
    else if (load)
        tx_shft_reg <= {tx_data, 1'b0}; // load data, start bit low
    else if (shift)
        tx_shft_reg <= {1'b1, tx_shft_reg[8:1]}; // shift data right 

assign TX = tx_shft_reg[0]; // [0] = TX

/*
FSM
*/
localparam IDLE  = 1'b0;
localparam TRANS = 1'b1;

logic state, nxt_state, set_done;

// state register
always_ff @(posedge clk, negedge rst_n)
    if (!rst_n)
        state <= IDLE;
    else
        state <= nxt_state;

// next state and output logic
always_comb begin
    nxt_state = IDLE;    // default outputs to avoid latches
    load = 1'b0;
    transmitting = 1'b0;
    set_done = 1'b0;
    case (state)
        IDLE: if (trmt) begin
                   nxt_state = TRANS;
                   load = 1'b1; end         // load frame, clear counters
               else
                   nxt_state = IDLE;
        TRANS: begin
                    transmitting = 1'b1;    // baud counter runs
                    if (finished) begin
                        nxt_state = IDLE;
                        set_done = 1'b1;    // stop bit sent
                    end else
                        nxt_state = TRANS;  // stay in TRANS until finished
                end
        default: nxt_state = IDLE;
    endcase
end

/*
SR_FF
*/
    always_ff @(posedge clk, negedge rst_n) begin
        if (!rst_n)     // async rst
            tx_done <= 1'b0;
        else if (load)   // sync rst
            tx_done <= 1'b0; 
        else if (set_done)   // sync set
            tx_done <= 1'b1;
        else 
            tx_done <= tx_done;
    end

endmodule