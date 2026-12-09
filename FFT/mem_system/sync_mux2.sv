// Registered 2:1 mux (1-clock latency)
module sync_mux2 #(
   parameter int W = 16
)(
	input  logic clk, sel,
   input  logic [W-1:0] d0, d1, 
	output logic [W-1:0] q
);
   always_ff @(posedge clk) q <= sel ? d1 : d0;
endmodule 