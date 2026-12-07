#!/usr/bin/env python3
"""Bit-accurate Python model of art_engine.sv, used to preview the patterns
without a simulator and to cross-check Vivado's frame_<n>.ppm output.

    python3 tools/preview_model.py            # writes preview.png (all 8 patterns)
    python3 tools/preview_model.py --compare frame_0.ppm --ui 0x00 --t 0
"""
import argparse
import numpy as np
from PIL import Image

W, H = 640, 480


def render(ui, t, lfsr_seed=0xACE1):
    pat, pal = ui & 7, (ui >> 3) & 3
    mirror = (ui >> 6) & 1
    y, x = np.mgrid[0:H, 0:W].astype(np.int64)
    xs, ys = (x - 320) & 0x3FF, (y - 240) & 0x3FF
    dx = np.where(xs >> 9, ~xs & 0x1FF, xs & 0x1FF)
    dy = np.where(ys >> 9, ~ys & 0x1FF, ys & 0x1FF)
    px = (dx if mirror else x) & 0xFF
    py = (dy if mirror else y) & 0xFF
    t2 = (t << 1) & 0xFF
    zig = np.where((py >> 5) & 1, ~py & 0x1F, py & 0x1F)
    if pat == 0:
        c = (px ^ py) + t
    elif pat == 1:
        c = px + py + t2
    elif pat == 2:
        c = np.where((((px + t) ^ py) & 0x20) != 0, 0xC0 + t, 0x40 + t)
    elif pat == 3:
        c = (dx & 0xFF) + (dy & 0xFF) - t2
    elif pat == 4:
        c = np.where((px & ((py + t) & 0xFF)) == 0, px + t, 0)
    elif pat == 5:
        c = (px ^ t) + (py ^ (~t & 0xFF))
    elif pat == 6:
        c = px + (zig << 3) + t
    else:
        c = np.random.default_rng(lfsr_seed).integers(0, 256, (H, W))  # static: not bit-accurate
    c = c & 0xFF
    lvl = c >> 5
    lo = np.where(lvl >> 2, 3, lvl & 3)
    hi = np.where(lvl >> 2, lvl & 3, 0)
    peak = np.where(lvl == 7, 3, 0)
    if pal == 0:
        r, g, b = c >> 6, (c >> 4) & 3, (c >> 2) & 3
    elif pal == 1:
        r, g, b = lo, hi, peak
    elif pal == 2:
        r, g, b = peak, hi, lo
    else:
        r = g = b = c >> 6
    return (np.stack([r, g, b], -1) * 85).astype(np.uint8)


def read_ppm(path):
    tok = open(path).read().split()
    assert tok[0] == "P3"
    w, h = int(tok[1]), int(tok[2])
    return np.array(tok[4:], dtype=np.uint8).reshape(h, w, 3)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--compare")
    ap.add_argument("--ui", type=lambda s: int(s, 0), default=0)
    ap.add_argument("--t", type=int, default=0, help="frame counter value")
    ap.add_argument("-o", default="preview.png")
    a = ap.parse_args()
    if a.compare:
        sim, ref = read_ppm(a.compare), render(a.ui, a.t)
        bad = np.any(sim != ref, -1).sum()
        print(f"{bad} mismatching pixels" if bad else "MATCH")
    else:
        names = ["XOR field / direct", "Rainbow / fire", "Checker / ice", "Diamonds / fire",
                 "Sierpinski / direct", "Interference / ice, mirror", "Zigzag / direct", "XOR / fire, mirror"]
        uis = [0x00, 0x09, 0x12, 0x0B, 0x04, 0x55, 0x06, 0x48]
        sheet = Image.new("RGB", (4 * 320 + 5 * 8, 2 * 240 + 3 * 8), (24, 24, 24))
        for i, ui in enumerate(uis):
            img = Image.fromarray(render(ui, 37)).resize((320, 240), Image.NEAREST)
            sheet.paste(img, (8 + (i % 4) * 328, 8 + (i // 4) * 248))
        sheet.save(a.o)
        print("wrote", a.o)
