library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Adder_tb is
end entity;

architecture tb of Adder_tb is
  constant F_tb : positive := 16;
  signal A_tb, B_tb, P_tb : std_logic_vector(F_tb-1 downto 0);
  
  component Adder is
  generic(
    F : positive := 16);
    port(
      A, B : in  std_logic_vector(F-1 downto 0);
      P    : out std_logic_vector(F-1 downto 0)
    );end component;
    
    begin
  
  -- DUT instantiation
  DUT : Adder
    generic map (
      F => F_tb
    )
    port map (
      A => A_tb,
      B => B_tb,
      P => P_tb
    );

  -- Test Vector Generator
  stim_proc : process
  begin
    A_tb <= (others => '0');  B_tb <= (others => '0');  wait for 10 ns;
    A_tb <= (others => '0');  B_tb <= (others => '1');  wait for 10 ns;
    A_tb <= (others => '1');  B_tb <= (others => '0');  wait for 10 ns;
    A_tb <= (others => '1');  B_tb <= (others => '1');  wait for 10 ns;
    A_tb <= (others => '0');  B_tb <= (others => '0');  wait for 10 ns;
    A_tb <= x"0001";          B_tb <= x"0001";          wait for 10 ns;
    A_tb <= x"000F";          B_tb <= x"0001";          wait for 10 ns;
    A_tb <= x"AAAA";          B_tb <= x"5555";          wait for 10 ns;
    A_tb <= x"FFFF";          B_tb <= x"0001";          wait for 10 ns;

    -- small loop of incremental values
    for i in 0 to 15 loop
      A_tb <= std_logic_vector(to_unsigned(i, F_tb));
      B_tb <= std_logic_vector(to_unsigned(2*i, F_tb));
      wait for 10 ns;
    end loop;
    wait;  -- stop simulation
  end process;

  -- Verifier Process
  check_proc : process
    variable expected : unsigned(F_tb-1 downto 0);
  begin
    -- wait until any of these change
    wait on A_tb, B_tb, P_tb;
    
    wait for 1 ns;  -- allow combinational delay

    if now > 0 ns then   -- skip time 0
      expected := unsigned(A_tb) + unsigned(B_tb);

      if P_tb = std_logic_vector(expected) then
        report "PASS: A=" & integer'image(to_integer(unsigned(A_tb))) &
               "  B=" & integer'image(to_integer(unsigned(B_tb))) &
               "  P=" & integer'image(to_integer(unsigned(P_tb)));
      else
        report "FAIL: A=" & integer'image(to_integer(unsigned(A_tb))) &
               "  B=" & integer'image(to_integer(unsigned(B_tb))) &
               "  P=" & integer'image(to_integer(unsigned(P_tb))) &
               "  expected=" & integer'image(to_integer(expected))
          severity error;
      end if;
    end if;
  end process;

end architecture;

