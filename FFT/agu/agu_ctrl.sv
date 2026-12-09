module agu_ctrl #(
    parameter int AW        = 5,                          // log2(N)
    parameter int HOLD_CLKS = 10,                         // flush hold length
    parameter int LW        = (AW > 1) ? $clog2(AW) : 1   // derived: level width
)(
    input  logic            clk,
    input  logic            clr,
    input  logic            start,

    output logic [AW-2:0]   j,          // butterfly counter
    output logic [LW-1:0]   level,      // FFT level
    output logic            run,        // sweeping butterflies
    output logic            load_en,    // idle or done: memory free for load/readout
    output logic            done
);
    localparam int J_W    = AW - 1;
    localparam int LEVELS = AW;
    localparam int HC_W   = $clog2(HOLD_CLKS + 1);

    typedef enum logic [1:0] {S_IDLE, S_RUN, S_HOLD, S_DONE} state_t;
    state_t state;

    logic [HC_W-1:0] hold_cnt;

    always_ff @(posedge clk) begin
        if (clr) begin
            state    <= S_IDLE;
            j        <= '0;
            level    <= '0;
            hold_cnt <= '0;
        end else begin
            case (state)
                S_IDLE, S_DONE: begin
                    if (start) begin
                        state    <= S_RUN;
                        j        <= '0;
                        level    <= '0;
                        hold_cnt <= '0;
                    end
                end

                S_RUN: begin
                    if (j == {J_W{1'b1}}) begin       // last butterfly of the level
                        state    <= S_HOLD;
                        j        <= '0;
                        hold_cnt <= '0;
                    end else begin
                        j <= j + 1'b1;
                    end
                end

                S_HOLD: begin
                    if (hold_cnt == HC_W'(HOLD_CLKS - 1)) begin
                        if (level == LW'(LEVELS - 1)) begin
                            state <= S_DONE;
                        end else begin
                            state <= S_RUN;
                            level <= level + 1'b1;
                            j     <= '0;
                        end
                    end else begin
                        hold_cnt <= hold_cnt + 1'b1;
                    end
                end
            endcase
        end
    end

    assign run     = (state == S_RUN);
    assign load_en = (state == S_IDLE) || (state == S_DONE);
    assign done    = (state == S_DONE);
endmodule