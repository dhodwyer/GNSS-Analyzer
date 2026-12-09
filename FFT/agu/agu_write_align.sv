module agu_write_align #(
    parameter int AW       = 5,
    parameter int D_W      = 8,
    parameter int TW_DELAY = 2
)(
    input  logic          clk,

    input  logic [AW-1:0] rd_g,
    input  logic [AW-1:0] rd_h,
    input  logic [AW-2:0] tw_pre,
    input  logic          rd_valid,

    output logic [AW-1:0] WriteGAddr,
    output logic [AW-1:0] WriteHAddr,
    output logic [AW-2:0] TwAddr,
    output logic          write_valid
);
    delay_line #(.W(AW-1), .N(TW_DELAY)) u_dly_tw (.clk(clk), .d(tw_pre),   .q(TwAddr));
    delay_line #(.W(AW),   .N(D_W))      u_dly_wg (.clk(clk), .d(rd_g),     .q(WriteGAddr));
    delay_line #(.W(AW),   .N(D_W))      u_dly_wh (.clk(clk), .d(rd_h),     .q(WriteHAddr));
    delay_line #(.W(1),    .N(D_W))      u_dly_wv (.clk(clk), .d(rd_valid), .q(write_valid));
endmodule 