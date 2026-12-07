#!/usr/bin/env python3
"""Convert Vivado's frame_<n>.ppm dumps to PNG and build an animated GIF.

    python3 tools/ppm_to_png.py path/to/xsim/frame_*.ppm
"""
import sys
from PIL import Image

frames = []
for path in sys.argv[1:]:
    img = Image.open(path).convert("RGB")
    out = path.rsplit(".", 1)[0] + ".png"
    img.save(out)
    frames.append(img)
    print("wrote", out)
if len(frames) > 1:
    frames[0].save("frames.gif", save_all=True, append_images=frames[1:], duration=600, loop=0)
    print("wrote frames.gif")
