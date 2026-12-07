/*
 * Vivado (xsim) testbench for tt_um_adaoh3_vga_art.
 *
 * What it does:
 *   1. Locks onto the VGA output by watching for the first VSYNC edge.
 *   2. Checks every single cycle that HSYNC/VSYNC match 640x480@60 timing
 *      and that the colour is black during blanking (self-checking).
 *   3. Captures NUM_FRAMES visible frames, each with different ui_in
 *      settings, and writes them as frame_<n>.ppm images.
 *
 * The images land in the xsim run directory, usually
 *   <project>.sim/sim_1/behav/xsim/
 * Convert them to PNG with tools/ppm_to_png.py, or open them in GIMP/IrfanView.
 *
 * Run with "run all". It simulates ~4M clock cycles (about 165 ms of sim time).
 */

`timescale 1ns / 1ps
`default_nettype none

module tb_vga_art;

  // 640x480@60 timing, must match vga_sync.sv
  localparam int H_DISP       = 640;
  localparam int V_DISP       = 480;
  localparam int H_TOTAL      = 800;
  localparam int V_TOTAL      = 525;
  localparam int H_SYNC_START = 656;
  localparam int H_SYNC_END   = 752;
  localparam int V_SYNC_START = 490;
  localparam int V_SYNC_END   = 492;

  // ui_in for each captured frame: {fast, mirror, freeze, palette[1:0], pattern[2:0]}
  localparam int NUM_FRAMES = 8;
  logic [7:0] frame_ui[NUM_FRAMES] = '{
      8'b000_00_000,  // 0: XOR field,       direct
      8'b000_01_001,  // 1: diagonal rainbow, fire
      8'b000_10_010,  // 2: checkerboard,     ice
      8'b000_01_011,  // 3: diamond rings,    fire
      8'b000_00_100,  // 4: Sierpinski,       direct
      8'b010_10_101,  // 5: interference,     ice, mirrored
      8'b000_00_110,  // 6: zigzag wave,      direct
      8'b010_01_000   // 7: XOR field,        fire, mirrored
  };

  // ---------------------------------------------------------------------------
  // DUT
  // ---------------------------------------------------------------------------
  logic       clk = 1'b0;
  logic       rst_n = 1'b0;
  logic       ena = 1'b1;
  logic [7:0] ui_in = 8'h00;
  logic [7:0] uio_in = 8'h00;
  wire  [7:0] uo_out, uio_out, uio_oe;

  always #20 clk = ~clk;  // 25 MHz (real board uses 25.175 MHz)

  tt_um_adaoh3_vga_art dut (
      .ui_in  (ui_in),
      .uo_out (uo_out),
      .uio_in (uio_in),
      .uio_out(uio_out),
      .uio_oe (uio_oe),
      .ena    (ena),
      .clk    (clk),
      .rst_n  (rst_n)
  );

  // Decode the TinyVGA Pmod pinout
  wire       hsync = uo_out[7];
  wire       vsync = uo_out[3];
  wire [1:0] r = {uo_out[0], uo_out[4]};
  wire [1:0] g = {uo_out[1], uo_out[5]};
  wire [1:0] b = {uo_out[2], uo_out[6]};

  // ---------------------------------------------------------------------------
  // Stimulus
  // ---------------------------------------------------------------------------
  initial begin
    ui_in = frame_ui[0];
    repeat (10) @(posedge clk);
    rst_n = 1'b1;
  end

  // Watchdog
  initial begin
    #(64'd400_000_000);
    $fatal(1, "Timeout: VGA output never produced %0d frames", NUM_FRAMES);
  end

  // ---------------------------------------------------------------------------
  // Monitor: sample on the falling edge so registered outputs are stable
  // ---------------------------------------------------------------------------
  bit locked  = 1'b0;
  bit vsync_q = 1'b1;
  int tb_h, tb_v;
  int frame   = -1;
  int fd      = 0;
  int errors  = 0;
  bit exp_hs, exp_vs;

  always @(negedge clk) begin
    if (rst_n) begin
      // The first VSYNC falling edge marks pixel (0, V_SYNC_START)
      if (!locked && vsync_q && !vsync) begin
        locked = 1'b1;
        tb_h   = 0;
        tb_v   = V_SYNC_START;
        $display("[%0t] Locked onto VSYNC", $time);
      end
      vsync_q = vsync;

      if (locked) begin
        // --- Timing check --------------------------------------------------
        exp_hs = !((tb_h >= H_SYNC_START) && (tb_h < H_SYNC_END));
        exp_vs = !((tb_v >= V_SYNC_START) && (tb_v < V_SYNC_END));
        if (hsync !== exp_hs || vsync !== exp_vs) begin
          errors++;
          if (errors <= 10)
            $error("Sync mismatch at h=%0d v=%0d: hsync=%b (exp %b) vsync=%b (exp %b)",
                   tb_h, tb_v, hsync, exp_hs, vsync, exp_vs);
        end

        // --- Frame start ---------------------------------------------------
        if (tb_h == 0 && tb_v == 0) begin
          frame++;
          if (frame == NUM_FRAMES) begin
            $display("Captured %0d frames, %0d errors", NUM_FRAMES, errors);
            if (errors == 0) $display("PASS");
            else $display("FAIL");
            $finish;
          end
          fd = $fopen($sformatf("frame_%0d.ppm", frame), "w");
          $fwrite(fd, "P3\n%0d %0d\n255\n", H_DISP, V_DISP);
          $display("[%0t] Capturing frame %0d with ui_in=%b", $time, frame, ui_in);
        end

        // --- Pixel capture / blanking check -------------------------------
        if (tb_h < H_DISP && tb_v < V_DISP) begin
          $fwrite(fd, "%0d %0d %0d\n", r * 85, g * 85, b * 85);
          if (tb_h == H_DISP - 1 && tb_v == V_DISP - 1) $fclose(fd);
        end else if ({r, g, b} !== 6'b0) begin
          errors++;
          if (errors <= 10) $error("Colour not black during blanking at h=%0d v=%0d", tb_h, tb_v);
        end

        // --- Change settings during vertical blanking ----------------------
        if (tb_h == 0 && tb_v == V_DISP && frame + 1 < NUM_FRAMES) ui_in = frame_ui[frame+1];

        // --- Advance expected position ------------------------------------
        if (tb_h == H_TOTAL - 1) begin
          tb_h = 0;
          tb_v = (tb_v == V_TOTAL - 1) ? 0 : tb_v + 1;
        end else begin
          tb_h++;
        end
      end
    end
  end

endmodule
