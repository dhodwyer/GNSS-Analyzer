/* 
	This is the top level memory block module. There are two used in the "ping pong" schema. This module takes in the inputs and write/reads.
	It instantiates all sub modules and then multiplexes the outputs 
*/

module mem_system #(
    parameter int AW = 5,    // address width
    parameter int DW = 16,   // data width for reals and imag
    parameter bit OUT_REG = 1'b0  // 1 = RAM output register (paper's 2-clock RAM)
)(
    input  logic          clk,

    // enables 
    input logic LoadEnable, LoadDataWrite, Bank0WrEN, Bank1WriteEN, RWAddrEN, BankReadSelect,
		/*
			LoadEnable: 1 = load / readout mode (idle FFT)
			LoadDataWrite: write strobe for loading bank 0
			Bank0WrEN: write enable when bank 0 is dest.
			Bank1WriteEN: write enable when bank 1 is dest.
			RWAddrEN: 1 = bank 0 uses write addrs (bank 1 uses the inverse)
			BankReadSelect: BankReadSelect,  // 0 = bank 0 -> BFU, 1 = bank 1 -> BFU
		*/
    //load and read
    input logic [DW-1:0] Data_real_in, Data_imag_in,
    input logic [AW-1:0] LoadDataAddr,    // load write addr AND readout addr

    // adresses from the AGU
    input logic [AW-1:0] ReadGAddr, ReadHAddr,
    input logic [AW-1:0] WriteGAddr, WriteHAddr,  // already delayed by BFU latency

    // results of the BFU block
    input logic [DW-1:0] Xr, Xi, Yr, Yi,

    // outputs
    output logic [DW-1:0] G_real, G_imag, H_real, H_imag
);

    // Bank 1 must do the opposite of bank 0 (one reads while the other writes)
    logic rw_bank1;
    assign rw_bank1 = ~RWAddrEN;

    // RAM address buses (after address muxes)
    logic [AW-1:0] addr_a0, addr_b0, addr_a1, addr_b1;

    // RAM write-data buses
    logic [DW-1:0] data_a0_r, data_a0_i;   // bank 0 port A (load mux / X)
    logic [DW-1:0] data_a1_r, data_a1_i;   // bank 1 port A (delayed X)
    logic [DW-1:0] data_b_r,  data_b_i;    // port B, both banks (delayed Y)

    // RAM write enables
    logic we_a0, we_b0;                    // bank 0 port A / port B
    logic we_1;                            // bank 1, both ports

    // RAM read outputs
    logic [DW-1:0] 	q_a0_r, q_a0_i, q_b0_r, q_b0_i,   // bank 0
							q_a1_r, q_a1_i, q_b1_r, q_b1_i;   // bank 1
							
    // Address muxes
    //   port A: 3:1 (LoadDataAddr / ReadGAddr / WriteGAddr)
    //   port B: 2:1 (ReadHAddr / WriteHAddr)
    addr_mux3 #(.AW(AW)) u_amux_a0 (.clk(clk), .load_en(LoadEnable), .wr_sel(RWAddrEN), .load_addr(LoadDataAddr), .rd_addr(ReadGAddr), .wr_addr(WriteGAddr), .q(addr_a0));
    sync_mux2 #(.W(AW)) u_amux_b0 (.clk(clk), .sel(RWAddrEN), .d0(ReadHAddr), .d1(WriteHAddr), .q(addr_b0));
    addr_mux3 #(.AW(AW)) u_amux_a1 (.clk(clk), .load_en(LoadEnable), .wr_sel(rw_bank1), .load_addr(LoadDataAddr), .rd_addr(ReadGAddr), .wr_addr(WriteGAddr), .q(addr_a1));
    sync_mux2 #(.W(AW)) u_amux_b1 (.clk(clk), .sel(rw_bank1), .d0(ReadHAddr), .d1(WriteHAddr), .q(addr_b1));
	 
    // Bank 0 port A write-data muxes: load data vs. BFU X output
    sync_mux2 #(.W(DW)) u_dmux_a0_r (.clk(clk), .sel(LoadEnable), .d0(Xr), .d1(Data_real_in), .q(data_a0_r));
    sync_mux2 #(.W(DW)) u_dmux_a0_i (.clk(clk), .sel(LoadEnable), .d0(Xi), .d1(Data_imag_in), .q(data_a0_i));

    // Delays that match the 1-clock mux latency on the other paths
    // Bank 1 port A data: delayed X (no mux needed, bank 1 is never loaded)
    delay_line #(.W(DW), .N(1)) u_dly_xr (.clk(clk), .d(Xr), .q(data_a1_r));
    delay_line #(.W(DW), .N(1)) u_dly_xi (.clk(clk), .d(Xi), .q(data_a1_i));

    // Port B data (shared by both banks): delayed Y
    delay_line #(.W(DW), .N(1)) u_dly_yr (.clk(clk), .d(Yr), .q(data_b_r));
    delay_line #(.W(DW), .N(1)) u_dly_yi (.clk(clk), .d(Yi), .q(data_b_i));

    // Write enables
    // Bank 0 port A: muxed between FFT write enable and load strobe
    sync_mux2 #(.W(1)) u_wemux_a0 (.clk(clk), .sel(LoadEnable), .d0(Bank0WrEN), .d1(LoadDataWrite), .q(we_a0));

    // Bank 0 port B: delayed FFT write enable only (never written during load)
    delay_line #(.W(1), .N(1)) u_dly_we_b0 (.clk(clk), .d(Bank0WrEN), .q(we_b0));

    // Bank 1, both ports: delayed FFT write enable
    delay_line #(.W(1), .N(1)) u_dly_we_1  (.clk(clk), .d(Bank1WriteEN), .q(we_1));

    // Memory bank 0  (real RAM + imag RAM)
    dp_ram #(.AW(AW), .DW(DW), .OUT_REG(OUT_REG)) u_ram_b0_re (.clk(clk), .we_a(we_a0), .addr_a(addr_a0), .din_a(data_a0_r), .dout_a(q_a0_r), .we_b(we_b0), .addr_b(addr_b0), .din_b(data_b_r),   .dout_b(q_b0_r));
    dp_ram #(.AW(AW), .DW(DW), .OUT_REG(OUT_REG)) u_ram_b0_im (.clk(clk), .we_a(we_a0), .addr_a(addr_a0), .din_a(data_a0_i), .dout_a(q_a0_i), .we_b(we_b0), .addr_b(addr_b0), .din_b(data_b_i),   .dout_b(q_b0_i));

    // Memory bank 1  (real RAM + imag RAM)
    dp_ram #(.AW(AW), .DW(DW), .OUT_REG(OUT_REG)) u_ram_b1_re (.clk(clk), .we_a(we_1),  .addr_a(addr_a1), .din_a(data_a1_r), .dout_a(q_a1_r), .we_b(we_1),  .addr_b(addr_b1), .din_b(data_b_r),   .dout_b(q_b1_r));

    dp_ram #(.AW(AW), .DW(DW), .OUT_REG(OUT_REG)) u_ram_b1_im (.clk(clk), .we_a(we_1),  .addr_a(addr_a1), .din_a(data_a1_i), .dout_a(q_a1_i), .we_b(we_1),  .addr_b(addr_b1), .din_b(data_b_i),   .dout_b(q_b1_i));

    // Output muxes: BankReadSelect 0 = bank 0, 1 = bank 1
    //   G = port A outputs, H = port B outputs
    sync_mux2 #(.W(DW)) u_omux_g_re (.clk(clk), .sel(BankReadSelect), .d0(q_a0_r), .d1(q_a1_r), .q(G_real));
    sync_mux2 #(.W(DW)) u_omux_g_im (.clk(clk), .sel(BankReadSelect), .d0(q_a0_i), .d1(q_a1_i), .q(G_imag));
    sync_mux2 #(.W(DW)) u_omux_h_re (.clk(clk), .sel(BankReadSelect), .d0(q_b0_r), .d1(q_b1_r), .q(H_real));
    sync_mux2 #(.W(DW)) u_omux_h_im (.clk(clk), .sel(BankReadSelect), .d0(q_b0_i), .d1(q_b1_i), .q(H_imag));
endmodule
	