#!/usr/bin/env python3
"""Write samples_re.hex / samples_im.hex for fft_demo_top (USE_ROM = 1).

Edit signal() to whatever you like, run:  python3 make_samples.py
then put the two .hex files in your Quartus project folder.
Samples are 11-bit signed (-1024..1023); keep the peak below ~1000 so the
32-point FFT (which grows the data by up to 32x) stays inside 16 bits.
"""
import math

N = 32
IN_W = 11

def signal(n):
    """Return (real, imag) for sample n.  Default: two real cosines."""
    re = 500 * math.cos(2 * math.pi * 3 * n / N) + 250 * math.cos(2 * math.pi * 7 * n / N)
    im = 0.0
    return re, im

def to_hex(v):
    v = max(-(1 << (IN_W - 1)), min((1 << (IN_W - 1)) - 1, int(round(v))))
    return f"{v & ((1 << IN_W) - 1):03X}"

with open("samples_re.hex", "w") as fr, open("samples_im.hex", "w") as fi:
    for n in range(N):
        re, im = signal(n)
        fr.write(to_hex(re) + "\n")
        fi.write(to_hex(im) + "\n")
print("wrote samples_re.hex and samples_im.hex")
