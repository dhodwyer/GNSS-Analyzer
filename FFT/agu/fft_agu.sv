module fft_agu #(
    parameter int AW          = 5,
    parameter int L_MEM       = 3,
    parameter int L_BFU       = 5,
    parameter int L_ROM       = 1,
    parameter int HOLD_MARGIN = 1
)(
    input  logic          clk,
    input  logic          clr,
    input  logic          start,

    // to fft_mem
    output logic [AW-1:0] ReadGAddr,
    output logic [AW-1:0] ReadHAddr,
    output logic [AW-1:0] WriteGAddr,
    output logic [AW-1:0] WriteHAddr,
    output logic          Bank0WrEN,
    output logic          Bank1WriteEN,
    output logic          RWAddrEN,
    output logic          BankReadSelect,
    output logic          LoadEnable,

    // to twiddle ROM
    output logic [AW-2:0] TwAddr,

    // status
    output logic          busy,
    output logic          done
);
    localparam int LW        = (AW > 1) ? $clog2(AW) : 1;
    localparam int D_W       = L_MEM + L_BFU;
    localparam int TW_DELAY  = L_MEM - L_ROM;
    localparam int HOLD_CLKS = D_W + 1 + HOLD_MARGIN;

    // synthesis translate_off
    initial begin
        if (TW_DELAY < 0)
            $error("fft_agu: L_ROM (%0d) > L_MEM (%0d); twiddle would arrive late.", L_ROM, L_MEM);
        if (L_BFU < 1)
            $error("fft_agu: L_BFU must be >= 1");
    end
    // synthesis translate_on

    // ---- internal nets ----
    logic [AW-2:0] j;
    logic [LW-1:0] level;
    logic          run, rd_valid, write_valid;
    logic [AW-2:0] tw_pre;

    // ---- run control ----
    agu_ctrl #(.AW(AW), .HOLD_CLKS(HOLD_CLKS), .LW(LW)) u_ctrl (
        .clk(clk), .clr(clr), .start(start),
        .j(j), .level(level), .run(run), .load_en(LoadEnable), .done(done)
    );

    // ---- read addresses + twiddle address ----
    agu_addr_gen #(.AW(AW), .LW(LW)) u_addr (
        .clk(clk), .j(j), .level(level), .run(run),
        .ReadGAddr(ReadGAddr), .ReadHAddr(ReadHAddr),
        .tw_addr(tw_pre), .rd_valid(rd_valid)
    );

    // ---- alignment delays ----
    agu_write_align #(.AW(AW), .D_W(D_W), .TW_DELAY(TW_DELAY)) u_align (
        .clk(clk),
        .rd_g(ReadGAddr), .rd_h(ReadHAddr), .tw_pre(tw_pre), .rd_valid(rd_valid),
        .WriteGAddr(WriteGAddr), .WriteHAddr(WriteHAddr),
        .TwAddr(TwAddr), .write_valid(write_valid)
    );

    // ---- ping-pong control ----
    agu_bank_ctrl u_bank (
        .level0(level[0]), .write_valid(write_valid), .done(done),
        .RWAddrEN(RWAddrEN), .Bank0WrEN(Bank0WrEN),
        .Bank1WriteEN(Bank1WriteEN), .BankReadSelect(BankReadSelect)
    );

    assign busy = ~LoadEnable;
endmodule 