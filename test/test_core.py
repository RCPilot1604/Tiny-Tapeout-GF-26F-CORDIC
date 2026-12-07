import itertools
import random
from collections import deque

import cocotb
from cocotb.triggers import Timer

from cordic_reference import ITERATIONS, integer_rotation, signed


async def tick(core):
    await Timer(5, unit="ns")
    core.clk.value = 1
    await Timer(5, unit="ns")
    core.clk.value = 0
    await Timer(5, unit="ns")


async def reset_core(core):
    core.clk.value = 0
    core.rst.value = 1
    core.start.value = 0
    core.select.value = 0
    core.data_in.value = 0
    core.input_x.value = 0
    core.input_y.value = 0
    core.input_z.value = 0
    await tick(core)
    assert int(core.done.value) == 0
    core.rst.value = 0


def parser_outputs(core):
    return tuple(signed(int(port.value), 12)
                 for port in (core.parsed_x, core.parsed_y, core.parsed_z))


@cocotb.test()
async def parser_converts_every_byte_and_preserves_unselected_registers(dut):
    core = dut.core
    await reset_core(core)
    expected = [0, 0, 0]
    assert parser_outputs(core) == tuple(expected)

    for byte, select in itertools.product(range(256), (1, 2, 3)):
        core.data_in.value = byte
        core.select.value = select
        await tick(core)
        expected[select - 1] = signed(byte, 8) * (16 if select == 3 else 8)
        assert parser_outputs(core) == tuple(expected), (byte, select)

    core.select.value = 0
    core.data_in.value = 0xAA
    await tick(core)
    assert parser_outputs(core) == tuple(expected)
    core.rst.value = 1
    await Timer(5, unit="ns")
    assert parser_outputs(core) == tuple(expected)
    await reset_core(core)
    assert parser_outputs(core) == (0, 0, 0)


async def feed(core, sample):
    core.start.value = int(sample is not None)
    for port, code in zip((core.input_x, core.input_y, core.input_z), sample or (0, 0, 0)):
        port.value = code & 0xFFF
    await tick(core)


@cocotb.test()
async def core_streams_back_to_back_samples_and_propagates_bubbles(dut):
    core = dut.core
    await reset_core(core)
    endpoints = list(itertools.product((-512, 0, 512), repeat=2))
    samples = [(x, y, z) for x, y in endpoints for z in (-2048, -1024, 0, 1024, 2032, 2047)]
    randomizer = random.Random(260)
    samples.extend((randomizer.randint(-512, 512), randomizer.randint(-512, 512),
                    randomizer.randint(-2048, 2047)) for _ in range(256))
    stream = []
    for index, sample in enumerate(samples):
        stream.append(sample)
        if index >= 32 and index % 11 == 0:
            stream.extend((None, None))

    pending = deque([None] * (ITERATIONS - 1))
    last_result = None
    for cycle, sample in enumerate(stream + [None] * ITERATIONS):
        pending.append(sample)
        due = pending.popleft()
        await feed(core, sample)
        assert int(core.done.value) == int(due is not None), f"Core valid at cycle {cycle}"
        if due is not None:
            last_result = integer_rotation(*due)
        if last_result is not None:
            actual = tuple(signed(int(port.value), 12)
                           for port in (core.result_x, core.result_y, core.result_z))
            assert actual == last_result, (cycle, due, actual, last_result)

    # Reset flushes in-flight valid bits before their results can surface.
    for sample in samples[:3]:
        await feed(core, sample)
        assert int(core.done.value) == 0
    await reset_core(core)
    for _ in range(ITERATIONS):
        await feed(core, None)
        assert int(core.done.value) == 0
