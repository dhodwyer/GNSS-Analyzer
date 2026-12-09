module agu_tw_mask #(
    parameter int JW = 4,         // width of j (AW-1)
    parameter int SW = 3          // width of level
)(
    input  logic [JW-1:0] j,
    input  logic [SW-1:0] level,
    output logic [JW-1:0] tw
);
    logic [JW-1:0] mask;
    always_comb begin
        mask = {JW{1'b1}} << (JW - int'(level));
        tw   = j & mask;
    end 
endmodule 