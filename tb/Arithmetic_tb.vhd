library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Arithmetic_tb is
end entity;

architecture tb of Arithmetic_tb is
  constant W_tb       : positive :=  8;   -- A,B,C width
  constant F_tb       : positive := 16;   -- P width
  constant S_tb       : positive :=  4;   -- D width
  constant CLK_PERIOD : time     := 10 ns;

  -- explicit zero constant, used in many test cases
  constant ZERO_P : std_logic_vector(F_tb-1 downto 0) := (others => '0');

  -- DUT signals
  signal clk_tb   : std_logic := '0';
  signal reset_tb : std_logic := '1';  -- active LOW
  signal load_tb  : std_logic := '0';

  signal A_tb, B_tb, C_tb : std_logic_vector(W_tb-1 downto 0);
  signal D_tb             : std_logic_vector(S_tb-1 downto 0);

  signal P_tb      : std_logic_vector(F_tb-1 downto 0);
  signal status_tb : std_logic_vector(1 downto 0);

  -- reference result for current test (16 bits, same as F_tb)
  signal expected_P : std_logic_vector(F_tb-1 downto 0) := (others => '0');

  -- Helper: show std_logic_vector as "0101..." string to avoid getting errors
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

  component Arithmetic is
  generic(
    F : positive := 16;
    W : positive :=  8;
    S : positive := 4
  );
  port(
    -- inputs          : A,B,C,D
    -- control signals : load, reset, clk
    -- output          : P
    -- processing stage: status
    A, B, C            : in  std_logic_vector (W-1 downto 0);
    D                  : in  std_logic_vector (S-1 downto 0);
    load, reset, clk   : in  std_logic;
    P                  : out std_logic_vector (F-1 downto 0);
    status             : out std_logic_vector (1 downto 0)
  );end component;

begin
  -- DUT instantiation
  DUT : Arithmetic
    generic map (
      F => F_tb,
      W => W_tb,
      S => S_tb
    )
    port map (
      A      => A_tb,
      B      => B_tb,
      C      => C_tb,
      D      => D_tb,
      load   => load_tb,
      reset  => reset_tb,
      clk    => clk_tb,
      P      => P_tb,
      status => status_tb
    );

  -- Clock generation
  clk_proc : process
  begin
    clk_tb <= '0';
    wait for CLK_PERIOD/2;
    clk_tb <= '1';
    wait for CLK_PERIOD/2;
  end process;


  -- Test Vector Generator
  stim_proc : process

    -- one test: A,B,C are 8-bit slv, D is 4-bit slv
    procedure run_test(
      constant a_slv : in std_logic_vector(W_tb-1 downto 0);
      constant b_slv : in std_logic_vector(W_tb-1 downto 0);
      constant c_slv : in std_logic_vector(W_tb-1 downto 0);
      constant d_slv : in std_logic_vector(S_tb-1 downto 0)
    ) is
      -- unsigned vars for reference computation
      variable uA    : unsigned(W_tb-1 downto 0);
      variable uB    : unsigned(W_tb-1 downto 0);
      variable prod  : unsigned(2*W_tb-1 downto 0);  -- 2*W_tb = 16 bits
      variable div_u : unsigned(F_tb-1 downto 0);    -- 16 bits
      variable C_ext : unsigned(F_tb-1 downto 0);    -- 16 bits
      variable sum_u : unsigned(F_tb-1 downto 0);    -- 16 bits
      variable sh    : integer;
    begin
      -- Drive inputs as std_logic_vector
      A_tb <= a_slv;
      B_tb <= b_slv;
      C_tb <= c_slv;
      D_tb <= d_slv;

      -- Reference: P = (A * B) / 2^D + C
      -- 8x8 -> 16 bits using unsigned
      uA   := unsigned(a_slv);
      uB   := unsigned(b_slv);
      prod := uA * uB;   -- result is 2*W_tb bits (16 bits)

      sh := to_integer(unsigned(d_slv));
      if sh >= F_tb then
        div_u := (others => '0');
      else
        div_u := shift_right(prod, sh);  -- same width as prod (16 bits)
      end if;

      C_ext := resize(unsigned(c_slv), F_tb);
      sum_u := div_u + C_ext;

      expected_P <= std_logic_vector(sum_u);

      -- Handshake: Idle -> Operand Load -> Processing -> Done
      -- ensure Idle first (load=0)
      load_tb <= '0';
      wait until rising_edge(clk_tb);

      -- Operand-load row: one clock with load=1
      load_tb <= '1';
      wait until rising_edge(clk_tb);   -- operands latched
      load_tb <= '0';

      -- Wait until DUT reaches Done (status="11")
      loop
        wait until rising_edge(clk_tb);
        exit when (status_tb = "11");
      end loop;

      -- give checker one more clock to print PASS/FAIL
      wait until rising_edge(clk_tb);
    end procedure;

  begin
    -- Reset row: reset='0' ? P=0, status=01
    reset_tb   <= '0';           -- assert reset (active low)
    load_tb    <= '0';
    A_tb       <= (others => '0');
    B_tb       <= (others => '0');
    C_tb       <= (others => '0');
    D_tb       <= (others => '0');
    expected_P <= ZERO_P;

    wait for 3*CLK_PERIOD;

    -- Release reset ? Idle (reset=1, load=0)
    reset_tb <= '1';
    wait until rising_edge(clk_tb);

    -- Functional tests: all inputs given as 8-bit std_logic_vector
    -- all zeros
    run_test(
      a_slv => x"00",
      b_slv => x"00",
      c_slv => x"00",
      d_slv => "0000"
    );

    -- smallest non-zero
    run_test(
      a_slv => x"01",
      b_slv => x"01",
      c_slv => x"00",
      d_slv => "0000"
    );

    -- random mid-range
    run_test(
      a_slv => x"05",  -- 5
      b_slv => x"07",  -- 7
      c_slv => x"03",  -- 3
      d_slv => "0001"  -- /2
    );

    -- bigger, but safe
    run_test(
      a_slv => x"FF",  -- 255
      b_slv => x"0F",  -- 15
      c_slv => x"0A",  -- 10
      d_slv => "0010"  -- /4
    );

    -- A max, B max, no shift
    run_test(
      a_slv => x"FF",
      b_slv => x"FF",
      c_slv => x"00",
      d_slv => "0000"
    );

    -- A max, B max, max shift (D=15)
    run_test(
      a_slv => x"FF",
      b_slv => x"FF",
      c_slv => x"01",
      d_slv => "1111"
    );

    -- B=0 ? result ? C
    run_test(
      a_slv => x"13",
      b_slv => x"00",
      c_slv => x"09",
      d_slv => "0011"
    );

    -- A=0 ? result ? C
    run_test(
      a_slv => x"00",
      b_slv => x"17",
      c_slv => x"04",
      d_slv => "0010"
    );

    -- Corner: reset during processing
    A_tb <= x"10";
    B_tb <= x"20";
    C_tb <= x"00";
    D_tb <= "0001";

    -- we don't care expected result here, just reset behaviour
    expected_P <= ZERO_P;

    -- start operation
    load_tb <= '0';
    wait until rising_edge(clk_tb);
    load_tb <= '1';
    wait until rising_edge(clk_tb);  -- operands latched
    load_tb <= '0';

    -- assert reset while "processing"
    reset_tb <= '0';
    wait for 2*CLK_PERIOD;
    reset_tb <= '1';

    wait for 3*CLK_PERIOD;

    report "All test vectors applied." severity note;
    wait;
  end process;

  -- CHECKER PROCESS
  check_proc : process
    variable last_status : std_logic_vector(1 downto 0) := "00";
  begin
    wait until rising_edge(clk_tb);

    -- Check reset row
    if reset_tb = '0' then
      if (P_tb = ZERO_P) and (status_tb = "01") then
        report "PASS Reset: P=0, status=1" severity note;
      else
        report "FAIL Reset: P=" & slv_to_str(P_tb) &
               " status=" & slv_to_str(status_tb) &
               " (expected P=0, status=01)" severity error;
      end if;
      last_status := status_tb;

    else
      -- Only check when we see a *new* DONE event: (not 11 -> 11)
      if (last_status /= "11") and (status_tb = "11") then
        if P_tb = expected_P then
          report "PASS Done: A=" & slv_to_str(A_tb) &
                 " B=" & slv_to_str(B_tb) &
                 " C=" & slv_to_str(C_tb) &
                 " D=" & slv_to_str(D_tb) &
                 " P=" & slv_to_str(P_tb) severity note;
        else
          report "FAIL Done: A=" & slv_to_str(A_tb) &
                 " B=" & slv_to_str(B_tb) &
                 " C=" & slv_to_str(C_tb) &
                 " D=" & slv_to_str(D_tb) &
                 " P=" & slv_to_str(P_tb) &
                 " expected=" & slv_to_str(expected_P) severity error;
        end if;
      end if;

      -- update last_status for next cycle
      last_status := status_tb;
    end if;
  end process;

end architecture;

