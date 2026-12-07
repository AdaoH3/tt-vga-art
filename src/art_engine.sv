/*
 * Copyright (c) 2026 Adao
 * SPDX-License-Identifier: Apache-2.0
 *
 * Generative art engine: turns the current pixel position and a frame
 * counter into an RGB222 colour. Purely arithmetic (no frame buffer),
 * so it fits in a couple of Tiny Tapeout tiles.
 *
 * ctrl[2:0] pattern   0 XOR field      1 diagonal rainbow   2 checkerboard
 *                     3 diamond rings  4 Sierpinski         5 interference
 *                     6 zigzag wave    7 TV static
 * ctrl[4:3] palette   0 direct RGB     1 fire   2 ice   3 mono
 * ctrl[5]   freeze animation
 * ctrl[6]   mirror (kaleidoscope around the screen centre)
 * ctrl[7]   fast animation
 */

`default_nettype none

module art_engine (
    input  wire        clk,
    input  wire        rst_n,
    input  wire  [9:0] hpos,
    input  wire  [9:0] vpos,
    input  wire        display_on,
    input  wire        frame_end,
    input  wire  [7:0] ctrl,
    output logic [1:0] r,
    output logic [1:0] g,
    output logic [1:0] b
);

  // ---------------------------------------------------------------------------
  // Controls
  // ---------------------------------------------------------------------------
  logic [2:0] pattern_sel;
  logic [1:0] palette_sel;
  logic       freeze, mirror, fast;

  assign pattern_sel = ctrl[2:0];
  assign palette_sel = ctrl[4:3];
  assign freeze      = ctrl[5];
  assign mirror      = ctrl[6];
  assign fast        = ctrl[7];

  // ---------------------------------------------------------------------------
  // Time: frame counter, advanced once per frame
  // ---------------------------------------------------------------------------
  logic [7:0] t;

  always_ff @(posedge clk) begin
    if (!rst_n)                  t <= '0;
    else if (frame_end && !freeze) t <= t + (fast ? 8'd4 : 8'd1);
  end

  // Free-running 16-bit Galois LFSR for the static pattern
  logic [15:0] lfsr;

  always_ff @(posedge clk) begin
    if (!rst_n) lfsr <= 16'hACE1;
    else        lfsr <= {1'b0, lfsr[15:1]} ^ (lfsr[0] ? 16'hB400 : 16'h0000);
  end

  // ---------------------------------------------------------------------------
  // Coordinates
  // ---------------------------------------------------------------------------
  // Distance from the screen centre (320, 240). For negative offsets,
  // ~offset == -offset - 1, which is cheap and symmetric enough for art.
  logic [9:0] xs, ys;
  logic [8:0] dx, dy;

  assign xs = hpos - 10'd320;
  assign ys = vpos - 10'd240;
  assign dx = xs[9] ? ~xs[8:0] : xs[8:0];
  assign dy = ys[9] ? ~ys[8:0] : ys[8:0];

  logic [7:0] px, py;
  assign px = mirror ? dx[7:0] : hpos[7:0];
  assign py = mirror ? dy[7:0] : vpos[7:0];

  // Triangle wave of the row, used by the zigzag pattern
  logic [4:0] zig;
  assign zig = py[5] ? ~py[4:0] : py[4:0];

  // ---------------------------------------------------------------------------
  // Pattern generator: 8-bit "colour index" c
  // ---------------------------------------------------------------------------
  logic [7:0] c;

  always_comb begin
    case (pattern_sel)
      3'd0:    c = (px ^ py) + t;                                         // XOR field
      3'd1:    c = px + py + {t[6:0], 1'b0};                              // diagonal rainbow
      3'd2:    c = ((((px + t) ^ py) & 8'h20) != 8'd0) ? 8'hC0 + t : 8'h40 + t; // checkerboard
      3'd3:    c = dx[7:0] + dy[7:0] - {t[6:0], 1'b0};                    // diamond rings
      3'd4:    c = ((px & (py + t)) == 8'd0) ? px + t : 8'd0;             // Sierpinski
      3'd5:    c = (px ^ t) + (py ^ ~t);                                  // interference
      3'd6:    c = px + {zig, 3'b000} + t;                                // zigzag wave
      default: c = lfsr[7:0] ^ lfsr[15:8];                                // TV static
    endcase
  end

  // ---------------------------------------------------------------------------
  // Palette: c -> RGB222
  // ---------------------------------------------------------------------------
  logic [2:0] level;      // 8 brightness levels from the top bits of c
  logic [1:0] ramp_lo;    // 0,1,2,3,3,3,3,3
  logic [1:0] ramp_hi;    // 0,0,0,0,0,1,2,3
  logic       peak;       // brightest level

  assign level   = c[7:5];
  assign ramp_lo = level[2] ? 2'b11 : level[1:0];
  assign ramp_hi = level[2] ? level[1:0] : 2'b00;
  assign peak    = (level == 3'd7);

  logic [1:0] r_raw, g_raw, b_raw;

  always_comb begin
    case (palette_sel)
      2'd0: begin  // direct
        r_raw = c[7:6];
        g_raw = c[5:4];
        b_raw = c[3:2];
      end
      2'd1: begin  // fire: black -> red -> yellow -> white
        r_raw = ramp_lo;
        g_raw = ramp_hi;
        b_raw = {peak, peak};
      end
      2'd2: begin  // ice: black -> blue -> cyan -> white
        r_raw = {peak, peak};
        g_raw = ramp_hi;
        b_raw = ramp_lo;
      end
      default: begin  // mono
        r_raw = c[7:6];
        g_raw = c[7:6];
        b_raw = c[7:6];
      end
    endcase
  end

  // Colour must be black outside the visible area
  assign r = display_on ? r_raw : 2'b00;
  assign g = display_on ? g_raw : 2'b00;
  assign b = display_on ? b_raw : 2'b00;

endmodule
