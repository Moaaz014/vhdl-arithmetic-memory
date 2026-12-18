## ============================================================================
## Basic constraints for Top_Module on Nexys A7-100T
## Top-level ports:
##   clk, reset, start, done,
##   ram_we_o, ram_addr_o[6:0], ram_data_o[15:0], ram_q_o[15:0]
## ============================================================================

## Clock signal - board pin is the 100 MHz oscillator at E3,
## but we constrain it as 75 MHz for timing (period ≈ 13.333 ns).
set_property PACKAGE_PIN E3 [get_ports {clk}]             ; # clk100mhz
set_property IOSTANDARD LVCMOS33 [get_ports {clk}]
create_clock -add -name sys_clk_pin -period 13.333 -waveform {0 6.666} [get_ports {clk}]

## Asynchronous reset input (SW0 on U16) - active LOW
set_property PACKAGE_PIN U16 [get_ports {reset}]          ; # SW0
set_property IOSTANDARD LVCMOS33 [get_ports {reset}]

## Start signal (SW1 on V16)
set_property PACKAGE_PIN V16 [get_ports {start}]          ; # SW1
set_property IOSTANDARD LVCMOS33 [get_ports {start}]

## Done output (LED0 on H17)
set_property PACKAGE_PIN H17 [get_ports {done}]           ; # LED0
set_property IOSTANDARD LVCMOS33 [get_ports {done}]

## ============================================================================
## Debug outputs: RAM write enable, address and data
## ============================================================================

## RAM write enable -> LED1 (K15)
set_property PACKAGE_PIN K15 [get_ports {ram_we_o}]       ; # LED1
set_property IOSTANDARD LVCMOS33 [get_ports {ram_we_o}]

## RAM address (7 bits) -> LEDs 2..3..4..5..6..9..10
set_property PACKAGE_PIN J13 [get_ports {ram_addr_o[0]}]  ; # LED2
set_property PACKAGE_PIN N14 [get_ports {ram_addr_o[1]}]  ; # LED3
set_property PACKAGE_PIN R18 [get_ports {ram_addr_o[2]}]  ; # LED4
set_property PACKAGE_PIN V17 [get_ports {ram_addr_o[3]}]  ; # LED5
set_property PACKAGE_PIN U17 [get_ports {ram_addr_o[4]}]  ; # LED6
set_property PACKAGE_PIN T15 [get_ports {ram_addr_o[5]}]  ; # LED9
set_property PACKAGE_PIN U14 [get_ports {ram_addr_o[6]}]  ; # LED10
set_property IOSTANDARD LVCMOS33 [get_ports {ram_addr_o[*]}]

## RAM data (16 bits) -> Pmod JA (lower 8 bits) + JB (upper 8 bits)

# Lower byte ram_data_o[7:0] -> JA[1..4,7..10]
set_property PACKAGE_PIN C17 [get_ports {ram_data_o[0]}]  ; # JA1
set_property PACKAGE_PIN D18 [get_ports {ram_data_o[1]}]  ; # JA2
set_property PACKAGE_PIN E18 [get_ports {ram_data_o[2]}]  ; # JA3
set_property PACKAGE_PIN G17 [get_ports {ram_data_o[3]}]  ; # JA4
set_property PACKAGE_PIN D17 [get_ports {ram_data_o[4]}]  ; # JA7
set_property PACKAGE_PIN E17 [get_ports {ram_data_o[5]}]  ; # JA8
set_property PACKAGE_PIN F18 [get_ports {ram_data_o[6]}]  ; # JA9
set_property PACKAGE_PIN G18 [get_ports {ram_data_o[7]}]  ; # JA10

# Upper byte ram_data_o[15:8] -> JB[1..4,7..10]
set_property PACKAGE_PIN D14 [get_ports {ram_data_o[8]}]  ; # JB1
set_property PACKAGE_PIN F16 [get_ports {ram_data_o[9]}]  ; # JB2
set_property PACKAGE_PIN G16 [get_ports {ram_data_o[10]}] ; # JB3
set_property PACKAGE_PIN H14 [get_ports {ram_data_o[11]}] ; # JB4
set_property PACKAGE_PIN E16 [get_ports {ram_data_o[12]}] ; # JB7
set_property PACKAGE_PIN F13 [get_ports {ram_data_o[13]}] ; # JB8
set_property PACKAGE_PIN G13 [get_ports {ram_data_o[14]}] ; # JB9
set_property PACKAGE_PIN H16 [get_ports {ram_data_o[15]}] ; # JB10

set_property IOSTANDARD LVCMOS33 [get_ports {ram_data_o[*]}]

## ============================================================================
## RAM dout debug bus: ram_q_o[15:0]
## ============================================================================

set_property IOSTANDARD LVCMOS33 [get_ports {ram_q_o[*]}]

## ============================================================================
## Device configuration voltage properties (CFGBVS-1 warning cleanup)
## (Standard for Nexys A7: configuration bank at 3.3 V)
## ============================================================================

set_property CFGBVS VCCO           [current_design]
set_property CONFIG_VOLTAGE 3.3    [current_design]
