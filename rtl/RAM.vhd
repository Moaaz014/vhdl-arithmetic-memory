library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;  -- for conv_integer(addr)

entity RAM is
  generic(
    ADDR_WIDTH : positive := 7;   -- 128 locations
    DATA_WIDTH : positive := 16   -- result P
  );
  port(
    clk  : in  std_logic;
    rw   : in  std_logic;  -- '1' = write, '0' = read
    addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
    din  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
    dout : out std_logic_vector(DATA_WIDTH-1 downto 0)
  );
end entity RAM;

architecture rtl of RAM is
  subtype word_t is std_logic_vector(DATA_WIDTH-1 downto 0);
  type mem_t is array (0 to 2**ADDR_WIDTH - 1) of word_t;

  signal mem      : mem_t := (others => (others => '0'));
  signal dout_reg : word_t;
begin

  -- single-port synchronous RAM
  process(clk)
    variable idx : integer;
  begin
    if (clk'event and clk='1') then
      idx := conv_integer(addr);

      if rw = '1' then         -- WRITE cycle
        mem(idx) <= din;
        -- dout_reg keeps its previous value (old data)
      else                      -- READ cycle
        dout_reg <= mem(idx);   -- registered read
      end if;
    end if;
  end process;

  dout <= dout_reg;
end architecture rtl;

