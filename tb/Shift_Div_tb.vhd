library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity shift_div_tb is
end entity;

architecture tb of shift_div_tb is
  constant F : positive := 16;
  constant S : positive := 4;

  -- DUT ports
  signal in1    : std_logic_vector(F-1 downto 0);
  signal shift  : std_logic_vector(S-1 downto 0);
  signal result : std_logic_vector(F-1 downto 0);

  -- helper: convert std_logic_vector to "0101..." string (no integer overflow)
  function slv_to_str(v : std_logic_vector) return string is
    variable bits : string(1 to v'length);
    variable k : integer := 1;
  begin
    -- v'range for (F-1 downto 0) iterates MSB ? LSB
    for i in v'range loop
      if v(i) = '1' then
        bits(k) := '1';
      else
        bits(k) := '0';
      end if;
      k := k + 1;
    end loop;
    return bits;
  end function;

  component Shift_Div is
    generic(
      F : positive := 16;
      S : positive := 4
    );
    port(
      in1    : in  std_logic_vector(F-1 downto 0);
      shift  : in  std_logic_vector(S-1 downto 0);
      result : out std_logic_vector(F-1 downto 0)
    );end component;
  
begin
  -- DUT instantiation
  DUT: shift_div
    generic map (F => F, S => S)
    port map (
      in1    => in1,
      shift  => shift,
      result => result
    );

  -- Test Vector Generator
  stim: process
    variable tmp : std_logic_vector(F-1 downto 0);
  begin
    -- loop over all shift amounts the control can represent (0..15)
    for sh in 0 to (2**S - 1) loop
      shift <= std_logic_vector(to_unsigned(sh, S));

      -- 1) all zeros
      in1 <= (others => '0');
      wait for 2 ns;

      -- 2) all ones
      in1 <= (others => '1');
      wait for 2 ns;

      -- 3) LSB = 1 (bit 0)
      tmp := (others => '0');
      tmp(0) := '1';
      in1 <= tmp;
      wait for 2 ns;

      -- 4) MSB = 1 (bit 15 for F=16)
      tmp := (others => '0');
      tmp(F-1) := '1';
      in1 <= tmp;
      wait for 2 ns;

      -- 5) 0xAAAA (pattern 1010 1010 1010 1010 for 16 bits)
      in1 <= x"AAAA";
      wait for 2 ns;

      -- 6) 0x5555 (pattern 0101 0101 0101 0101 for 16 bits)
      in1 <= x"5555";
      wait for 2 ns;

      -- 7) walking-1 over all 16 bit positions
      for bitpos in 0 to F-1 loop
        tmp := (others => '0');
        tmp(bitpos) := '1';
        in1 <= tmp;
        wait for 2 ns;
      end loop;
    end loop;

    wait;
  end process;

  -- Verifier Process
  checker: process
    variable sh    : natural;
    variable exp   : unsigned(F-1 downto 0);
    variable exp_v : std_logic_vector(F-1 downto 0);
  begin
    wait on in1, shift, result;  -- wake on any change
    wait for 1 ns;               -- small settle time (combinational)

    if now > 0 ns then  -- ignore time 0
      sh    := to_integer(unsigned(shift));
      exp   := shift_right(unsigned(in1), sh);
      exp_v := std_logic_vector(exp);
      
    if result = exp_v then
      report "PASS  in1=" & slv_to_str(in1) &
             " shift=" & integer'image(sh) &
             " out=" & slv_to_str(result);
    else
      report "FAIL  in1=" & slv_to_str(in1) &
             " shift=" & integer'image(sh) &
             " out=" & slv_to_str(result) &
             " exp=" & slv_to_str(exp_v)
        severity error;
    end if;
  end if;
  end process;

end tb;

