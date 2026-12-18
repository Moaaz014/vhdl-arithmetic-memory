library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity TOP_MODULE_TB is
end entity;

architecture sim of TOP_MODULE_TB is

  --------------------------------------------------------------------
  -- Match your generics
  --------------------------------------------------------------------
  constant F     : integer := 16;
  constant W     : integer := 8;
  constant S     : integer := 4;
  constant DEPTH : integer := 128;

  -- ROM layout (same as your ROM)
  constant ROM_ADDR_WIDTH : integer := 9;
  constant ROM_DEPTH      : integer := 2**ROM_ADDR_WIDTH;

  constant BASE_A : integer :=   0;  -- A[i] at addr 0   + i
  constant BASE_B : integer := 128;  -- B[i] at addr 128 + i
  constant BASE_C : integer := 256;  -- C[i] at addr 256 + i
  constant BASE_D : integer := 384;  -- D[i] at addr 384 + i

  --------------------------------------------------------------------
  -- Local copy of ROM contents (same as in your ROM)
  --------------------------------------------------------------------
  subtype word8_t is std_logic_vector(7 downto 0);
  type mem_t is array (0 to ROM_DEPTH-1) of word8_t;

  constant ROM_CONTENT : mem_t := (
    ---------------- A[0..127]  at addr 0..127 ----------------
      0   => x"00",  -- A[0]
      1   => x"01",  -- A[1]
      2   => x"FF",  -- A[2]
      3   => x"FF",  -- A[3]
      4   => x"FF",  -- A[4]
      5   => x"FF",  -- A[5]
      6   => x"80",  -- A[6]
      7   => x"7F",  -- A[7]
      8   => x"80",  -- A[8]
      9   => x"02",  -- A[9]
      10  => x"AA",  -- A[10]
      11  => x"55",  -- A[11]
      12  => x"FE",  -- A[12]
      13  => x"10",  -- A[13]
      14  => x"04",  -- A[14]
      15  => x"C3",  -- A[15]
      16 to 127 => x"00",

    ---------------- B[0..127]  at addr 128..255 ----------------
      128 => x"00",  -- B[0]
      129 => x"01",  -- B[1]
      130 => x"FF",  -- B[2]
      131 => x"FF",  -- B[3]
      132 => x"01",  -- B[4]
      133 => x"01",  -- B[5]
      134 => x"80",  -- B[6]
      135 => x"7F",  -- B[7]
      136 => x"02",  -- B[8]
      137 => x"02",  -- B[9]
      138 => x"55",  -- B[10]
      139 => x"AA",  -- B[11]
      140 => x"FE",  -- B[12]
      141 => x"20",  -- B[13]
      142 => x"08",  -- B[14]
      143 => x"3C",  -- B[15]
      144 to 255 => x"00",

    ---------------- C[0..127]  at addr 256..383 ----------------
      256 => x"00",  -- C[0]
      257 => x"01",  -- C[1]
      258 => x"00",  -- C[2]
      259 => x"FF",  -- C[3]
      260 => x"00",  -- C[4]
      261 => x"FF",  -- C[5]
      262 => x"80",  -- C[6]
      263 => x"7F",  -- C[7]
      264 => x"80",  -- C[8]
      265 => x"FF",  -- C[9]
      266 => x"33",  -- C[10]
      267 => x"CC",  -- C[11]
      268 => x"01",  -- C[12]
      269 => x"40",  -- C[13]
      270 => x"0C",  -- C[14]
      271 => x"F0",  -- C[15]
      272 to 383 => x"00",

    ---------------- D[0..127]  at addr 384..511 ----------------
      384 => x"00",  -- D[0]  = 0
      385 => x"01",  -- D[1]  = 1
      386 => x"02",  -- D[2]  = 2
      387 => x"03",  -- D[3]  = 3
      388 => x"04",  -- D[4]  = 4
      389 => x"05",  -- D[5]  = 5
      390 => x"06",  -- D[6]  = 6
      391 => x"07",  -- D[7]  = 7
      392 => x"08",  -- D[8]  = 8
      393 => x"09",  -- D[9]  = 9
      394 => x"0A",  -- D[10] = 10
      395 => x"0B",  -- D[11] = 11
      396 => x"0C",  -- D[12] = 12
      397 => x"0D",  -- D[13] = 13
      398 => x"0E",  -- D[14] = 14
      399 => x"0F",  -- D[15] = 15
      400 to 511 => x"00"
  );

  --------------------------------------------------------------------
  -- DUT signals
  --------------------------------------------------------------------
  signal clk        : std_logic := '0';
  signal reset      : std_logic := '0';  -- active-low
  signal start      : std_logic := '0';

  signal done       : std_logic;
  signal ram_we_o   : std_logic;
  signal ram_addr_o : std_logic_vector(6 downto 0);
  signal ram_data_o : std_logic_vector(F-1 downto 0);
  signal ram_q_o : std_logic_vector(F-1 downto 0);

  --------------------------------------------------------------------
  -- Helper: compute expected P(i) = (A[i]*B[i]) / 2^D[i] + C[i]
  -- All operations in integer, then wrap to 16 bits.
  --------------------------------------------------------------------
  function expected_result(idx : integer) return std_logic_vector is
    variable A_i, B_i, C_i, D_i : integer;
    variable prod, div_res, res : integer;
  begin
    -- get A, B, C, D from ROM content
    A_i := to_integer(unsigned(ROM_CONTENT(BASE_A + idx)));
    B_i := to_integer(unsigned(ROM_CONTENT(BASE_B + idx)));
    C_i := to_integer(unsigned(ROM_CONTENT(BASE_C + idx)));
    D_i := to_integer(unsigned(ROM_CONTENT(BASE_D + idx)(S-1 downto 0)));

    prod := A_i * B_i;

    if D_i >= 16 then
      div_res := 0;  -- shift by >=16 ? 0 in 16-bit datapath
    else
      div_res := prod / (2**D_i);
    end if;

    res := div_res + C_i;

    -- wrap to 16 bits (same behavior as std_logic_vector arithmetic)
    res := res mod (2**F);
    if res < 0 then
      res := res + (2**F);
    end if;

    return std_logic_vector(to_unsigned(res, F));
  end function;

begin

  --------------------------------------------------------------------
  -- Clock generation: 50 MHz (20 ns period)
  --------------------------------------------------------------------
  clk_gen : process
  begin
    clk <= '0';
    wait for 10 ns;
    clk <= '1';
    wait for 10 ns;
  end process;

  --------------------------------------------------------------------
  -- DUT instantiation (ALU_TOP)
  --------------------------------------------------------------------
  uut : entity work.TOP_MODULE
    generic map (
      F     => F,
      W     => W,
      S     => S,
      DEPTH => DEPTH
    )
    port map (
      clk        => clk,
      reset      => reset,
      start      => start,
      done       => done,
      ram_we_o   => ram_we_o,
      ram_addr_o => ram_addr_o,
      ram_data_o => ram_data_o,
      ram_q_o    => ram_q_o
    );

  --------------------------------------------------------------------
  -- Stimulus: reset, then one start pulse, wait for done
  --------------------------------------------------------------------
  stim_proc : process
  begin
    -- Initial reset low
    reset <= '0';
    start <= '0';
    wait for 100 ns;

    -- Release reset
    reset <= '1';
    wait for 50 ns;

    -- Start processing
    start <= '1';
    wait for 20 ns;          -- one clock cycle high
    start <= '0';

    -- Wait until all DEPTH vectors are processed
    wait until done = '1';
    -- small extra time
    wait for 100 ns;

    report "TB: All vectors processed, simulation finished." severity note;
    wait;
  end process;

  --------------------------------------------------------------------
  -- Monitor: on each RAM write, check against expected result
  --------------------------------------------------------------------
  monitor_proc : process(clk)
    variable idx       : integer;
    variable exp_val   : std_logic_vector(F-1 downto 0);
    variable exp_int   : integer;
    variable got_int   : integer;
  begin
    if rising_edge(clk) then
      if ram_we_o = '1' then
        idx := to_integer(unsigned(ram_addr_o));

        exp_val := expected_result(idx);
        exp_int := to_integer(unsigned(exp_val));
        got_int := to_integer(unsigned(ram_data_o));

        assert ram_data_o = exp_val
          report "Mismatch at idx=" & integer'image(idx) &
                 " expected=" & integer'image(exp_int) &
                 " got="      & integer'image(got_int)
          severity error;

        report "Write OK at idx=" & integer'image(idx) &
               " value=" & integer'image(got_int)
          severity note;
      end if;
    end if;
  end process;

end architecture;
