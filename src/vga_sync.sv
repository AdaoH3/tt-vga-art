/*
 * Copyright (c) 2026 Adao
 * SPDX-License-Identifier: Apache-2.0
 *
 * 640x480 @ 60 Hz VGA timing generator.
 * Expects a ~25.175 MHz pixel clock (25 MHz also works on most monitors).
 */

`default_nettype none

module vga_sync (
    input  wire        clk,
    input  wire        rst_n,
    output logic [9:0] hpos,        // 0..799, visible when < 640
    output logic [9:0] vpos,        // 0..524, visible when < 480
    output logic       hsync,       // active low
    output logic       vsync,       // active low
    output logic       display_on,  // high inside the 640x480 visible area
    output logic       frame_end    // one-cycle pulse on the last pixel of a frame
);

  // Horizontal timing (pixels)
  localparam int H_DISPLAY = 640;
  localparam int H_FRONT   = 16;
  localparam int H_SYNC    = 96;
  localparam int H_BACK    = 48;
  localparam int H_TOTAL   = H_DISPLAY + H_FRONT + H_SYNC + H_BACK;  // 800

  // Vertical timing (lines)
  localparam int V_DISPLAY = 480;
  localparam int V_FRONT   = 10;
  localparam int V_SYNC    = 2;
  localparam int V_BACK    = 33;
  localparam int V_TOTAL   = V_DISPLAY + V_FRONT + V_SYNC + V_BACK;  // 525

  logic line_end;
  assign line_end = (hpos == H_TOTAL - 1);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      hpos <= '0;
      vpos <= '0;
    end else if (line_end) begin
      hpos <= '0;
      vpos <= (vpos == V_TOTAL - 1) ? '0 : vpos + 1'b1;
    end else begin
      hpos <= hpos + 1'b1;
    end
  end

  assign frame_end  = line_end && (vpos == V_TOTAL - 1);
  assign hsync      = ~((hpos >= H_DISPLAY + H_FRONT) && (hpos < H_DISPLAY + H_FRONT + H_SYNC));
  assign vsync      = ~((vpos >= V_DISPLAY + V_FRONT) && (vpos < V_DISPLAY + V_FRONT + V_SYNC));
  assign display_on = (hpos < H_DISPLAY) && (vpos < V_DISPLAY);

endmodule
