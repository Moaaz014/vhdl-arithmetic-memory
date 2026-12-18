library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;       -- for to_unsigned

entity Top_Module is
  generic(
    F     : positive := 16;   -- Arithmetic result width
    W     : positive := 8;    -- A,B,C width
    S     : positive := 4;    -- D width
    DEPTH : positive := 128   -- number of test vectors (0..127)
  );
  port(
    clk   : in  std_logic;
    reset : in  std_logic;    -- active-low
    start : in  std_logic;
    done  : out std_logic;

    -- debug outputs for TB
    ram_we_o   : out std_logic;
    ram_addr_o : out std_logic_vector(6 downto 0);     -- ADDR_WIDTH = 7
    ram_data_o : out std_logic_vector(F-1 downto 0);    -- data being written
    ram_q_o    : out std_logic_vector(F-1 downto 0)     -- RAM dout
  );
end entity Top_Module;

architecture struct of Top_Module is

  -- Component declarations
  component Arithmetic is
    generic(
      F : positive := 16;
      W : positive := 8;
      S : positive := 4
    );
    port(
      A, B, C          : in  std_logic_vector(W-1 downto 0);
      D                : in  std_logic_vector(S-1 downto 0);
      load, reset, clk : in  std_logic;
      P                : out std_logic_vector(F-1 downto 0);
      status           : out std_logic_vector(1 downto 0)
    );
  end component;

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

  component RAM is
    generic(
      ADDR_WIDTH : positive := 7;
      DATA_WIDTH : positive := 16
    );
    port(
      clk  : in  std_logic;
      rw   : in  std_logic;   -- write enable
      addr : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
      din  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
      dout : out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
  end component;

  -- Local constants
  constant ROM_ADDR_WIDTH : integer := 9;  -- 512 entries
  constant RAM_ADDR_WIDTH : integer := 7;  -- 128 entries

  constant BASE_A : integer :=   0;  -- A[i] at addr 0   + i
  constant BASE_B : integer := 128;  -- B[i] at addr 128 + i
  constant BASE_C : integer := 256;  -- C[i] at addr 256 + i
  constant BASE_D : integer := 384;  -- D[i] at addr 384 + i

  -- ROM interface
  signal rom_addr_reg, rom_addr_next : std_logic_vector(ROM_ADDR_WIDTH-1 downto 0);
  signal rom_q                       : std_logic_vector(7 downto 0);

  -- Arithmetic interface
  signal A_reg, A_next : std_logic_vector(W-1 downto 0);
  signal B_reg, B_next : std_logic_vector(W-1 downto 0);
  signal C_reg, C_next : std_logic_vector(W-1 downto 0);
  signal D_reg, D_next : std_logic_vector(S-1 downto 0);

  signal P_out         : std_logic_vector(F-1 downto 0);
  signal status        : std_logic_vector(1 downto 0);
  signal load_arith    : std_logic;           -- control from FSM

  -- RAM interface
  signal ram_we        : std_logic;                          -- control from FSM
  signal ram_din       : std_logic_vector(F-1 downto 0);
  signal ram_dout      : std_logic_vector(F-1 downto 0);
  signal ram_addr_reg  : std_logic_vector(RAM_ADDR_WIDTH-1 downto 0);

  -- Global control / index
  signal done_reg, done_next : std_logic;
  signal idx_reg,  idx_next  : integer range 0 to DEPTH-1;

  type state_type is (
    ST_IDLE,
    -- Read A
    ST_SET_A_ADDR,
    ST_WAIT_A,
    ST_READ_A,
    -- Read B
    ST_SET_B_ADDR,
    ST_WAIT_B,
    ST_READ_B,
    -- Read C
    ST_SET_C_ADDR,
    ST_WAIT_C,
    ST_READ_C,
    -- Read D
    ST_SET_D_ADDR,
    ST_WAIT_D,
    ST_READ_D,
    -- Arithmetic
    ST_START_ARITH,
    ST_WAIT_ARITH,
    -- RAM write + next
    ST_WRITE_RAM,
    ST_NEXT_IDX,
    ST_DONE
  );
  signal state_reg, state_next : state_type;

begin

  -- Instantiations
  -- ROM
  U_ROM : ROM
    generic map (
      ADDR_WIDTH => ROM_ADDR_WIDTH,
      DATA_WIDTH => 8
    )
    port map (
      clk  => clk,
      addr => rom_addr_reg,
      q    => rom_q
    );

  -- Arithmetic
  U_ARITH : Arithmetic
    generic map (
      F => F,
      W => W,
      S => S
    )
    port map (
      A     => A_reg,
      B     => B_reg,
      C     => C_reg,
      D     => D_reg,
      load  => load_arith,
      reset => reset,
      clk   => clk,
      P     => P_out,
      status=> status
    );

  -- RAM
  ram_din <= P_out;

  -- RAM address derived from idx_reg (single place)
  ram_addr_reg <= std_logic_vector(to_unsigned(idx_reg, RAM_ADDR_WIDTH));

  U_RAM : RAM
    generic map (
      ADDR_WIDTH => RAM_ADDR_WIDTH,
      DATA_WIDTH => F
    )
    port map (
      clk  => clk,
      rw   => ram_we,
      addr => ram_addr_reg,
      din  => ram_din,
      dout => ram_dout
    );

  -- Datapath / index / done registers
  dp_reg : process(clk, reset)
  begin
    if reset = '0' then
      idx_reg      <= 0;
      rom_addr_reg <= (others => '0');
      A_reg        <= (others => '0');
      B_reg        <= (others => '0');
      C_reg        <= (others => '0');
      D_reg        <= (others => '0');
      done_reg     <= '0';

    elsif (clk'event and clk = '1') then
      idx_reg      <= idx_next;
      rom_addr_reg <= rom_addr_next;
      A_reg        <= A_next;
      B_reg        <= B_next;
      C_reg        <= C_next;
      D_reg        <= D_next;
      done_reg     <= done_next;
    end if;
  end process;

  -- State register (control FSM)
  ctrl_reg : process(clk, reset)
  begin
    if reset = '0' then
      state_reg <= ST_IDLE;
    elsif (clk'event and clk = '1') then
      state_reg <= state_next;
    end if;
  end process;

  -- Next-state & control logic (FSM + datapath next values)
  ctrl_comb : process(
    state_reg, idx_reg,
    rom_addr_reg, rom_q,
    A_reg, B_reg, C_reg, D_reg,
    P_out, status,
    done_reg,
    start
  )
  begin
    -- defaults: hold current values
    state_next    <= state_reg;
    idx_next      <= idx_reg;

    rom_addr_next <= rom_addr_reg;
    A_next        <= A_reg;
    B_next        <= B_reg;
    C_next        <= C_reg;
    D_next        <= D_reg;
    done_next     <= done_reg;

    -- default control signals
    load_arith    <= '0';
    ram_we        <= '0';

    case state_reg is
      when ST_IDLE =>
        done_next <= '0';
        if start = '1' then
          idx_next   <= 0;
          state_next <= ST_SET_A_ADDR;
        end if;

      -- A[idx]
      when ST_SET_A_ADDR =>
        rom_addr_next <= std_logic_vector(
                           to_unsigned(BASE_A + idx_reg, ROM_ADDR_WIDTH));
        state_next    <= ST_WAIT_A;

      when ST_WAIT_A =>
        state_next <= ST_READ_A;

      when ST_READ_A =>
        A_next     <= rom_q;
        state_next <= ST_SET_B_ADDR;

      -- B[idx]
      when ST_SET_B_ADDR =>
        rom_addr_next <= std_logic_vector(
                           to_unsigned(BASE_B + idx_reg, ROM_ADDR_WIDTH));
        state_next    <= ST_WAIT_B;

      when ST_WAIT_B =>
        state_next <= ST_READ_B;

      when ST_READ_B =>
        B_next     <= rom_q;
        state_next <= ST_SET_C_ADDR;

      -- C[idx]
      when ST_SET_C_ADDR =>
        rom_addr_next <= std_logic_vector(
                           to_unsigned(BASE_C + idx_reg, ROM_ADDR_WIDTH));
        state_next    <= ST_WAIT_C;

      when ST_WAIT_C =>
        state_next <= ST_READ_C;

      when ST_READ_C =>
        C_next     <= rom_q;
        state_next <= ST_SET_D_ADDR;

      -- D[idx]
      when ST_SET_D_ADDR =>
        rom_addr_next <= std_logic_vector(
                           to_unsigned(BASE_D + idx_reg, ROM_ADDR_WIDTH));
        state_next    <= ST_WAIT_D;

      when ST_WAIT_D =>
        state_next <= ST_READ_D;

      when ST_READ_D =>
        D_next     <= rom_q(S-1 downto 0); -- only low S bits used
        state_next <= ST_START_ARITH;

      -- Start Arithmetic and wait for DONE (status="11")
      when ST_START_ARITH =>
        load_arith <= '1';           -- one-cycle load pulse
        state_next <= ST_WAIT_ARITH;

      when ST_WAIT_ARITH =>
        if status = "11" then        -- Arithmetic DONE
          state_next <= ST_WRITE_RAM;
        end if;

      -- Write P(idx) to RAM[idx]
      when ST_WRITE_RAM =>
        ram_we     <= '1';           -- write this cycle at addr = idx_reg
        state_next <= ST_NEXT_IDX;

      -- Move to next index or finish
      when ST_NEXT_IDX =>
        if idx_reg = DEPTH-1 then
          done_next  <= '1';
          state_next <= ST_DONE;
        else
          idx_next   <= idx_reg + 1;
          state_next <= ST_SET_A_ADDR;
        end if;

      when ST_DONE =>
        done_next <= '1';

    end case;
  end process;

  -- Outputs / debug
  done       <= done_reg;
  ram_we_o   <= ram_we;
  ram_addr_o <= ram_addr_reg;
  ram_data_o <= ram_din;   -- data being written into RAM
  ram_q_o    <= ram_dout;
end architecture struct;
