// True dual-port synchronous RAM (infers M10K on Cyclone V)
module dp_ram #(
   parameter int AW = 5,
   parameter int DW = 16,
   parameter bit OUT_REG = 1'b0
)(
   input  logic clk, we_a, we_b,
   input  logic [AW-1:0] addr_a, addr_b,
   input  logic [DW-1:0] din_a, din_b,
	output logic [DW-1:0] dout_a, dout_b
);
   (* ramstyle = "M10K, no_rw_check" *) logic [DW-1:0] mem [0:(1<<AW)-1];

	logic [DW-1:0] rd_a, rd_b;     // internal RAM read results
	
	always @(posedge clk) begin
		 if (we_a) begin
			  mem[addr_a] <= din_a;
			  rd_a        <= din_a;        // new data on same port
		 end else begin
			  rd_a        <= mem[addr_a];
		 end
	end

	always @(posedge clk) begin
		 if (we_b) begin
			  mem[addr_b] <= din_b;
			  rd_b        <= din_b;
		 end else begin
			  rd_b        <= mem[addr_b];
		 end
	end
	  // Connect RAM read result to the outputs (optional extra register stage)
	generate 
		if (OUT_REG) begin : g_outreg
			  always_ff @(posedge clk) begin
					dout_a <= rd_a;
					dout_b <= rd_b;
			  end
		 end else begin : g_noreg
			  assign dout_a = rd_a;
			  assign dout_b = rd_b;
		 end
	 endgenerate 
endmodule 