/*
 * Copyright (c) 2026 Adao
 * SPDX-License-Identifier: Apache-2.0
 *
 * VGA generative art engine for Tiny Tapeout.
 * Output pinout matches the TinyVGA Pmod:
 *   uo[0] R1  uo[1] G1  uo[2] B1  uo[3] VSYNC
 *   uo[4] R0  uo[5] G0  uo[6] B0  uo[7] HSYNC
 */

`default_nettype none

module tt_um_adaoh3_vga_art (
    input  wire [7:0] ui_in,    // Dedicated inputs (see art_engine.sv for the control map)
    output wire [7:0] uo_out,   // Dedicated outputs (TinyVGA Pmod)
    input  wire [7:0] uio_in,   // IOs: Input path (unused)
    output wire [7:0] uio_out,  // IOs: Output path (unused)
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // pixel clock, 25.175 MHz
    input  wire       rst_n     // reset_n - low to reset
);

  logic [9:0] hpos, vpos;
  logic       hsync, vsync, display_on, frame_end;
  logic [1:0] r, g, b;

  vga_sync u_sync (
      .clk       (clk),
      .rst_n     (rst_n),
      .hpos      (hpos),
      .vpos      (vpos),
      .hsync     (hsync),
      .vsync     (vsync),
      .display_on(display_on),
      .frame_end (frame_end)
  );

  art_engine u_art (
      .clk       (clk),
      .rst_n     (rst_n),
      .hpos      (hpos),
      .vpos      (vpos),
      .display_on(display_on),
      .frame_end (frame_end),
      .ctrl      (ui_in),
      .r         (r),
      .g         (g),
      .b         (b)
  );

  // Register all outputs so the monitor sees clean, glitch-free edges.
  // Sync and colour are delayed by the same single cycle, so they stay aligned.
  logic [7:0] uo_q;

  always_ff @(posedge clk) begin
    if (!rst_n) uo_q <= 8'b1000_1000;  // syncs idle high, colour black
    else        uo_q <= {hsync, b[0], g[0], r[0], vsync, b[1], g[1], r[1]};
  end

  assign uo_out  = uo_q;
  assign uio_out = 8'h00;
  assign uio_oe  = 8'h00;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in, 1'b0};

endmodule
