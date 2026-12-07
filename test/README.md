# CORDIC simulation

The cocotb suite exercises the Tiny Tapeout pin protocol and uses a second RTL
harness to test the parser and pipeline directly. Results are checked against
both a bit-exact integer CORDIC model and an ideal trigonometric rotation.

Reset is synchronous. Hold `rst_n` low across a rising edge of `clk`.

You can repeat `LOAD_X`, `LOAD_Y`, `LOAD_Z`, and `START` on consecutive
rising edges. `DONE` pulses for one cycle on each result, eight edges counting
the accepted `START` edge as the first. `BUSY` indicates that a rotation is
still in flight. Read all three bytes of the current result before the next
`DONE` replaces it. The byte selectors need no clock edges.
Ignore readback until the first `DONE` after reset.

After `DONE`, use `ui_in[1:0]` to select a byte on `uo_out[7:0]`.
The selector works combinationally with the command set to `IDLE`.

| Selector | Result byte |
| --- | --- |
| `00` | `X[7:0]` |
| `01` | `{Y[3:0], X[11:8]}` |
| `10` | `Y[11:4]` |
| `11` | `0` |

Assemble the three bytes as a little-endian 24-bit word and sign-extend
each 12-bit coordinate separately.

## How to run

From this directory, install the Python requirements and run the RTL suite with
Icarus Verilog:

```sh
python -m pip install -r requirements.txt
make
python -m cocotb_tools.check_results results.xml
```

To run gatelevel simulation, first harden your project and copy `../runs/wokwi/results/final/verilog/gl/{your_module_name}.v` to `gate_level_netlist.v`.

Then run:

```sh
make -B GATES=yes
python -m cocotb_tools.check_results results.xml
```

If you wish to save the waveform in VCD format instead of FST format, edit tb.v to use `$dumpfile("tb.vcd");` and then run:

```sh
make -B FST=
```

This will generate `tb.vcd` instead of `tb.fst`.

## How to view the waveform file

Using GTKWave

```sh
gtkwave tb.fst tb.gtkw
```

Using Surfer

```sh
surfer tb.fst
```
