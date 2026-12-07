## How it works

The CORDIC Vector Rotator approximates a rotation of a two-dimensional vector
`(X, Y)` about the origin. Positive angles rotate counterclockwise. With
`(X, Y) = (1, 0)`, the gain-corrected outputs approximate the cosine and sine
of the encoded angle.

### Fixed-point formats

All coordinate and angle codes use two's complement.

| Value | Width | Value per count | Encodable range |
| --- | --- | --- | --- |
| Input X and Y | 8 bits each | 1/64 | -2 to +1.984375 |
| Input angle Z | 8 bits | 1/512 turn (0.703125°) | -90° to +89.296875° |
| Pipeline X and Y, including the raw outputs | 12 bits each | 1/512 | -4 to +3.998046875 |
| Pipeline residual angle Z | 12 bits | 1/8192 turn (about 0.043945°) | -90° to +89.9560546875° |

The input parser sign-extends each byte, then shifts the coordinate codes left
by three and the angle code left by four to preserve their values at the
internal precision.

### Rotation pipeline

Eight registered stages rotate the vector through progressively smaller
angles. For stage `i` from 0 through 7, `d` is +1 when the residual angle
`z` is zero or positive and -1 when it is negative. Each stage uses the
previous stage's X and Y values and a precomputed angle constant.

```text
x_next = x - d * (y >>> i)
y_next = y + d * (x >>> i)
z_next = z - d * round(atan(2^(-i)) * 8192 / (2*pi))
```

Here `>>>` is an arithmetic right shift. The hardware implements the two
directions with addition and subtraction. It exposes the final X and Y and
keeps the residual angle internal.

The eight stages multiply the vector magnitude by approximately 1.646744.
After decoding each output coordinate, multiply it by 0.607259 to compensate
for the gain. Results still include finite-iteration and fixed-point error.
The datapath wraps on 12-bit overflow. The full input code range can produce
coordinates outside the output range after gain, so use inputs with enough
headroom. Keeping both input coordinates between -1 and +1 is a simple way
to stay within range.

For rotations outside the encodable angle range, reduce the angle modulo one
turn. If needed, negate both coordinates on the host to pre-rotate by 180°
and encode the remaining angle in the supported range.

## How to test

### Pins and commands

| Tiny Tapeout signal | Function |
| --- | --- |
| `clk` | Rising edge samples commands and advances the pipeline |
| `rst_n` | Active-low synchronous reset |
| `ena` | High enables operand loads and launches |
| `ui_in[7:0]` | Operand byte on load commands. Bits `[1:0]` also continuously select the output byte. |
| `uio[2:0]` | Command input |
| `uio[4]` | `DONE` output, high for one clock cycle when a result becomes available |
| `uio[5]` | `BUSY` output, high while a launch is still advancing toward completion |
| `uo_out[7:0]` | Selected result byte |

`uio[3]`, `uio[6]` and `uio[7]` are unused.

| Command bits | Command | Action |
| --- | --- | --- |
| `000` | `IDLE` | Leave operand registers unchanged |
| `001` | `LOAD_X` | Store the X byte |
| `010` | `LOAD_Y` | Store the Y byte |
| `011` | `LOAD_Z` | Store the angle byte |
| `100` | `START` | Launch when all three operands have been loaded since reset or the last accepted `START` |
| `101` | `READ` | Leave operand registers unchanged. Readback works with any command. |
| `110`, `111` | Reserved | Leave operand registers unchanged |

### Running a rotation

1. Select the project and assert `rst_n` low across a rising edge of `clk`.
   Release reset and keep `ena` high. Ignore readback until the first `DONE`
   after reset.
2. Place each operand byte on `ui_in[7:0]` with its load command and clock
   one rising edge per operand. The three loads can occur in any order. Then
   clock `START` on a separate rising edge.
3. Advance seven more rising edges after the accepted `START`. `DONE`
   goes high on the eighth rising edge counting `START` as the first.
   The host can load the next operands and launch while `BUSY` is high.
   Repeating the three loads and `START` on consecutive edges launches
   one rotation every four clocks. `DONE` and `BUSY` can both be high
   when a result is ready and a later rotation is still in flight.
4. With the command set to `IDLE`, drive each selector on `ui_in[1:0]`
   and sample `uo_out[7:0]` after it settles. The selector is combinational
   and requires no clock edge. Read all three bytes before the next
   `DONE`, which replaces the previous result.

| Selector | Output byte |
| --- | --- |
| `00` | `X[7:0]` |
| `01` | `{Y[3:0], X[11:8]}` |
| `10` | `Y[11:4]` |
| `11` | `0x00` |

Assemble selectors 0, 1 and 2 in little-endian order into a 24-bit word.
Sign-extend its low 12 bits for X and its high 12 bits for Y, then divide
each signed code by 512 to get the raw coordinate.

For a 45° rotation of `(1, 0)`, load `X = 0x40`, `Y = 0x00` and
`Z = 0x40`. After `DONE`, selectors 0, 1 and 2 should return `0x58`,
`0x02` and `0x25`, giving signed codes X = 600 and Y = 592. Dividing
each code by 512 and applying the gain correction gives approximately
`(0.712, 0.702)`.

### RTL simulation

With GNU Make, Icarus Verilog and Python installed, run the cocotb suite
from the repository root.

```sh
cd test
python -m pip install -r requirements.txt
make
python -m cocotb_tools.check_results results.xml
```

The tests cover command handling, reset, overlapping launches, byte readback
and fixed-point conversion. Numerical tests compare against a bit-exact
integer model and an ideal trigonometric rotation across all 256 angle codes
on selected vectors.

## External hardware

A Tiny Tapeout demo board with a GPIO-capable host can drive the clock, reset,
command and operand pins and sample the status and result pins. No
project-specific external hardware is required.
