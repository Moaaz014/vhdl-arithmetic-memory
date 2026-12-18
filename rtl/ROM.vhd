library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.STD_LOGIC_UNSIGNED.ALL;

entity ROM is
  generic(
    ADDR_WIDTH : positive := 9;  -- 512 locations
    DATA_WIDTH : positive := 8   -- byte addressable
  );
  port(
    clk  : in  std_logic;
    addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
    q    : out std_logic_vector(DATA_WIDTH-1 downto 0)
  );
end entity ROM;

architecture struct of ROM is
  subtype word_t is std_logic_vector(DATA_WIDTH-1 downto 0);
  type mem_t is array (0 to (2**ADDR_WIDTH - 1)) of word_t;

  -- ROM contents
  --  A[0..127]  : addresses 0   .. 127
  --  B[0..127]  : addresses 128 .. 255
  --  C[0..127]  : addresses 256 .. 383
  --  D[0..127]  : addresses 384 .. 511  (only LS 4 bits are used)
  
  -- For indices 0..15 of each array I used corner cases to be tested in TB:
  -- Remaining entries are 0x00.
  
  constant ROM_CONTENT : mem_t := (
    ---------------- A[0..127]  ? addr 0..127 ----------------
    -- i=0  : A=0x00              (all zero)
      0   => x"00",
    -- i=1  : A=0x01              (small numbers, D=1)
      1   => x"01",
    -- i=2  : A=0xFF              (max * max, D=2)
      2   => x"FF",
    -- i=3  : A=0xFF              (max * max + C, D=3)
      3   => x"FF",
    -- i=4  : A=0xFF              (max * 1, mid shift)
      4   => x"FF",
    -- i=5  : A=0xFF              (max * 1 + big C, D=5)
      5   => x"FF",
    -- i=6  : A=0x80              (MSB = 1)
      6   => x"80",
    -- i=7  : A=0x7F              (just below 0x80)
      7   => x"7F",
    -- i=8  : A=0x80              (large shift, D=8)
      8   => x"80",
    -- i=9  : A=0x02
      9   => x"02",
    -- i=10 : A=0xAA              (1010... pattern)
     10   => x"AA",
    -- i=11 : A=0x55              (0101... pattern)
     11   => x"55",
    -- i=12 : A=0xFE              (near-max)
     12   => x"FE",
    -- i=13 : A=0x10
     13   => x"10",
    -- i=14 : A=0x04
     14   => x"04",
    -- i=15 : A=0xC3
     15   => x"C3",

    -- Remaining A[] entries (not special ? set to 0)
     16 to 127 => x"00",


    ---------------- B[0..127]  ? addr 128..255 ----------------
    -- i=0  : B=0x00
    128   => x"00",
    -- i=1  : B=0x01
    129   => x"01",
    -- i=2  : B=0xFF
    130   => x"FF",
    -- i=3  : B=0xFF
    131   => x"FF",
    -- i=4  : B=0x01
    132   => x"01",
    -- i=5  : B=0x01
    133   => x"01",
    -- i=6  : B=0x80
    134   => x"80",
    -- i=7  : B=0x7F
    135   => x"7F",
    -- i=8  : B=0x02
    136   => x"02",
    -- i=9  : B=0x02
    137   => x"02",
    -- i=10 : B=0x55
    138   => x"55",
    -- i=11 : B=0xAA
    139   => x"AA",
    -- i=12 : B=0xFE
    140   => x"FE",
    -- i=13 : B=0x20
    141   => x"20",
    -- i=14 : B=0x08
    142   => x"08",
    -- i=15 : B=0x3C
    143   => x"3C",

    -- Remaining B[] entries
    144 to 255 => x"00",


    ---------------- C[0..127]  ? addr 256..383 ----------------
    -- i=0  : C=0x00
    256   => x"00",
    -- i=1  : C=0x01
    257   => x"01",
    -- i=2  : C=0x00           (max*max, no C)
    258   => x"00",
    -- i=3  : C=0xFF           (max*max + max)
    259   => x"FF",
    -- i=4  : C=0x00
    260   => x"00",
    -- i=5  : C=0xFF
    261   => x"FF",
    -- i=6  : C=0x80
    262   => x"80",
    -- i=7  : C=0x7F
    263   => x"7F",
    -- i=8  : C=0x80
    264   => x"80",
    -- i=9  : C=0xFF
    265   => x"FF",
    -- i=10 : C=0x33
    266   => x"33",
    -- i=11 : C=0xCC
    267   => x"CC",
    -- i=12 : C=0x01
    268   => x"01",
    -- i=13 : C=0x40
    269   => x"40",
    -- i=14 : C=0x0C
    270   => x"0C",
    -- i=15 : C=0xF0
    271   => x"F0",

    -- Remaining C[] entries
    272 to 383 => x"00",

    ---------------- D[0..127]  ? addr 384..511 ----------------
    -- Only the lowest 4 bits are used as D[i].
    384   => x"00",  -- D[0]  = 0
    385   => x"01",  -- D[1]  = 1
    386   => x"02",  -- D[2]  = 2
    387   => x"03",  -- D[3]  = 3
    388   => x"04",  -- D[4]  = 4
    389   => x"05",  -- D[5]  = 5
    390   => x"06",  -- D[6]  = 6
    391   => x"07",  -- D[7]  = 7
    392   => x"08",  -- D[8]  = 8
    393   => x"09",  -- D[9]  = 9
    394   => x"0A",  -- D[10] = 10
    395   => x"0B",  -- D[11] = 11
    396   => x"0C",  -- D[12] = 12
    397   => x"0D",  -- D[13] = 13
    398   => x"0E",  -- D[14] = 14
    399   => x"0F",  -- D[15] = 15

    -- Remaining D[] entries 0 shift
    400 to 511 => x"00"
  );

  signal q_reg : word_t;

begin

  -- synchronous single-port ROM
  process(clk)
  begin
    if (clk'event and clk = '1') then
      q_reg <= ROM_CONTENT(conv_integer(addr));
    end if;
  end process;

  q <= q_reg;

end architecture struct;