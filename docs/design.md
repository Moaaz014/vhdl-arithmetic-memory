# Design and timing notes

[System overview](../README.md) · [RTL schematics](#rtl-schematics) · [Batch controller](#batch-controller) · [Timing trace](#one-vector-in-17-clocks) · [Arithmetic unit](#arithmetic-unit) · [Implementation](#vivado-results)

## RTL schematics

These editable SVGs show the register transfers in the default VHDL design.
Each D/Q symbol represents one flip-flop per bit. The triangle marks the
rising clock edge and the bubble marks an asynchronous active-low reset.
Follow a feedback wire from Q to input 0 of a mux to see how a register
holds its value. Selecting input 1 loads new data on the next rising edge.
Vivado can implement the same behavior with a flip-flop's clock enable.

### Top module

The [top module](../rtl/Top_Module.vhd) collects four operands from one
ROM port. While the controller loads B, for example, the A register feeds
its own Q back to D. After the fourth read, `load_arith` transfers the
complete set into `U_ARITH` on the next rising edge.

![Top module RTL showing ROM reads, four operand registers with feedback, RAM writes, address and index logic, state register and registered done output](top-rtl.svg)

Several labels name conditions inside `ctrl_comb` so you can follow the
mux selects back to the [controller states](#batch-controller).

| Drawing label | Condition in Top_Module.vhd |
| --- | --- |
| `bank`, `set_addr` | The four `ST_SET_*_ADDR` states select banks 0–3 and load the ROM address register. |
| `read_A` … `read_D` | Each `ST_READ_*` state captures `rom_q` in one register. D takes only bits 3–0. |
| `last` | The index equals `DEPTH - 1`, which is 127 by default. |
| `idx_sel` | Select zero on start in `ST_IDLE`, increment in `ST_NEXT_IDX` when `last` is false, and hold otherwise. |

The RAM address follows `idx_reg` directly. The VHDL name `ram_addr_reg`
refers to a conversion to seven bits. Only `rom_addr_reg` has a separate
address register. The `done_reg` flip-flop goes high on the edge that
moves the controller from `ST_NEXT_IDX` to `ST_DONE`.

### Inside the arithmetic unit

The [arithmetic unit](../rtl/Arithmetic.vhd) has its own copy of A, B, C
and D. The four input muxes share `ld_operands`, asserted when `load` is
high in `S_IDLE` or `S_DONE`. In `S_PROCESS`, `ld_result` selects the
adder output for `P_reg`. The multiplier, shifter and adder all lie
between the same two clock edges.

![Arithmetic unit RTL showing D flip-flops, load and hold muxes, multiplier, shifter, adder, result register, state feedback and control signals](arithmetic-rtl.svg)

To trace a concrete input through both drawings, follow
[vector 3 over 17 clocks](#one-vector-in-17-clocks) and the
[arithmetic worked example](#arithmetic-unit). The result is `0x20BF`
at RAM address 3.

## Batch controller

The [top module](../rtl/Top_Module.vhd) uses a 512 × 8 single-port
[ROM](../rtl/ROM.vhd). Each operand occupies a contiguous range. This layout
lets the controller reuse one read port for all four operands.

| Operand | ROM address | Address for index 3 | Value |
| --- | --- | --- | --- |
| A | `i` | 3 | `0xFF` |
| B | `128 + i` | 131 | `0xFF` |
| C | `256 + i` | 259 | `0xFF` |
| D | `384 + i` | 387 | `0x03` (low four bits) |

Assert the asynchronous `reset` input low, release it, then pulse `start`
high for one rising edge. The controller starts at index 0. For each read,
it registers the address, waits for the ROM to update its output, then
captures the byte. A new address can only be issued after that sequence.

![All 18 controller states, including the arithmetic wait loop and the terminal done state](controller.svg)

The last write goes to address 127. One clock later, `done` goes high and
stays high until reset. Another `start` pulse alone cannot restart the
batch. Reset clears the controller and operand registers. It leaves the
[RAM](../rtl/RAM.vhd) contents intact in RTL simulation.

## One vector in 17 clocks

The trace below uses signal values from a GHDL simulation of
[Top_Module_tb](../tb/Top_Module_tb.vhd). Each column begins just after a
rising edge. The testbench clock period is 20 ns. The ROM address initially
shows 386, the address of the previous vector's D operand.

![Fourth vector showing ROM addresses, load, status, write enable, write data and registered readback](timing.svg)

| Cycles | Controller action |
| --- | --- |
| 1–12 | Read A, B, C and D in order, three cycles per operand. |
| 13 | Assert `load_arith`. The arithmetic unit captures all four operands at the end of this cycle. |
| 14–15 | Wait while the unit computes, then observe `status = "11"` with a valid result. |
| 16 | Assert `ram_we_o`. The RAM samples the address and data on the rising edge at 1510 ns. |
| 17 | Advance the index or assert `done` after the last entry. |

On the write edge, the RAM holds its previous output. On the following
read edge at 1530 ns it samples address 3 again, so `ram_q_o` becomes
`0x20BF` just as `ram_addr_o` advances to 4. The controller never uses
that readback as an arithmetic input.

The [original ModelSim trace](top-module-waveform.png) shows several vectors
in sequence. With the default ROM, the first 16 positions cover all shift
amounts. The remaining 112 positions are zero-filled. When editing the ROM,
update the independent reference table in the system testbench and the
affected [ROM checks](../tb/ROM_tb.vhd).

## Arithmetic unit

The [arithmetic controller](../rtl/Arithmetic.vhd) has three states. A
fourth status code, `01`, indicates that reset is active. A load in either
idle or done captures the next operands. During processing, the registers
hold those operands while the combinational logic produces the sum.

![Operand registers, multiplier, right shift, zero extension, adder, result register and three-state control](arithmetic.svg)

The top-level registers collect operands one byte at a time. The registers
inside the arithmetic unit capture all four together. There are no pipeline
registers between the multiplier, shifter and adder.

### Multiplication

For every bit `B(i)`, the [multiplier](../rtl/multiplier_opt.vhd) forms one
partial product. Bit `i+j` of that row is `A(j) AND B(i)`. With both inputs
equal to 255, each row contains eight ones shifted left by the row number.

![Eight shifted rows reduce to 0xFE01 in three adder levels, compared with the original seven-adder chain](multiplier.svg)

The initial design accumulated the rows in a chain. The implemented tree
uses the same seven additions, with four in the first level, two in the
second and one in the third. This comparison describes the RTL structure.
The Vivado results below apply to the tree implementation.

### Division by a power of two

Each [shifter stage](../rtl/Shift_Div.vhd) uses a [two-input multiplexer](../rtl/mux_v.vhd).
A one on its select line chooses the zero-filled right shift. A zero
passes the current value through. Blue highlights the selected paths.

![Four multiplexers shift 0xFE01 right by one bit and then two more bits to give 0x1FC0](shifter.svg)

For `D = 0011`, the first two stages shift by one and two bits. The
remaining stages pass `0x1FC0` through unchanged.

### Addition

The [adder](../rtl/Adder.vhd) adds the zero-extended C operand to the
shifted product. Its 16 [full adders](../rtl/full_adder.vhd) propagate
carry from bit 0 toward bit 15. The initial carry is zero.

![Ripple-carry chain and the XOR, AND and OR gates inside one full adder](adder.svg)

The adder drops the final carry. With the default operand widths, even
the maximum result, `255 × 255 + 255 = 65,280`, fits in 16 bits.

## Vivado results

The [reports](../reports/) are text exports from the December 6, 2025
Vivado 2018.2 run. Host names have been removed from the headers.
The [synthesis report](../reports/Top_Module_utilization_synth.rpt)
counts 118 slice registers. The [placement report](../reports/Top_Module_utilization_placed.rpt)
counts 136. Both report 192 LUTs, one RAMB18E1 and zero DSP blocks.

The [route status](../reports/Top_Module_route_status.rpt) shows all 358
routable nets connected. The [worst setup path](../reports/Top_Module_timing_summary_routed.rpt)
runs from bit 1 of the arithmetic unit's B register to a replica of
result bit 14. Routing accounts for 9.932 ns of the 12.354 ns data path
delay. The 13.333 ns constraint leaves +0.844 ns of setup slack after
clock and setup effects.

The [power report](../reports/Top_Module_power_routed.rpt) estimates
0.102 W on chip. Vivado lists medium confidence and no simulation activity
file. Actual power on a board depends on switching activity and operating conditions.

### Board integration

The [XDC](../constraints/nexys-A7100T_master.xdc) preserves the project's
75 MHz timing target. The original board integration has three open issues.

- **Clock and I/O timing.** E3 carries a 100 MHz clock. Generate a suitable
  clock or meet timing at 100 MHz. The [methodology report](../reports/Top_Module_methodology_drc_routed.rpt)
  flags missing delays on two inputs and 41 outputs. Review timing constraints
  against the intended external interfaces.
- **Debug pins.** All 16 bits of `ram_q_o` lack pin assignments. Map the bus
  to suitable pins or keep it internal. The archived run downgraded `UCIO-1`
  to a warning. The repository XDC omits that override.
- **RAM reset behavior.** The [routed design checks](../reports/Top_Module_drc_routed.rpt)
  flag asynchronously reset registers driving block RAM address and control
  pins. Review reset timing and RAM behavior before relying on data across reset.
