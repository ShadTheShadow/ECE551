module Auth_blk(
    input logic clk,
    input logic rst_n,
    input logic RX,
    input logic rider_off,

    output logic pwr_up
);

localparam G = 8'h47;
localparam S = 8'h53;

// UART signals
logic [7:0] rx_data;
logic rx_rdy, clr_rx_rdy;

// pwr_up SR signals
logic set_pwr_up, clr_pwr_up;

// auth matching signals
logic G_match, S_match;

// UART module

UART_rx rx_UART(
    .clk(clk),
    .rst_n(rst_n),
    .RX(RX),
    .rx_data(rx_data),
    .rdy(rx_rdy),
    .clr_rdy(clr_rx_rdy)
    );

// State Machine Definition
typedef enum logic [1:0] {WAIT, AUTH} state_t;

state_t state, nxt_state;

always_ff @(posedge clk) begin

    if (~rst_n) begin

        state <= WAIT;

    end else begin

        state <= nxt_state;

    end

end

assign G_match = (rx_data == G);
assign S_match = (rx_data == S);

// State Logic
always_comb begin

    set_pwr_up = 0;
    clr_pwr_up = 0;
    clr_rx_rdy = 0;

    case (state)

        WAIT: begin

            if (rider_off) begin

                // On rider_off, stop immediately

                clr_pwr_up = 1;
                nxt_state = WAIT;

            end else if (rx_rdy) begin

                // On UART recieve, authenticate

                clr_rx_rdy = 1;
                nxt_state = AUTH;

            end else begin

                // Else keep waiting

                nxt_state = WAIT;

            end

        end

        AUTH: begin

            nxt_state = WAIT;

            if (S_match) begin

                clr_pwr_up = 1;

            end else if (G_match) begin

                set_pwr_up = 1;

            end

        end

        default: nxt_state = WAIT;

    endcase

end

// SR-FF for pwr_up
always_ff @(posedge clk) begin

    if (!rst_n) begin

        pwr_up <= 0;

    end else begin

        if (clr_pwr_up) begin

            pwr_up <= 0;

        end else if (set_pwr_up) begin

            pwr_up <= 1;

        end

    end

end


endmodule