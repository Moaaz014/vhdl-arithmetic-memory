library ieee;
use ieee.std_logic_1164.all;
use work.all;

entity Adder is
  generic(
    F : positive := 16); -- inputs and output width

  port(
    A, B : in  std_logic_vector (F-1 downto 0);
    P    : out std_logic_vector (F-1 downto 0)
    ); end Adder;
    
architecture struct of Adder is
  component full_adder is
    port(
    Ain, Bin, Cin: in  std_logic;
    Cout, Sum    : out std_logic
  ); end component;
  
  signal carry: std_logic_vector(F downto 0); -- last bit will be neglected
  begin 
    carry(0) <= '0'; --initial carry is zero
    
    GATES: for i in 0 to F-1 generate -- generate loop accumlating all bits
      FA_i: full_adder
      port map(Ain => A(i), Bin => B(i), Cin => carry(i), sum => P(i), Cout => carry(i+1));
    end generate GATES; 
    
  end struct;