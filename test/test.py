# SPDX-License-Identifier: Apache-2.0
# cocotb tests for the UPBC 8-cell cellular automaton (tt_um_upbc_ca8)

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge

PRESETS = {0: 30, 1: 90, 2: 110, 3: 45, 4: 54, 5: 150, 6: 184, 7: 22}


def ui(preset=0, run=1, seed=0, reseed=0, speed=0):
    return (preset & 7) | (run << 3) | (seed << 4) | (reseed << 5) | (speed << 6)


def step(cells, rule):
    """Reference model: one generation, 8 cells in a ring."""
    nxt = 0
    for i in range(8):
        left = (cells >> ((i + 1) % 8)) & 1
        centre = (cells >> i) & 1
        right = (cells >> ((i - 1) % 8)) & 1
        nxt |= ((rule >> (left * 4 + centre * 2 + right)) & 1) << i
    return nxt


async def start(dut, **kw):
    """10 us clock, reset, then release. Returns after the first falling edge."""
    data = kw.pop("data", 0)
    cocotb.start_soon(Clock(dut.clk, 10, "us").start())
    dut.ena.value = 1
    dut.ui_in.value = ui(**kw)
    dut.uio_in.value = data
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await FallingEdge(dut.clk)


async def check_run(dut, rule, seed, gens):
    cells = seed
    for g in range(gens):
        got = int(dut.uo_out.value)
        assert got == cells, f"rule {rule} gen {g}: got {got:08b}, expected {cells:08b}"
        cells = step(cells, rule)
        await FallingEdge(dut.clk)


@cocotb.test()
async def test_presets_single_cell(dut):
    dut._log.info("All 8 preset rules from a single centre cell")
    for p, rule in PRESETS.items():
        await start(dut, preset=p)
        await check_run(dut, rule, 0x10, 24)


@cocotb.test()
async def test_custom_rule(dut):
    dut._log.info("Custom rule byte on uio_in overrides the preset")
    for rule in (57, 129, 0xFF):
        await start(dut, preset=0, data=rule)
        await check_run(dut, rule, 0x10, 16)


@cocotb.test()
async def test_random_seed(dut):
    dut._log.info("Pseudo-random seed (LFSR) then rule 30")
    await start(dut, preset=0, seed=1)
    assert int(dut.uo_out.value) == 0xA5, "seed should be the LFSR reset value"
    await check_run(dut, 30, 0xA5, 20)


@cocotb.test()
async def test_pause_and_resume(dut):
    dut._log.info("RUN=0 freezes the pattern, RUN=1 continues")
    await start(dut, preset=1)
    await ClockCycles(dut.clk, 3)
    dut.ui_in.value = ui(preset=1, run=0)
    await ClockCycles(dut.clk, 2)
    frozen = int(dut.uo_out.value)
    await ClockCycles(dut.clk, 20)
    assert int(dut.uo_out.value) == frozen, "pattern changed while paused"
    dut.ui_in.value = ui(preset=1, run=1)
    await ClockCycles(dut.clk, 3)
    assert int(dut.uo_out.value) != frozen, "pattern did not resume"


@cocotb.test()
async def test_reseed(dut):
    dut._log.info("A rising edge on RESEED reloads the seed, even while paused")
    await start(dut, preset=1)
    await ClockCycles(dut.clk, 7)
    dut.ui_in.value = ui(preset=1, run=0)
    await ClockCycles(dut.clk, 2)
    dut.ui_in.value = ui(preset=1, run=0, reseed=1)
    await ClockCycles(dut.clk, 6)
    dut.ui_in.value = ui(preset=1, run=0, reseed=0)
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x10, f"expected seed 0x10, got {int(dut.uo_out.value):#04x}"


@cocotb.test()
async def test_speed_divider(dut):
    dut._log.info("SPEED=1 ticks every 16 clocks")
    await start(dut, preset=1, speed=1)
    changes, prev = 0, int(dut.uo_out.value)
    for _ in range(64):
        await FallingEdge(dut.clk)
        cur = int(dut.uo_out.value)
        if cur != prev:
            changes += 1
        prev = cur
    assert changes in (3, 4), f"expected about 4 changes in 64 clocks, saw {changes}"
