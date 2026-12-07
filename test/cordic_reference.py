import math


ITERATIONS = 8
ANGLE_COUNTS_PER_TURN = 8192
COORDINATE_SCALE = 512
GAIN = math.prod(math.hypot(1, 2.0**-i) for i in range(ITERATIONS))


def integer_rotation(x, y, z):
    """Return the three signed 12-bit result codes for a pipeline input."""
    for i in range(ITERATIONS):
        direction = 1 if z >= 0 else -1
        micro_angle = round(math.atan(2.0**-i) * ANGLE_COUNTS_PER_TURN / math.tau)
        x, y, z = (
            signed(x - direction * (y >> i), 12),
            signed(y + direction * (x >> i), 12),
            signed(z - direction * micro_angle, 12),
        )
    return x, y, z


def signed(bits, width):
    sign = 1 << (width - 1)
    return ((bits & (2 * sign - 1)) ^ sign) - sign
