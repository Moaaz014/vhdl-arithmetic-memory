# Arithmetic Unit and Memory Hierarchy in VHDL

One start pulse processes 128 sets of unsigned operands. For each set, the
[controller](rtl/Top_Module.vhd) reads four bytes from a synchronous ROM,
computes `P = ((A × B) >> D) + C`, and writes the 16-bit result to RAM.

![System architecture showing operand ROM, four registers, arithmetic unit, result RAM and batch controller](docs/system.svg)

**RTL schematics** · [Top module](docs/top-rtl.svg) · [Arithmetic unit](docs/arithmetic-rtl.svg) · [How to read the drawings](docs/design.md#rtl-schematics)

The [arithmetic unit](rtl/Arithmetic.vhd) takes one clock cycle from operand
capture to result capture. The system writes one result every 17 cycles.
Fetching four operands through a single ROM port accounts for 12 of those cycles.

This was a team project for COEN 6501, Digital Design and Synthesis, at
Concordia University in December 2025.

[Controller](docs/design.md#batch-controller) · [Datapath](docs/design.md#arithmetic-unit) · [Timing trace](docs/design.md#one-vector-in-17-clocks) · [Vivado reports](reports/)

## Run the simulations

From the repository root, run the following command with Python 3.8+ and
GHDL on your path. The simulations have been checked with GHDL 5.0.1.

```sh
python3 simulate.py
```

On Windows, use `py -3 simulate.py` if you use the Python launcher.
The [runner](simulate.py) compiles VHDL-2008 in a temporary directory and enables
`-fsynopsys` for the original memory models. It prints one line per testbench
and exits with an error if a comparison fails or a bench stops early.

| Testbench | What it checks |
| --- | --- |
| [Multiplier](tb/multiplier_tb.vhd) | All 65,536 unsigned 8-bit input pairs |
| [Barrel shifter](tb/Shift_Div_tb.vhd) | 22 patterns at each of the 16 shift amounts |
| [Adder](tb/Adder_tb.vhd) | 25 input pairs including carry propagation and wraparound |
| [Arithmetic unit](tb/Arithmetic_tb.vhd) | Eight operations and reset during processing |
| [ROM](tb/ROM_tb.vhd) and [RAM](tb/RAM_tb.vhd) | 14 ROM reads and six RAM reads covering initial contents, writes and untouched addresses |
| [Full system](tb/Top_Module_tb.vhd) | All 128 write values against an integer reference model, address order and batch completion |

## Trace one result

At index 3, the [ROM](rtl/ROM.vhd) holds 255 for each of `A`, `B` and `C`,
and 3 for `D`. The 8-bit operands produce a 16-bit product. The logical
right shift discards the fractional part before the addition.

```text
 255 × 255  = 65,025
65,025 >> 3 = 8,128
8,128 + 255 = 8,383  →  RAM[3] = 0x20BF
```

The [datapath diagrams](docs/design.md#arithmetic-unit) follow this same
example through the multiplier, shifter and adder. In the
[ModelSim waveform](docs/top-module-waveform.png), look for the fourth
pulse on `ram_we_o`. The write data is `0010000010111111` at address 3.

## FPGA implementation

The original Vivado 2018.2 run targeted the Artix-7 `xc7a100tcsg324-1`
on the Nexys A7-100T. The design met the 13.333 ns (75 MHz) constraint
on the paths Vivado analyzed.

| Stage | Result | Vivado report |
| --- | --- | --- |
| Synthesis | 192 LUTs, 118 registers, 0 latches | [Utilization](reports/Top_Module_utilization_synth.rpt) |
| Placement | 192 LUTs, 136 registers, 1 RAMB18E1, 0 DSPs | [Utilization](reports/Top_Module_utilization_placed.rpt) |
| Routing | 358 of 358 routable nets connected, 0 routing errors | [Route status](reports/Top_Module_route_status.rpt) |
| Timing after routing | +0.844 ns worst setup slack, +0.120 ns worst hold slack | [Timing summary](reports/Top_Module_timing_summary_routed.rpt) |
| Power after routing | 0.102 W estimated on-chip power, medium confidence | [Power estimate](reports/Top_Module_power_routed.rpt) |

The board oscillator runs at 100 MHz. The XDC sets a timing target and
does not generate a 75 MHz clock. The [implementation notes](docs/design.md#board-integration)
cover the clock, unassigned debug pins, external timing and reset warnings
that remain to be addressed for board use.

To recreate the implementation in Vivado, create an RTL project for the part
above, add the nine files in [rtl](rtl/) as design sources and select
`Top_Module` as the top. Add the [XDC](constraints/nexys-A7100T_master.xdc)
to the constraints set, then run synthesis and implementation. For behavioral
simulation, add [tb](tb/) as simulation sources, select `Top_Module_tb`
and run for 50 µs.
