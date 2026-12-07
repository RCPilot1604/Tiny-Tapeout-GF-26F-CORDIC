# SPDX-License-Identifier: Apache-2.0

import itertools
import math
import random

import cocotb
from cocotb.triggers import Timer

from cordic_reference import COORDINATE_SCALE, GAIN, ITERATIONS, integer_rotation, signed


IDLE, LOAD_X, LOAD_Y, LOAD_ANGLE, START, READ = range(6)
DONE = 1 << 4
BUSY = 1 << 5


def check_status(dut, expected):
    assert int(dut.uio_oe.value) == (DONE | BUSY)
    assert int(dut.uio_out.value) == expected


async def command(dut, opcode, value=0, *, clock=True):
    dut.uio_in.value = opcode
    dut.ui_in.value = value & 0xFF
    await Timer(50, unit="ns")
    if clock:
        dut.clk.value = 1
        await Timer(50, unit="ns")
        dut.clk.value = 0
        await Timer(50, unit="ns")


async def reset(dut):
    dut.ena.value = 1
    dut.clk.value = 0
    dut.rst_n.value = 0
    await command(dut, IDLE)
    check_status(dut, 0)
    dut.rst_n.value = 1
    await command(dut, IDLE, clock=False)


async def load(dut, x, y, theta):
    await command(dut, LOAD_X, x)
    await command(dut, LOAD_Y, y)
    await command(dut, LOAD_ANGLE, theta)


async def finish(dut):
    # START was the first pipeline edge. The next seven advance the result.
    for _ in range(ITERATIONS - 2):
        await command(dut, IDLE)
        check_status(dut, BUSY)
    await command(dut, IDLE)
    check_status(dut, DONE)


async def read_result(dut, order=(0, 1, 2)):
    result_bytes = [0] * 3
    for selector in order:
        await command(dut, READ, selector, clock=False)
        result_bytes[selector] = int(dut.uo_out.value)
    packed = int.from_bytes(result_bytes, "little")
    return signed(packed, 12), signed(packed >> 12, 12)


def expected_result(x, y, theta):
    return integer_rotation(x * 8, y * 8, theta * 16)[:2]


@cocotb.test()
async def host_requires_fresh_operands_and_holds_result(dut):
    await reset(dut)
    await command(dut, READ, 1, clock=False)
    assert int(dut.uo_out.value) == 0

    # All seven proper subsets must reject START.
    for mask in range(7):
        await reset(dut)
        for index, opcode in enumerate((LOAD_X, LOAD_Y, LOAD_ANGLE)):
            if mask & (1 << index):
                await command(dut, opcode, -32)
        await command(dut, START)
        check_status(dut, 0)

    # Commands with the same low bits as loads must leave operands alone.
    await reset(dut)
    await command(dut, LOAD_ANGLE, 0)
    for opcode in (READ, 6, 7):
        await command(dut, opcode, 127)
    await command(dut, START)
    check_status(dut, 0)
    await command(dut, LOAD_Y, -64)
    await command(dut, LOAD_X, 31)
    await command(dut, LOAD_X, 0)
    await command(dut, START)
    check_status(dut, BUSY)

    # These commands clock the pipeline during a running transaction.
    for opcode in (IDLE, START, READ, 6, 7, IDLE):
        await command(dut, opcode, 63)
        check_status(dut, BUSY)
        assert int(dut.uo_out.value) == 0
    await command(dut, IDLE)
    check_status(dut, DONE)
    expected = expected_result(0, -64, 0)
    assert await read_result(dut, (2, 0, 1)) == expected
    await command(dut, READ, 3, clock=False)
    assert int(dut.uo_out.value) == 0

    # DONE falls on the next clock, and the result stays readable.
    for _ in range(2 * ITERATIONS):
        await command(dut, IDLE)
        check_status(dut, 0)
    await command(dut, START)
    check_status(dut, 0)
    assert await read_result(dut) == expected

    # A new transaction needs all three fresh operands.
    await command(dut, LOAD_X, -64)
    await command(dut, START)
    check_status(dut, 0)
    await command(dut, LOAD_Y, 64)
    await command(dut, LOAD_ANGLE, -128)
    await command(dut, START)
    check_status(dut, BUSY)
    assert await read_result(dut) == expected
    await finish(dut)
    assert await read_result(dut) == expected_result(-64, 64, -128)


@cocotb.test()
async def host_streams_vectors_with_one_cycle_done_pulses(dut):
    await reset(dut)
    vectors = ((64, 11, 64), (-41, -64, -128), (0, 32, 127),
               (-19, 64, 0), (3, -41, -1))
    commands = (LOAD_X, LOAD_Y, LOAD_ANGLE, START)
    writes = [(opcode, value) for vector in vectors
              for opcode, value in zip(commands, (*vector, 0))]
    pending = {}
    last_result = None

    for edge, (opcode, value) in enumerate(writes + [(IDLE, 0)] * ITERATIONS):
        if opcode == START:
            vector = vectors[edge // len(commands)]
            pending[edge + ITERATIONS - 1] = expected_result(*vector)
        completed = pending.pop(edge, None)

        await command(dut, opcode, value)
        check_status(dut, (BUSY if pending else 0) | (DONE if completed is not None else 0))
        if completed is not None:
            last_result = completed
        if last_result is not None:
            assert await read_result(dut) == last_result, f"readback at edge {edge}"


@cocotb.test()
async def reset_flushes_in_flight_rotation_and_enable_gates_commands(dut):
    await reset(dut)
    await load(dut, 64, -64, 127)
    await command(dut, START)
    check_status(dut, BUSY)
    await load(dut, 0, 32, 64)
    await command(dut, START)
    check_status(dut, BUSY)
    dut.rst_n.value = 0
    await command(dut, IDLE, clock=False)
    check_status(dut, BUSY)
    await reset(dut)
    for _ in range(2 * ITERATIONS):
        await command(dut, IDLE)
        check_status(dut, 0)
    await command(dut, START)
    check_status(dut, 0)

    dut.ena.value = 0
    await load(dut, -64, 64, -128)
    await command(dut, START)
    check_status(dut, 0)
    dut.ena.value = 1
    await command(dut, START)
    check_status(dut, 0)
    await load(dut, -64, 64, -128)
    dut.ena.value = 0
    await command(dut, START)
    check_status(dut, 0)
    dut.ena.value = 1
    await command(dut, START)
    await finish(dut)
    assert await read_result(dut) == expected_result(-64, 64, -128)

    dut.ena.value = 0
    await command(dut, READ, 0, clock=False)
    assert int(dut.uo_out.value) == 0
    dut.ena.value = 1
    expected = expected_result(-64, 64, -128)
    assert await read_result(dut) == expected

    # The core has just produced its valid pulse. It and the result must
    # survive reset assertion with the clock stopped.
    dut.rst_n.value = 0
    await command(dut, READ, clock=False)
    check_status(dut, DONE)
    assert await read_result(dut) == expected
    await reset(dut)
    await command(dut, READ, 0, clock=False)
    assert int(dut.uo_out.value) == 0


@cocotb.test()
async def rotate_all_angle_codes_across_axis_diagonal_and_mixed_vectors(dut):
    await reset(dut)
    vectors = (
        (0, 0), (64, 0), (-64, 0), (0, 64), (0, -64),
        (64, 64), (64, -64), (-64, 64), (-64, -64),
        (1, -1), (-1, 1), (19, -42), (-37, -13),
    )
    randomizer = random.Random(26)
    cases = list(itertools.product(vectors, range(-128, 128)))
    cases.extend(((randomizer.randint(-64, 64), randomizer.randint(-64, 64)),
                  randomizer.randint(-128, 127)) for _ in range(256))
    mismatches = 0
    worst_error = 0.0
    worst_case = None

    for (x, y), theta in cases:
        await load(dut, x, y, theta)
        await command(dut, START)
        check_status(dut, BUSY)
        await finish(dut)
        actual = await read_result(dut)
        expected = expected_result(x, y, theta)
        if actual != expected:
            if mismatches < 8:
                dut._log.error("Input codes (%d, %d, %d) gave %s, expected %s",
                               x, y, theta, actual, expected)
            mismatches += 1

        # Compare against ideal rotation of the encoded input. This includes
        # finite iterations and pipeline rounding.
        radians = theta * math.tau / 512
        cosine, sine = math.cos(radians), math.sin(radians)
        ideal = ((x * cosine - y * sine) / 64, (x * sine + y * cosine) / 64)
        error = max(abs(code / (COORDINATE_SCALE * GAIN) - target)
                    for code, target in zip(actual, ideal))
        if error > worst_error:
            worst_error = error
            worst_case = (x, y, theta)

    dut._log.info("%d rotations, peak component error %.6f at input codes %s",
                  len(cases), worst_error, worst_case)
    assert mismatches == 0, f"{mismatches} bit-exact mismatches across {len(cases)} rotations"
    assert worst_error < 0.025, f"Peak component error {worst_error:.6f} at {worst_case}"
