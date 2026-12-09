module TwiddleROM #(
    parameter int DATA_WIDTH = 16,
    parameter int N          = 32,
    parameter bit FORWARD    = 1'b1
)
(
    input  logic clk,
    input  logic [$clog2(N)-2:0] addr,
    output logic signed [DATA_WIDTH-1:0] W_real, W_imag
);

    localparam int DEPTH = N / 2;

    logic signed [DATA_WIDTH-1:0] cos_rom [0:DEPTH-1];
    logic signed [DATA_WIDTH-1:0] sin_rom [0:DEPTH-1];

    initial begin
        for (int k = 0; k < DEPTH; k++) begin
            cos_rom[k] = twiddle_pkg::tw_cos(k, N, DATA_WIDTH);
            sin_rom[k] = twiddle_pkg::tw_sin(k, N, DATA_WIDTH);
        end
    end

    always_ff @(posedge clk) begin
        W_real <= cos_rom[addr];
        W_imag <= FORWARD ? -sin_rom[addr] : sin_rom[addr];
    end

endmodule
