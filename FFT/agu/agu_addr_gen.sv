module agu_addr_gen #(
    parameter int AW = 5,
    parameter int LW = (AW > 1) ? $clog2(AW) : 1
)(
    input  logic            clk,
    input  logic [AW-2:0]   j,
    input  logic [LW-1:0]   level,
    input  logic            run,

    output logic [AW-1:0]   ReadGAddr,
    output logic [AW-1:0]   ReadHAddr,
    output logic [AW-2:0]   tw_addr,
    output logic            rd_valid
);
    logic [AW-1:0] g_c, h_c;
    logic [AW-2:0] tw_c;

    agu_rotl #(.W(AW), .SW(LW)) u_rot_g (.x({j, 1'b0}), .s(level), .y(g_c));
    agu_rotl #(.W(AW), .SW(LW)) u_rot_h (.x({j, 1'b1}), .s(level), .y(h_c));

    agu_tw_mask #(.JW(AW-1), .SW(LW)) u_tw (.j(j), .level(level), .tw(tw_c));

    always_ff @(posedge clk) begin
        ReadGAddr <= g_c;
        ReadHAddr <= h_c;
        tw_addr   <= tw_c;
        rd_valid  <= run;
    end
endmodule
