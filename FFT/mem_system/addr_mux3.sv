// Registered 3:1 address mux: load addr / read addr / write addr
//   load_en = 1          -> load_addr
//   load_en = 0, wr_sel  -> wr_addr  (1) or rd_addr (0)
module addr_mux3 #(
   parameter int AW = 5
)(
	input  logic clk, load_en, wr_sel,
   input  logic [AW-1:0] load_addr, rd_addr, wr_addr, 
	output logic [AW-1:0] q
);
   always_ff @(posedge clk) begin
		if (load_en)      q <= load_addr;
      else if (wr_sel)  q <= wr_addr;
      else              q <= rd_addr;
   end
endmodule  