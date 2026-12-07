[![gds](../../workflows/gds/badge.svg)](../../actions/workflows/gds.yaml) [![docs](../../workflows/docs/badge.svg)](../../actions/workflows/docs.yaml) [![test](../../workflows/test/badge.svg)](../../actions/workflows/test.yaml) [![fpga](../../workflows/fpga/badge.svg)](../../actions/workflows/fpga.yaml)

# VGA Generative Art Engine (Tiny Tapeout, SystemVerilog)

**[View the chip layout (GDS viewer)](https://adaoh3.github.io/tt-vga-art/)** · [Datasheet](docs/info.md)

![Pattern preview](docs/preview.png)

These files go on top of a fresh copy of
[chipdiscover-verilog-template](https://github.com/chipfoundry/chipdiscover-verilog-template).
Delete the template's `src/project.v`, then copy these folders in, replacing any files that already exist.

```
src/vga_sync.sv               640x480@60 timing generator
src/art_engine.sv             patterns, palettes, frame counter
src/tt_um_adaoh3_vga_art.sv   Tiny Tapeout top level (TinyVGA Pmod pinout)
info.yaml                     Tiny Tapeout config (1x2 tiles, 25.175 MHz, SystemVerilog)
docs/info.md                  datasheet text, plus docs/preview.png
test/                         cocotb test the GitHub Action runs (RTL + gate level)
vivado/tb_vga_art.sv          full Vivado testbench, dumps frames as images
tools/preview_model.py        Python model: previews art, cross-checks Vivado output
tools/ppm_to_png.py           converts Vivado frame dumps to PNG + GIF
```

## Simulate in Vivado

1. Create a new RTL project (no board/part needed; any part is fine for simulation).
2. Add the three files in `src/` as design sources.
3. Add `vivado/tb_vga_art.sv` as a simulation source and set `tb_vga_art` as the simulation top.
4. Run Behavioral Simulation, then type `run all` in the Tcl console.
   It runs about 4M cycles. A healthy run ends with `Captured 8 frames, 0 errors` and `PASS`.
5. The images `frame_0.ppm` to `frame_7.ppm` are written to
   `<project>.sim/sim_1/behav/xsim/`. Convert them:
   `python3 tools/ppm_to_png.py <that folder>/frame_*.ppm`
6. Optional cross-check against the Python model (frame n is drawn with frame counter t = n + 1):
   `python3 tools/preview_model.py --compare frame_0.ppm --ui 0x00 --t 1`

Tcl-only alternative from the repo root:

```tcl
create_project -force vga_art ./vivado_proj
add_files {src/vga_sync.sv src/art_engine.sv src/tt_um_adaoh3_vga_art.sv}
add_files -fileset sim_1 vivado/tb_vga_art.sv
set_property top tb_vga_art [get_filesets sim_1]
launch_simulation
run all
```

## Controls

| Pin | Function |
|---|---|
| ui[2:0] | pattern (0 to 7) |
| ui[4:3] | palette: direct, fire, ice, mono |
| ui[5] | freeze |
| ui[6] | mirror / kaleidoscope |
| ui[7] | fast animation |
| uo[7:0] | TinyVGA Pmod: R1 G1 B1 VSYNC R0 G0 B0 HSYNC |
