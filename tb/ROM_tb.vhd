library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ROM_tb is
end entity;

architecture tb of ROM_tb is
  constant ADDR_WIDTH : integer := 9;
  constant DATA_WIDTH : integer := 8;

  signal clk  : std_logic := '0';
  signal addr : std_logic_vector(ADDR_WIDTH-1 downto 0) := (others => '0');
  signal q    : std_logic_vector(DATA_WIDTH-1 downto 0);

  -- DUT
  component ROM is
    generic(
      ADDR_WIDTH : positive := 9;
      DATA_WIDTH : positive := 8
    );
    port(
      clk  : in  std_logic;
      addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
      q    : out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
  end component;

  -- helper: show std_logic_vector as "0101..." string
  function slv_to_str(v : std_logic_vector) return string is
    variable s : string(1 to v'length);
    variable k : integer := 1;
  begin
    for i in v'range loop
      if v(i) = '1' then
        s(k) := '1';
      else
        -- treat '0','U','X' etc all as '0' for printing
        s(k) := '0';
      end if;
      k := k + 1;
    end loop;
    return s;
  end function;

begin
  -- DUT instantiation
  U_ROM : ROM
    generic map (
      ADDR_WIDTH => ADDR_WIDTH,
      DATA_WIDTH => DATA_WIDTH
    )
    port map (
      clk  => clk,
      addr => addr,
      q    => q
    );

  -- clock
  clk_proc : process
  begin
    clk <= '0';
    wait for 5 ns;
    clk <= '1';
    wait for 5 ns;
  end process;

  -- self-checking stimulus
  stim : process
    procedure check_read(
      constant a_exp : in std_logic_vector(ADDR_WIDTH-1 downto 0);
      constant q_exp : in std_logic_vector(DATA_WIDTH-1 downto 0);
      constant msg   : in string
    ) is
    begin
      addr <= a_exp;
      -- 1st rising edge: ROM samples addr and updates q_reg
      wait until rising_edge(clk);
      -- 2nd rising edge: q is now stable for that address
      wait until rising_edge(clk);

      if q = q_exp then
        report "PASS ROM " & msg &
               " addr=" & integer'image(to_integer(unsigned(a_exp))) &
               " q=" & slv_to_str(q) severity note;
      else
        report "FAIL ROM " & msg &
               " addr=" & integer'image(to_integer(unsigned(a_exp))) &
               " q=" & slv_to_str(q) &
               " expected=" & slv_to_str(q_exp) severity error;
      end if;
    end procedure;
  begin
    -- A[0..] region
    check_read(std_logic_vector(to_unsigned(0,   ADDR_WIDTH)), x"00", "A[0]");
    check_read(std_logic_vector(to_unsigned(1,   ADDR_WIDTH)), x"01", "A[1]");
    check_read(std_logic_vector(to_unsigned(2,   ADDR_WIDTH)), x"FF", "A[2]");
    check_read(std_logic_vector(to_unsigned(15,  ADDR_WIDTH)), x"C3", "A[15]");

    -- B[0..] region (base 128)
    check_read(std_logic_vector(to_unsigned(128, ADDR_WIDTH)), x"00", "B[0]");
    check_read(std_logic_vector(to_unsigned(129, ADDR_WIDTH)), x"01", "B[1]");
    check_read(std_logic_vector(to_unsigned(143, ADDR_WIDTH)), x"3C", "B[15]");

    -- C[0..] region (base 256)
    check_read(std_logic_vector(to_unsigned(256, ADDR_WIDTH)), x"00", "C[0]");
    check_read(std_logic_vector(to_unsigned(259, ADDR_WIDTH)), x"FF", "C[3]");
    check_read(std_logic_vector(to_unsigned(271, ADDR_WIDTH)), x"F0", "C[15]");

    -- D[0..] region (base 384)
    check_read(std_logic_vector(to_unsigned(384, ADDR_WIDTH)), x"00", "D[0]");
    check_read(std_logic_vector(to_unsigned(399, ADDR_WIDTH)), x"0F", "D[15]");
    -- zero tail of D[]
    check_read(std_logic_vector(to_unsigned(400, ADDR_WIDTH)), x"00", "D[16]");
    check_read(std_logic_vector(to_unsigned(511, ADDR_WIDTH)), x"00", "D[127]");

    report "All ROM checks finished." severity note;
    wait;
  end process;

end architecture tb;
