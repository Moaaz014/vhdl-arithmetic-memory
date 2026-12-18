library ieee;
use ieee.std_logic_1164.all;
use work.all;

entity full_adder is
  port(
    Ain, Bin, Cin: in  std_logic;
    Cout, Sum    : out std_logic
  ); end full_adder;

architecture struct of full_adder is
  signal xor1: std_logic; 
begin
  xor1 <= Ain  xor Bin; --1ST STAGE
  sum  <= xor1 xor Cin; --2ND STAGE
  Cout <= (xor1 and Cin) or (Ain and Bin);
end struct;
