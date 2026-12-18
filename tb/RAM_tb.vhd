library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity RAM_tb is
end entity;

architecture tb of RAM_tb is
  constant ADDR_WIDTH : integer := 7;   -- 128 locations
  constant DATA_WIDTH : integer := 16;

  signal clk  : std_logic := '0';
  signal rw   : std_logic := '0'; -- 1=write, 0=read
  signal addr : std_logic_vector(ADDR_WIDTH-1 downto 0) := (others => '0');
  signal din  : std_logic_vector(DATA_WIDTH-1 downto 0) := (others => '0');
  signal dout : std_logic_vector(DATA_WIDTH-1 downto 0);

  component RAM is
    generic(
      ADDR_WIDTH : positive := 7;
      DATA_WIDTH : positive := 16
    );
    port(
      clk  : in  std_logic;
      rw   : in  std_logic;
      addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
      din  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
      dout : out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
  end component;

  function slv_to_str(v : std_logic_vector) return string is
    variable s : string(1 to v'length);
    variable k : integer := 1;
  begin
    for i in v'range loop
      if v(i) = '1' then
        s(k) := '1';
      else
        s(k) := '0';
      end if;
      k := k + 1;
    end loop;
    return s;
  end function;

begin
  U_RAM : RAM
    generic map (
      ADDR_WIDTH => ADDR_WIDTH,
      DATA_WIDTH => DATA_WIDTH
    )
    port map (
      clk  => clk,
      rw   => rw,
      addr => addr,
      din  => din,
      dout => dout
    );

  -- clock
  clk_proc : process
  begin
    clk <= '0';
    wait for 5 ns;
    clk <= '1';
    wait for 5 ns;
  end process;

  stim : process
    procedure write_word(
      constant a   : in std_logic_vector(ADDR_WIDTH-1 downto 0);
      constant d   : in std_logic_vector(DATA_WIDTH-1 downto 0);
      constant msg : in string
    ) is
    begin
      rw   <= '1';
      addr <= a;
      din  <= d;
      wait until rising_edge(clk);  -- write happens here
      report "WRITE " & msg &
             " addr=" & integer'image(to_integer(unsigned(a))) &
             " data=" & slv_to_str(d) severity note;
    end procedure;

    procedure read_and_check(
      constant a        : in std_logic_vector(ADDR_WIDTH-1 downto 0);
      constant expected : in std_logic_vector(DATA_WIDTH-1 downto 0);
      constant msg      : in string
    ) is
    begin
      rw   <= '0';
      addr <= a;
      -- 1st edge: RAM samples addr and loads dout_reg
      wait until rising_edge(clk);
      -- 2nd edge: dout is definitely stable for that address
      wait until rising_edge(clk);

      if dout = expected then
        report "PASS RAM " & msg &
               " addr=" & integer'image(to_integer(unsigned(a))) &
               " dout=" & slv_to_str(dout) severity note;
      else
        report "FAIL RAM " & msg &
               " addr=" & integer'image(to_integer(unsigned(a))) &
               " dout=" & slv_to_str(dout) &
               " expected=" & slv_to_str(expected) severity error;
      end if;
    end procedure;

    constant A0   : std_logic_vector(ADDR_WIDTH-1 downto 0)
      := std_logic_vector(to_unsigned(0,  ADDR_WIDTH));
    constant A1   : std_logic_vector(ADDR_WIDTH-1 downto 0)
      := std_logic_vector(to_unsigned(3,  ADDR_WIDTH));
    constant A2   : std_logic_vector(ADDR_WIDTH-1 downto 0)
      := std_logic_vector(to_unsigned(10, ADDR_WIDTH));
    constant Amax : std_logic_vector(ADDR_WIDTH-1 downto 0)
      := std_logic_vector(to_unsigned(2**ADDR_WIDTH - 1, ADDR_WIDTH));

    constant D0 : std_logic_vector(DATA_WIDTH-1 downto 0) := x"0000";
    constant D1 : std_logic_vector(DATA_WIDTH-1 downto 0) := x"1234";
    constant D2 : std_logic_vector(DATA_WIDTH-1 downto 0) := x"ABCD";
    constant D3 : std_logic_vector(DATA_WIDTH-1 downto 0) := x"FFFF";

  begin
    -- initial reads (should see default 0)
    read_and_check(A0,   D0, "initial A0");
    read_and_check(Amax, D0, "initial Amax");

    -- writes
    write_word(A0,   D1, "A0");
    write_word(A1,   D2, "A1");
    write_word(Amax, D3, "Amax");

    -- read back
    read_and_check(A0,   D1, "after write A0");
    read_and_check(A1,   D2, "after write A1");
    read_and_check(Amax, D3, "after write Amax");

    -- check untouched address is still zero
    read_and_check(A2,   D0, "unwritten A2");

    report "All RAM checks finished." severity note;
    wait;
  end process;

end architecture tb;
