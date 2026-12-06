module SPI_main(
    input clk,
    input rst_n,
    input wrt,
    input [15:0] wrt_data,
    input MISO,
    output reg SS_n,
    output reg SCLK,
    output logic MOSI,
    output [15:0] rd_data,
    output reg done
);

    // FSM control signals
    logic done15;
    logic shft;
    logic shft_imm;
    logic ld_SCLK;
    logic init;
    logic set_done;
    logic smpl;
    logic first_shft;

    
    logic [3:0] sclk_cnt;
    logic [3:0] bit_cnt;

    typedef enum logic [1:0] {WAIT, TRANSMIT, FINISH} state_t;

    state_t state, nxt_state;

    //State control
    always_ff @(posedge clk) begin
        if (!rst_n)
            state <= WAIT;
        else
            state <= nxt_state;
    end

    //FSM
    always_comb begin
        nxt_state = state;
        init = 1'b0;
        ld_SCLK = 1'b0; 
        shft = 1'b0;
        set_done  = 1'b0;

        case (state)
            WAIT: begin
                if (wrt) begin
                    init = 1'b1;
                    ld_SCLK = 1'b1;
                    nxt_state = TRANSMIT;
                end
            end
            TRANSMIT: begin
                shft = ((sclk_cnt == 4'b1111) && !first_shft) ||
                        shft_imm;

                if (done15)
                    nxt_state = FINISH;
            end
            FINISH: begin
                set_done = 1'b1;
                nxt_state = WAIT;
            end
            default: begin
                nxt_state = WAIT;
            end
        endcase
    end


    //Set-done logic
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            done <= 1'b0;
            SS_n <= 1'b1;
        end else begin
            if (init) begin
                done <= 1'b0;
                SS_n <= 1'b0;
            end else if (set_done) begin
                done <= 1'b1;
                SS_n <= 1'b1;
            end
        end
    end

    //Front porch logic
    always_ff @(posedge clk) begin
        if (!rst_n)
            first_shft <= 1'b1;
        else if (init)
            first_shft <= 1'b1;
        else if (state == TRANSMIT && sclk_cnt == 4'b1111)
            first_shft <= 1'b0;
    end


    //SCLK control
    localparam logic [3:0] sclk_start = 4'b1011;

    logic [3:0] w0;

    assign w0 = ld_SCLK ? sclk_start : (sclk_cnt + 1'b1);

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            SCLK <= 1'b1;
            sclk_cnt <= sclk_start;
        end
        else if (ld_SCLK) begin
            SCLK <= 1'b1;
            sclk_cnt <= sclk_start;
        end
        else if (state == TRANSMIT) begin
            SCLK <= w0[3];
            sclk_cnt <= w0;
        end
        else begin
            SCLK <= 1'b1;
        end
    end


    //assign blocks for smpl and shft_imm signagls
    assign smpl = (state == TRANSMIT) &&
                  (sclk_cnt == 4'b0111);

    assign shft_imm = (state == TRANSMIT) &&
                  (&bit_cnt) &&
                  (sclk_cnt == 4'b1000);



    logic MISO_smpl;

    //driving input to MSIO ff
    always_ff @(posedge clk) begin
        if (!rst_n)
            MISO_smpl <= 1'b0;
        else if (smpl)
            MISO_smpl <= MISO;
        else
            MISO_smpl <= MISO_smpl;
    end


    logic [15:0] shft_reg;
    logic [15:0] w2;

    //driving input to shft register FF
    always_comb begin
        if (init)
            w2 = wrt_data;
        else if (shft)
            w2 = {shft_reg[14:0], MISO_smpl};
        else
            w2 = shft_reg;
    end

    //Shift register ff
    always_ff @(posedge clk) begin
        if (!rst_n)
            shft_reg <= 16'h0000;
        else
            shft_reg <= w2;
    end

    //MOSI drive
    assign MOSI = shft_reg[15];
    

    assign rd_data = shft_reg;


    logic [3:0] w3, w4;

    //Bit counter
    assign w3 = shft ? (bit_cnt + 1'b1) : bit_cnt;
    assign w4 = init ? 4'b0000 : w3;

    always_ff @(posedge clk) begin
        if (!rst_n)
            bit_cnt <= 4'b0000;
        else
            bit_cnt <= w4;
    end

    assign done15 = shft && (&bit_cnt);

endmodule