// Performs complex addition or subtraction; checks valid operations, includes pipelined outputs.

module ComplexAdder #(
    parameter int DATA_WIDTH = 8,
    parameter int RESULT_WIDTH = DATA_WIDTH + 1
)
(
    input logic clk, rst, valid_in,
    input logic subtract,

    input logic signed [DATA_WIDTH-1:0] A_real, A_imag,
    input logic signed [DATA_WIDTH-1:0] B_real, B_imag,

    output logic signed [RESULT_WIDTH-1:0] P_real, P_imag,
    output logic valid_output
);

    // Intermediate registers

    logic signed [RESULT_WIDTH-1:0] real_step2, imag_step2;

    always_ff @(posedge clk) begin

        if (rst) begin

            real_step2 <= '0;
            imag_step2 <= '0;

            valid_output <= 1'b0;

        end else begin

            // Addition / Subtraction

            if (subtract) begin

                real_step2 <= A_real - B_real;
                imag_step2 <= A_imag - B_imag;

            end else begin

                real_step2 <= A_real + B_real;
                imag_step2 <= A_imag + B_imag;

            end

            valid_output <= valid_in;

        end
    end

    assign P_real = real_step2;
    assign P_imag = imag_step2;

endmodule