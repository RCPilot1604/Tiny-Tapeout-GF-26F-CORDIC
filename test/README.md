# CORDIC simulation

The cocotb suite exercises the Tiny Tapeout pin protocol and uses a second RTL
harness to test the parser and pipeline directly. Results are checked against
both a bit-exact integer CORDIC model and an ideal trigonometric rotation.

Reset is synchronous. Hold `rst_n` low across a rising edge of `clk`.

You can repeat `LOAD_X`, `LOAD_Y`, `LOAD_Z`, and `START` on consecutive
rising edges. `DONE` pulses for one cycle on each result, eight edges counting
the accepted `START` edge as the first. `BUSY` indicates that a rotation is
still in flight. Read all four bytes of the current result before the next
`DONE` replaces it. The byte selectors need no clock edges.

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
