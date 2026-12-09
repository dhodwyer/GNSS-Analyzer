//Takes in two complex-valued numbers and multiplies them; also has valid op check

module ComplexMultiplication #(
    parameter int DATA_WIDTH = 8,
    parameter int PRODUCT_WIDTH = 2 * DATA_WIDTH,
    parameter int RESULT_WIDTH = PRODUCT_WIDTH + 1
)
(
    input logic clk, rst, valid_in,
    input logic signed [DATA_WIDTH-1:0] A_real, A_imag,
                                        W_real, W_imag,
    output logic signed [DATA_WIDTH-1:0] P_real, P_imag,
    output logic valid_output
);

    logic signed [PRODUCT_WIDTH-1:0] mult1, mult2,
                                     mult3, mult4;

    logic signed [RESULT_WIDTH-1:0] real_step2, imag_step2;

    //Intermediate registers
    logic signed [RESULT_WIDTH-1:0] real_step3, imag_step3;

    //Outputs
    logic signed [RESULT_WIDTH-1:0] real_step4, imag_step4;

    //Valid signal intermediary
    logic [3:0] valid_signal_intermediate;

    always_ff @(posedge clk) begin

        if (rst) begin

            //Initialize

            mult1 <= '0;
            mult2 <= '0;
            mult3 <= '0;
            mult4 <= '0;

            real_step2 <= '0;
            imag_step2 <= '0;

            real_step3 <= '0;
            imag_step3 <= '0;

            real_step4 <= '0;
            imag_step4 <= '0;

            valid_signal_intermediate <= '0;

        end else begin

            //Multiply:

            mult1 <= A_real * W_real;
            mult2 <= A_imag * W_imag;
            mult3 <= A_real * W_imag;
            mult4 <= A_imag * W_real;

            //Add & Subtract:

            real_step2 <= mult1 - mult2;
            imag_step2 <= mult3 + mult4;

            //Delay stage (recall CLK timing)

            real_step3 <= real_step2;
            imag_step3 <= imag_step2;

            //Outputs

            real_step4 <= real_step3;
            imag_step4 <= imag_step3;

            //Validity tracker

            valid_signal_intermediate <= {valid_signal_intermediate[2:0], valid_in};

        end
    end

    //This accomplishes truncation to the MSBs
    assign P_real = real_step4[2*DATA_WIDTH-2 : DATA_WIDTH-1];
    assign P_imag = imag_step4[2*DATA_WIDTH-2 : DATA_WIDTH-1];

    assign valid_output = valid_signal_intermediate[3];

endmodule
