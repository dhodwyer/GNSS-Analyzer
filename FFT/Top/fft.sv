module fft #(
    parameter int AW          = 5,       // log2(N):  5 -> 32-point FFT
    parameter int DW          = 16,      // internal data width (real and imag)
    parameter int IN_W        = 16,      // input sample width (sign-extended to DW)
    parameter bit OUT_REG     = 1'b0,    // fft_mem RAM output register
    parameter int L_BFU       = 5,       // BFU latency (inputs -> X/Y)
    parameter int L_ROM       = 1,       // twiddle ROM latency
    parameter int HOLD_MARGIN = 1        // extra flush clocks between levels
)(
    input  logic CLOCK_50, SW[0],  // synchronous clear

    // control 
    input  logic                  start,
    output logic                  busy,
    output logic                  done,

    // sample load (natural order) 
    input  logic                  load_valid,
    input  logic [AW-1:0]         load_addr,
    input  logic signed [IN_W-1:0] load_re,
    input  logic signed [IN_W-1:0] load_im,

    // result readout (natural order) 
    input  logic                  rd_en,
    input  logic [AW-1:0]         rd_addr,
    output logic                  rd_valid,
    output logic signed [DW-1:0]  rd_re,
    output logic signed [DW-1:0]  rd_im
);

    localparam int L_MEM = 3 + (OUT_REG ? 1 : 0);   // fft_mem read latency
    localparam int TW_W  = 16;                      // twiddle width (Q1.15)

    // synthesis translate_off
    initial begin
        if (IN_W > DW)
            $error("fft_top: IN_W (%0d) must be <= DW (%0d)", IN_W, DW);
        if (IN_W + AW > DW)
            $warning("fft_top: DW (%0d) < IN_W + AW (%0d): the FFT may overflow", DW, IN_W + AW);
    end
    // synthesis translate_on

    // Bit reversal of the load address
    function automatic logic [AW-1:0] bitrev(input logic [AW-1:0] a);
        logic [AW-1:0] r;
        for (int b = 0; b < AW; b++) r[b] = a[AW-1-b];
        return r;
    endfunction

    // Internal nets
    // AGU <-> memory
    logic [AW-1:0] ReadGAddr, ReadHAddr, WriteGAddr, WriteHAddr;
    logic          Bank0WrEN, Bank1WriteEN, RWAddrEN, BankReadSelect, LoadEnable;
    logic [AW-2:0] TwAddr;

    // memory <-> BFU
    logic [DW-1:0] G_real, G_imag, H_real, H_imag;
    logic [DW-1:0] Xr, Xi, Yr, Yi;

    // twiddle ROM -> BFU
    logic [TW_W-1:0] Wr, Wi;

    // load / readout port into fft_mem (one shared address bus)
    logic [AW-1:0] LoadDataAddr;
    logic [DW-1:0] Data_real_in, Data_imag_in;

    assign LoadDataAddr = load_valid ? bitrev(load_addr) : rd_addr;
    assign Data_real_in = DW'($signed(load_re));
    assign Data_imag_in = DW'($signed(load_im));

    // Address generation unit
    fft_agu #(
        .AW(AW), .L_MEM(L_MEM), .L_BFU(L_BFU), .L_ROM(L_ROM), .HOLD_MARGIN(HOLD_MARGIN)
    ) u_agu (
        .clk(CLOCK_50), .clr(clr), .start(start),
        .ReadGAddr(ReadGAddr),   .ReadHAddr(ReadHAddr),
        .WriteGAddr(WriteGAddr), .WriteHAddr(WriteHAddr),
        .Bank0WrEN(Bank0WrEN),   .Bank1WriteEN(Bank1WriteEN),
        .RWAddrEN(RWAddrEN),     .BankReadSelect(BankReadSelect),
        .LoadEnable(LoadEnable),
        .TwAddr(TwAddr),
        .busy(busy), .done(done)
    );

    // Ping-pong data memory
    mem_system #(.AW(AW), .DW(DW), .OUT_REG(OUT_REG)) u_mem (
        .clk(CLOCK_50),
        .LoadEnable(LoadEnable),
        .LoadDataWrite(load_valid),
        .Bank0WrEN(Bank0WrEN),
        .Bank1WriteEN(Bank1WriteEN),
        .RWAddrEN(RWAddrEN),
        .BankReadSelect(BankReadSelect),
        .Data_real_in(Data_real_in),
        .Data_imag_in(Data_imag_in),
        .LoadDataAddr(LoadDataAddr),
        .ReadGAddr(ReadGAddr),   .ReadHAddr(ReadHAddr),
        .WriteGAddr(WriteGAddr), .WriteHAddr(WriteHAddr),
        .Xr(Xr), .Xi(Xi), .Yr(Yr), .Yi(Yi),
        .G_real(G_real), .G_imag(G_imag),
        .H_real(H_real), .H_imag(H_imag)
    );

    // Twiddle factor ROM
    TwiddleROM u_rom (
        .clk(CLOCK_50),
        .addr(TwAddr),
        .W_real(Wr),
        .W_imag(Wi)
    );

    // Butterfly unit:  A = G,  B = H
    ButterflySwitch u_bfu (
        .clk(CLOCK_50),
        .A_real(G_real), .A_imag(G_imag),
        .B_real(H_real), .B_imag(H_imag),
        .W_real(Wr),     .W_imag(Wi),
        .X_real(Xr), .X_imag(Xi),
        .Y_real(Yr), .Y_imag(Yi)
    );

    // Readout: results come out of G; flag them L_MEM clocks after rd_en
    delay_line #(.W(1), .N(L_MEM)) u_dly_rdv (.clk(CLOCK_50), .d(rd_en), .q(rd_valid));

    assign rd_re = G_real;
    assign rd_im = G_imag;

endmodule 