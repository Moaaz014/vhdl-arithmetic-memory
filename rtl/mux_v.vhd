Library IEEE;
use ieee.std_logic_1164.all;


entity mux_v is
  generic(
    F : positive := 16);
    
  port(
    a, b   : in  std_logic_vector(F-1 downto 0);
    sel    : in  std_logic;
    result : out std_logic_vector(F-1 downto 0)
  ); end mux_v;
  
architecture struct of mux_v is
  begin
    -- result will be a when sel = 1
    -- result will be b when sel = 0
    result <= a when (sel = '1') else
              b;
  end struct;
