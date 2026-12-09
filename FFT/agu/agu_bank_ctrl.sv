module agu_bank_ctrl (
    input  logic level0,          // level[0]
    input  logic write_valid,
    input  logic done,

    output logic RWAddrEN,
    output logic Bank0WrEN,
    output logic Bank1WriteEN,
    output logic BankReadSelect
);
    assign RWAddrEN       = level0;
    assign Bank0WrEN      = write_valid &  level0;
    assign Bank1WriteEN   = write_valid & ~level0;
    assign BankReadSelect = level0 ^ done;
endmodule 