// ============================================================================
// fft_demo_top.sv -- Board-level demo / self-test for fft_top  (DE10-Standard)
//
// What it does: generates a complex tone  x[n] = A*(cos(2*pi*k*n/32) - j*sin(...))
// whose frequency bin k you pick with the switches, runs it through the FFT,
// reads all 32 bins back, finds the largest one, and shows it on the LEDs.
// A correct FFT puts a single sharp peak (size 32*A) at bin k and ~0 elsewhere.
//
// INPUT SIGNAL: by default (USE_ROM = 0) the signal is the internally generated
// tone above.  Set USE_ROM = 1 to FFT your own 32 samples instead: they are read
// from two hex files (samples_re.hex / samples_im.hex, 32 lines each, 11-bit two's
// complement).  make_samples.py writes these files for any signal you like.
// In ROM mode PASS/FAIL is not used (there is no expected answer to compare to).
//
//   SW[4:0]   tone bin k (0..31), sampled when a run starts   (tone mode only)
//   SW[9:5]   spectrum viewer: which FFT bin to show on the HEX displays
//   KEY[0]    reset (active low)
//   KEY[1]    run again with the current switch setting (active low)
//
//   HEX5..4   bin number selected by SW[9:5]
//   HEX3..0   magnitude |re|+|im| of that bin, in hexadecimal
//
//   LEDR[4:0] bin number where the FFT found the peak (binary)
//   LEDR[5]   result ready
//   LEDR[6]   heartbeat (FPGA clocked and alive)
//   LEDR[7]   running
//   LEDR[8]   FAIL   (tone mode: peak in wrong bin, wrong size, or leakage)
//   LEDR[9]   PASS   (tone mode: peak at SW[4:0], size ~32000, others < 256)
//
// It runs once automatically after power-up / reset (with the switches as set),
// then again every time KEY[1] is pressed.  Flip the switches, press KEY[1], and
// LEDR[4:0] should follow SW[4:0].
//
// Demo assumes a 32-point FFT (AW = 5) with 11-bit input samples, A = 1000.
// Set the latency parameters to match your own BFU / twiddle ROM / memory.
// ============================================================================
module fft_demo #(
    parameter int AW          = 5,       // must be 5 for this demo
    parameter int DW          = 16,
    parameter int IN_W        = 11,
    parameter bit OUT_REG     = 1'b0,
    parameter int L_BFU       = 5,
    parameter int L_ROM       = 1,
    parameter int HOLD_MARGIN = 1,
    parameter bit USE_ROM     = 1'b0                   // 1 = FFT samples from samples_re.hex / samples_im.hex
)(
    input  logic        CLOCK_50,
    input  logic [3:0]  KEY,
    input  logic [9:0]  SW,
    output logic [9:0]  LEDR,
    output logic [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    localparam int N = 32;

    // ------------------------------------------------------------------
    // Power-on reset + key synchronizers
    // ------------------------------------------------------------------
    logic [3:0] por       = 4'd0;
    logic [1:0] rst_sync  = 2'b00;
    logic [1:0] key1_sync = 2'b11;
    logic       key1_prev = 1'b1;

    always_ff @(posedge CLOCK_50) begin
        if (por != 4'hF) por <= por + 4'd1;
        rst_sync  <= {rst_sync[0],  KEY[0]};
        key1_sync <= {key1_sync[0], KEY[1]};
        key1_prev <= key1_sync[1];
    end

    logic clr, key1_press;
    assign clr        = (por != 4'hF) || !rst_sync[1];
    assign key1_press = key1_prev && !key1_sync[1];

    // ------------------------------------------------------------------
    // Test tone: x[n] = A*(cos(th) - j sin(th)),  th = 2*pi*k*n/32,  A = 1000
    // With the paper's e^{+j2pi/N} transform this gives a single peak at bin k.
    // ------------------------------------------------------------------
    function automatic logic signed [10:0] sin_tab(input logic [4:0] i);
        case (i)
            5'd0 : sin_tab = 11'sd0;
            5'd1 : sin_tab = 11'sd195;
            5'd2 : sin_tab = 11'sd383;
            5'd3 : sin_tab = 11'sd556;
            5'd4 : sin_tab = 11'sd707;
            5'd5 : sin_tab = 11'sd831;
            5'd6 : sin_tab = 11'sd924;
            5'd7 : sin_tab = 11'sd981;
            5'd8 : sin_tab = 11'sd1000;
            5'd9 : sin_tab = 11'sd981;
            5'd10: sin_tab = 11'sd924;
            5'd11: sin_tab = 11'sd831;
            5'd12: sin_tab = 11'sd707;
            5'd13: sin_tab = 11'sd556;
            5'd14: sin_tab = 11'sd383;
            5'd15: sin_tab = 11'sd195;
            5'd16: sin_tab = 11'sd0;
            5'd17: sin_tab = -11'sd195;
            5'd18: sin_tab = -11'sd383;
            5'd19: sin_tab = -11'sd556;
            5'd20: sin_tab = -11'sd707;
            5'd21: sin_tab = -11'sd831;
            5'd22: sin_tab = -11'sd924;
            5'd23: sin_tab = -11'sd981;
            5'd24: sin_tab = -11'sd1000;
            5'd25: sin_tab = -11'sd981;
            5'd26: sin_tab = -11'sd924;
            5'd27: sin_tab = -11'sd831;
            5'd28: sin_tab = -11'sd707;
            5'd29: sin_tab = -11'sd556;
            5'd30: sin_tab = -11'sd383;
            5'd31: sin_tab = -11'sd195;
            default: sin_tab = 11'sd0;
        endcase
    endfunction

    function automatic logic signed [IN_W-1:0] tone_re(input logic [4:0] n, input logic [4:0] k);
        logic [4:0] idx;
        idx     = k * n;                          // (k*n) mod 32
        tone_re = IN_W'(sin_tab(idx + 5'd8));     // cos(x) = sin(x + 90 deg)
    endfunction

    function automatic logic signed [IN_W-1:0] tone_im(input logic [4:0] n, input logic [4:0] k);
        logic [4:0] idx;
        logic signed [10:0] s;
        idx     = k * n;
        s       = sin_tab(idx);
        tone_im = IN_W'(-s);
    endfunction

    function automatic logic [DW:0] absval(input logic signed [DW-1:0] v);
        logic signed [DW:0] ve;
        ve     = v;                               // sign-extend
        absval = ve[DW] ? -ve : ve;
    endfunction

    // ------------------------------------------------------------------
    // Optional user sample ROM (USE_ROM = 1)
    // ------------------------------------------------------------------
    logic signed [IN_W-1:0] rom_re [0:N-1];
    logic signed [IN_W-1:0] rom_im [0:N-1];
	 generate
    if (USE_ROM) begin : g_rom
        initial begin
            $readmemh("rea.hex", rom_re);   // literal names: Quartus rejects string parameters here
            $readmemh("imag.hex", rom_im);
        end
    end
	 endgenerate 

    // 7-segment decode (active low, HEX[6:0] = {g,f,e,d,c,b,a})
    function automatic logic [6:0] seg7(input logic [3:0] d);
        case (d)
            4'h0: seg7 = 7'b1000000;  4'h1: seg7 = 7'b1111001;
            4'h2: seg7 = 7'b0100100;  4'h3: seg7 = 7'b0110000;
            4'h4: seg7 = 7'b0011001;  4'h5: seg7 = 7'b0010010;
            4'h6: seg7 = 7'b0000010;  4'h7: seg7 = 7'b1111000;
            4'h8: seg7 = 7'b0000000;  4'h9: seg7 = 7'b0010000;
            4'hA: seg7 = 7'b0001000;  4'hB: seg7 = 7'b0000011;
            4'hC: seg7 = 7'b1000110;  4'hD: seg7 = 7'b0100001;
            4'hE: seg7 = 7'b0000110;  4'hF: seg7 = 7'b0001110;
        endcase
    endfunction

    // ------------------------------------------------------------------
    // FFT core
    // ------------------------------------------------------------------
    logic                   start, busy, done;
    logic                   load_valid = 1'b0;
    logic [AW-1:0]          load_addr  = '0;
    logic signed [IN_W-1:0] load_re    = '0;
    logic signed [IN_W-1:0] load_im    = '0;
    logic                   rd_en      = 1'b0;
    logic [AW-1:0]          rd_addr    = '0;
    logic                   rd_valid;
    logic signed [DW-1:0]   rd_re, rd_im;

    fft #(
        .AW(AW), .DW(DW), .IN_W(IN_W), .OUT_REG(OUT_REG),
        .L_BFU(L_BFU), .L_ROM(L_ROM), .HOLD_MARGIN(HOLD_MARGIN)
    ) u_fft (
        .CLOCK_50(CLOCK_50), .clr(clr),
        .start(start), .busy(busy), .done(done),
        .load_valid(load_valid), .load_addr(load_addr),
        .load_re(load_re), .load_im(load_im),
        .rd_en(rd_en), .rd_addr(rd_addr), .rd_valid(rd_valid),
        .rd_re(rd_re), .rd_im(rd_im)
    );

    // ------------------------------------------------------------------
    // Demo sequencer
    // ------------------------------------------------------------------
    typedef enum logic [3:0] {
        S_IDLE, S_LOAD, S_GAP, S_START, S_START2,
        S_WAIT, S_SETTLE, S_READ, S_DRAIN, S_SHOW
    } st_t;

    st_t          state        = S_IDLE;
    logic [5:0]   cnt          = '0;
    logic [4:0]   k0_l         = '0;      // tone bin used for this run
    logic         auto_pending = 1'b1;    // run once automatically after reset
    logic         start_r      = 1'b0;
    assign start = start_r;

    // result statistics
    logic [5:0]    cap_idx = '0;
    logic [DW+1:0] max_mag = '0;
    logic [4:0]    max_bin = '0;
    logic [DW+1:0] off_max = '0;

    logic [DW+1:0] mag;
    assign mag = absval(rd_re) + absval(rd_im);       // |re| + |im|

    // magnitude of every bin, for the HEX spectrum viewer
    logic [DW+1:0] mag_mem [0:N-1];
    logic [DW+1:0] view_mag = '0;
    always_ff @(posedge CLOCK_50) view_mag <= mag_mem[SW[9:5]];

    always_ff @(posedge CLOCK_50) begin
        start_r    <= 1'b0;
        load_valid <= 1'b0;
        rd_en      <= 1'b0;

        if (clr) begin
            state        <= S_IDLE;
            cnt          <= '0;
            auto_pending <= 1'b1;
        end else begin
            // ---- capture results as they stream out of the FFT ----
            if (rd_valid && cap_idx < 6'd32) begin
                mag_mem[cap_idx[4:0]] <= mag;
                if (mag > max_mag) begin
                    max_mag <= mag;
                    max_bin <= cap_idx[4:0];
                end
                if (cap_idx[4:0] != k0_l && mag > off_max)
                    off_max <= mag;
                cap_idx <= cap_idx + 6'd1;
            end

            case (state)
                S_IDLE, S_SHOW: begin
                    if (auto_pending || key1_press) begin
                        auto_pending <= 1'b0;
                        k0_l    <= SW[4:0];
                        cnt     <= '0;
                        cap_idx <= '0;
                        max_mag <= '0;
                        max_bin <= '0;
                        off_max <= '0;
                        state   <= S_LOAD;
                    end
                end

                // write 32 tone samples, one per clock, natural order
                S_LOAD: begin
                    load_valid <= 1'b1;
                    load_addr  <= cnt[4:0];
                    if (USE_ROM) begin
                        load_re <= rom_re[cnt[4:0]];
                        load_im <= rom_im[cnt[4:0]];
                    end else begin
                        load_re <= tone_re(cnt[4:0], k0_l);
                        load_im <= tone_im(cnt[4:0], k0_l);
                    end
                    cnt        <= cnt + 6'd1;
                    if (cnt == 6'd31) begin
                        cnt   <= '0;
                        state <= S_GAP;
                    end
                end

                S_GAP: begin                          // let the last writes land
                    cnt <= cnt + 6'd1;
                    if (cnt == 6'd5) begin cnt <= '0; state <= S_START; end
                end

                S_START:  begin start_r <= 1'b1; state <= S_START2; end
                S_START2: state <= S_WAIT;            // let the AGU leave its old state

                S_WAIT: if (done) begin cnt <= '0; state <= S_SETTLE; end

                S_SETTLE: begin
                    cnt <= cnt + 6'd1;
                    if (cnt == 6'd3) begin cnt <= '0; state <= S_READ; end
                end

                // read all 32 bins back-to-back
                S_READ: begin
                    rd_en   <= 1'b1;
                    rd_addr <= cnt[4:0];
                    cnt     <= cnt + 6'd1;
                    if (cnt == 6'd31) state <= S_DRAIN;
                end

                S_DRAIN: if (cap_idx == 6'd32) state <= S_SHOW;

                default: state <= S_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------------
    // PASS criteria: peak at the programmed bin, size ~ N*A = 32000,
    //                every other bin small (truncation noise only)
    // ------------------------------------------------------------------
    logic pass;
    assign pass = (max_bin == k0_l) &&
                  (max_mag >= 18'd28000) && (max_mag <= 18'd33000) &&
                  (off_max < 18'd256);

    // ------------------------------------------------------------------
    // LEDs
    // ------------------------------------------------------------------
    logic [24:0] hb = '0;
    always_ff @(posedge CLOCK_50) hb <= hb + 25'd1;

    logic show;
    assign show = (state == S_SHOW);

    assign LEDR[4:0] = show ? max_bin : 5'd0;
    assign LEDR[5]   = show;
    assign LEDR[6]   = hb[24];
    assign LEDR[7]   = (state != S_IDLE) && !show;
    assign LEDR[8]   = show && !USE_ROM && !pass;
    assign LEDR[9]   = show && !USE_ROM &&  pass;

    // spectrum viewer: bin number on HEX5..4, magnitude (hex) on HEX3..0
    assign HEX5 = show ? seg7({3'b000, SW[9]}) : 7'h7F;
    assign HEX4 = show ? seg7(SW[8:5])         : 7'h7F;
    assign HEX3 = show ? seg7(view_mag[15:12]) : 7'h7F;
    assign HEX2 = show ? seg7(view_mag[11:8])  : 7'h7F;
    assign HEX1 = show ? seg7(view_mag[7:4])   : 7'h7F;
    assign HEX0 = show ? seg7(view_mag[3:0])   : 7'h7F;

endmodule 