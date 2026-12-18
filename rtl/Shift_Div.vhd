Library IEEE;
use ieee.std_logic_1164.all;
use work.all;
      
-- A*B/2^D Barrel Shifter 
entity shift_div is 
  generic(
    F : positive := 16;  -- width of division input is the width of multiplier output
    S : positive := 4 );
    port( 
       in1   : in  std_logic_vector  (F-1 downto 0);
      shift  : in  std_logic_vector  (S-1 downto 0);
      result : out std_logic_vector  (F-1 downto 0)
    ); end shift_div;
    
architecture struct_arch of shift_div is
  component mux_v is
    generic(
    F : positive := 16);
    
    port(
    a, b      : in  std_logic_vector(F-1 downto 0);
    sel       : in  std_logic;
    result    : out std_logic_vector(F-1 downto 0)
  ); end component;
  
  -- array size ( [0](F-1 downto 0 ) ... [S-1](F-l downto 0) )
  type VECTOR_ARRAY_TYPE is array (natural range <>) of std_logic_vector(F-1 downto 0);
  signal stage           :     Vector_Array_Type (0 to S);
  signal rvector         :     Vector_Array_Type(0  to S-1);  
    
  begin  
    stage(0) <= in1;
    
    gen_shift: for i in 0 to S-1 generate
      -- D ==> XXXX each bit shifts with 2^i
      constant shft :  natural := 2**i;
      begin
        -- if shft < F: build shifted vector with zero-fill
        gen_less : if shft < F generate
        begin
        rvector(i) (F-1 downto F-shft) <= (others => '0');
        rvector(i) (F-shft-1 downto 0) <= stage(i)(F-1 downto shft);
      end generate;
      
        -- if shft > F: All Zeros
        gen_more : if shft >= F generate
        begin
        rvector(i) <= (others => '0');
      end generate; 
      
      -- Choose between pass-through vs shifted      
      M1      : mux_v
      generic map (F => F)
      port map(a => rvector(i)    ,b => stage(i)   ,sel => shift(i)     , result => stage(i+1) );      
  end generate;
      
      result <= stage(S);
  
  end struct_arch;
