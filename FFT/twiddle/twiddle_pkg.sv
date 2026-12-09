package twiddle_pkg;

    // All arithmetic is integer-only (no real types, no $sin/$cos), so it can
    // be evaluated at elaboration time.
    localparam longint SCALE     = 64'd1 << 30;   // working scale for sin/cos
    localparam longint PI_SCALE  = 64'd1 << 58;   // higher scale used only for pi

    // atan(1/x) * PI_SCALE using the Taylor series
    function longint atan_inv(input longint x);
        longint x2, t, sum, sgn;
        begin
            x2  = x * x;
            t   = PI_SCALE / x;
            sum = t;
            sgn = -1;
            for (int n = 1; n < 40; n++) begin
                t   = t / x2;
                sum = sum + sgn * (t / (2 * n + 1));
                sgn = -sgn;
            end
            atan_inv = sum;
        end
    endfunction

    // pi * SCALE via Machin: pi = 16*atan(1/5) - 4*atan(1/239)
    function longint pi_scaled();
        longint p;
        begin
            p = 16 * atan_inv(5) - 4 * atan_inv(239);
            pi_scaled = p >>> 28;                  // 2^58 -> 2^30
        end
    endfunction

    // cos(theta) and sin(theta) * SCALE for 0 <= theta <= pi/2 (theta scaled by SCALE)
    function longint cos_taylor(input longint theta);
        longint pw, sum, sgn;
        begin
            pw  = SCALE;
            sum = SCALE;
            sgn = 1;
            for (int j = 1; j < 40; j++) begin
                pw = (pw * theta / SCALE) / j;
                if (j % 2 == 0) begin
                    sgn = -sgn;
                    sum = sum + sgn * pw;
                end
            end
            cos_taylor = sum;
        end
    endfunction

    function longint sin_taylor(input longint theta);
        longint pw, sum, sgn;
        begin
            pw  = SCALE;
            sum = 0;
            sgn = 1;
            for (int j = 1; j < 40; j++) begin
                pw = (pw * theta / SCALE) / j;
                if (j % 2 == 1) begin
                    sum = sum + sgn * pw;
                    sgn = -sgn;
                end
            end
            sin_taylor = sum;
        end
    endfunction

    // Twiddle k of an N-point FFT, as a DATA_WIDTH-bit Q1.(DATA_WIDTH-1) word,
    // truncated (floor) and clamped to the largest positive value.
    // Valid for 0 <= k < N/2, N a power of two >= 4, DATA_WIDTH <= 32.
    function longint tw_cos(input int k, input int N, input int DATA_WIDTH);
        longint kk, theta, c, v, vmax;
        begin
            kk    = (k <= N/4) ? k : (N/2 - k);
            theta = (pi_scaled() * 2 * kk) / N;
            if (kk == 0)        c = SCALE;
            else if (kk == N/4) c = 0;
            else                c = cos_taylor(theta);
            if (k > N/4) c = -c;
            v    = (c <<< (DATA_WIDTH - 1)) >>> 30;
            vmax = (64'd1 << (DATA_WIDTH - 1)) - 1;
            tw_cos = (v > vmax) ? vmax : v;
        end
    endfunction

    function longint tw_sin(input int k, input int N, input int DATA_WIDTH);
        longint kk, theta, s, v, vmax;
        begin
            kk    = (k <= N/4) ? k : (N/2 - k);
            theta = (pi_scaled() * 2 * kk) / N;
            if (kk == 0)        s = 0;
            else if (kk == N/4) s = SCALE;
            else                s = sin_taylor(theta);
            v    = (s <<< (DATA_WIDTH - 1)) >>> 30;
            vmax = (64'd1 << (DATA_WIDTH - 1)) - 1;
            tw_sin = (v > vmax) ? vmax : v;
        end
    endfunction

endpackage
