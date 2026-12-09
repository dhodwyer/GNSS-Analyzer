module ButterflySwitch #(
    parameter int DATA_WIDTH = 8,
    parameter int PRODUCT_WIDTH = 2 * DATA_WIDTH,
    parameter int MULT_RESULT_WIDTH = PRODUCT_WIDTH + 1
)
(
    input logic clk, rst, valid_in,

    // Complex input A
    input logic signed [DATA_WIDTH-1:0] A_real, A_imag,

    // Complex input B
    input logic signed [DATA_WIDTH-1:0] B_real, B_imag,

    // Twiddle factor W
    input logic signed [DATA_WIDTH-1:0] W_real, W_imag,

    // Butterfly outputs
    output logic signed [DATA_WIDTH-1:0] X_real, X_imag,
    output logic signed [DATA_WIDTH-1:0] Y_real, Y_imag,

    output logic valid_output
);

    // Multiplier outputs
    logic signed [DATA_WIDTH-1:0] WB_real, WB_imag;
    logic mult_valid;

    // Four-cycle delay for input A
    logic signed [DATA_WIDTH-1:0] A_real_delay [0:3];
    logic signed [DATA_WIDTH-1:0] A_imag_delay [0:3];

    always_ff @(posedge clk) begin

        if (rst) begin

            for (integer i = 0; i < 4; i++) begin
                A_real_delay[i] <= '0;
                A_imag_delay[i] <= '0;
            end

        end else begin

            A_real_delay[0] <= A_real;
            A_imag_delay[0] <= A_imag;

            for (integer i = 1; i < 4; i++) begin
                A_real_delay[i] <= A_real_delay[i-1];
                A_imag_delay[i] <= A_imag_delay[i-1];
            end

        end
    end

    // Complex multiplication: WB = B * W

    ComplexMultiplication #(
        .DATA_WIDTH(DATA_WIDTH),
        .PRODUCT_WIDTH(PRODUCT_WIDTH),
        .RESULT_WIDTH(MULT_RESULT_WIDTH)
    ) multiplier (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .A_real(B_real),
        .A_imag(B_imag),
        .W_real(W_real),
        .W_imag(W_imag),
        .P_real(WB_real),
        .P_imag(WB_imag),
        .valid_output(mult_valid)
    );

    // Complex addition: X = A + WB

    ComplexAdder #(
        .DATA_WIDTH(DATA_WIDTH),
        .RESULT_WIDTH(DATA_WIDTH)
    ) adder (
        .clk(clk),
        .rst(rst),
        .valid_in(mult_valid),
        .subtract(1'b0),
        .A_real(A_real_delay[3]),
        .A_imag(A_imag_delay[3]),
        .B_real(WB_real),
        .B_imag(WB_imag),
        .P_real(X_real),
        .P_imag(X_imag),
        .valid_output()
    );

    // Complex subtraction: Y = A - WB

    ComplexAdder #(
        .DATA_WIDTH(DATA_WIDTH),
        .RESULT_WIDTH(DATA_WIDTH)
    ) subtractor (
        .clk(clk),
        .rst(rst),
        .valid_in(mult_valid),
        .subtract(1'b1),
        .A_real(A_real_delay[3]),
        .A_imag(A_imag_delay[3]),
        .B_real(WB_real),
        .B_imag(WB_imag),
        .P_real(Y_real),
        .P_imag(Y_imag),
        .valid_output(valid_output)
    );

endmodule