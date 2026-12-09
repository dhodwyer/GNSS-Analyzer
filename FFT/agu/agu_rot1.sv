module agu_rotl #(
    parameter int W  = 5,
    parameter int SW = 3          // width of the shift amount
)(
    input  logic [W-1:0]  x,
    input  logic [SW-1:0] s,
    output logic [W-1:0]  y
);
    logic [2*W-1:0] t;
    always_comb begin
        t = {x, x} << s;
        y = t[2*W-1:W];
    end
endmodule
