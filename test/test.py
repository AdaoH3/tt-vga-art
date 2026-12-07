# SPDX-FileCopyrightText: © 2026 Adao
# SPDX-License-Identifier: Apache-2.0
#
# Quick CI check for the VGA art engine. Runs at RTL and gate level, so it only
# looks at the top-level pins. It checks the horizontal sync timing over a few
# lines and that the colour pins are black during horizontal blanking.
# The full-frame, image-dumping test lives in vivado/tb_vga_art.sv.

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge

H_DISPLAY = 640
H_TOTAL = 800
H_SYNC = 96
H_SYNC_START = 656

COLOUR_MASK = 0b0111_0111  # R1 G1 B1 on uo[2:0], R0 G0 B0 on uo[6:4]


def hsync(dut):
    return (int(dut.uo_out.value) >> 7) & 1


def colour(dut):
    return int(dut.uo_out.value) & COLOUR_MASK


@cocotb.test()
async def test_hsync_timing(dut):
    dut._log.info("Start")
    clock = Clock(dut.clk, 40, unit="ns")  # 25 MHz pixel clock
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = 0b000_01_000  # XOR field, fire palette
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1

    assert int(dut.uio_oe.value) == 0, "bidirectional pins must stay inputs"

    # Find the start of an HSYNC pulse, sampling on falling edges
    await FallingEdge(dut.clk)
    while hsync(dut) == 0:
        await FallingEdge(dut.clk)
    while hsync(dut) == 1:
        await FallingEdge(dut.clk)

    # We are now at pixel H_SYNC_START of some line. Walk 3 full lines.
    h = H_SYNC_START
    for _ in range(3 * H_TOTAL):
        expected_hsync = 0 if H_SYNC_START <= h < H_SYNC_START + H_SYNC else 1
        assert hsync(dut) == expected_hsync, f"hsync wrong at h={h}"
        if h >= H_DISPLAY:
            assert colour(dut) == 0, f"colour not black in blanking at h={h}"
        h = (h + 1) % H_TOTAL
        await FallingEdge(dut.clk)

    dut._log.info("HSYNC timing and blanking OK")
