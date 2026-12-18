library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity multiplier_tb is
end entity;

architecture tb of multiplier_tb is
  -- Use small widths for exhaustive testing as I'm looping over all possible cases
  constant W_tb : positive := 8;
  constant F_tb : positive := 16;

  signal A_tb, B_tb : std_logic_vector(W_tb-1 downto 0);
  signal P_tb       : std_logic_vector(F_tb-1 downto 0);

  component multiplier_opt is
    generic(
      F : positive := 16;
      W : positive := 8
    );
    port(
      A, B : in  std_logic_vector (W-1 downto 0);
      P    : out std_logic_vector (F-1 downto 0)
    );end component;  

  begin
  -- DUT instantiation
  DUT : multiplier_opt
    generic map (
      F => F_tb,
      W => W_tb )
      
    port map (
      A => A_tb,
      B => B_tb,
      P => P_tb
    );

  -- Test Vector Generator
  stim_proc : process
  begin
    -- Exhaustive test: all values of A and B
    for a_int in 0 to (2**W_tb - 1) loop
      for b_int in 0 to (2**W_tb - 1) loop
        A_tb <= std_logic_vector(to_unsigned(a_int, W_tb));
        B_tb <= std_logic_vector(to_unsigned(b_int, W_tb));
        wait for 10 ns;   -- give time for combinational logic to settle
      end loop;
    end loop;
    wait;
  end process;

  -- Verifier Process
  check_proc : process
    variable a_int, b_int       : integer;
    variable expected_int       : integer;
    variable expected_vec       : std_logic_vector(F_tb-1 downto 0);
  begin
    -- wait until something changes
    wait on A_tb, B_tb, P_tb;
    wait for 1 ns;  -- small delay for combinational path

    if now > 0 ns then  -- ignore time 0
      -- Convert inputs to integers
      a_int := to_integer(unsigned(A_tb));
      b_int := to_integer(unsigned(B_tb));

      -- Integer multiplication (reference model)
      expected_int := a_int * b_int;

      -- Convert expected back to F_tb-bit vector
      expected_vec := std_logic_vector(to_unsigned(expected_int, F_tb));

      -- Compare DUT vs expected
      if P_tb = expected_vec then
        report "PASS: A=" & integer'image(a_int) &
               "  B=" & integer'image(b_int) &
               "  P=" & integer'image(to_integer(unsigned(P_tb)));
      else
        report "FAIL: A=" & integer'image(a_int) &
               "  B=" & integer'image(b_int) &
               "  P=" & integer'image(to_integer(unsigned(P_tb))) &
               "  expected=" & integer'image(expected_int)
          severity error;
      end if;
    end if;
  end process;

end architecture;

