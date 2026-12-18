library ieee;
use ieee.std_logic_1164.all;
use work.all;

entity Arithmetic is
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
end Arithmetic;

architecture struct of Arithmetic is

  -- Components (datapath blocks)
  component multiplier_opt is
    generic(
      F : positive := 16;
      W : positive := 8
    );
    port(
      A, B : in  std_logic_vector(W-1 downto 0);
      P    : out std_logic_vector(F-1 downto 0)
    );
  end component;

  component Shift_Div is
    generic(
      F : positive := 16;
      S : positive := 4
    );
    port(
      in1    : in  std_logic_vector(F-1 downto 0);
      shift  : in  std_logic_vector(S-1 downto 0);
      result : out std_logic_vector(F-1 downto 0)
    );
  end component;

  component Adder is
    generic(
      F : positive := 16
    );
    port(
      A, B : in  std_logic_vector(F-1 downto 0);
      P    : out std_logic_vector(F-1 downto 0)
    );
  end component;

  -- Datapath registers
  signal A_reg, B_reg, C_reg    : std_logic_vector(W-1 downto 0);
  signal D_reg                  : std_logic_vector(S-1 downto 0);
  signal A_next, B_next, C_next : std_logic_vector(W-1 downto 0);
  signal D_next                 : std_logic_vector(S-1 downto 0);

  signal P_reg                  : std_logic_vector(F-1 downto 0);

  
  signal SD_reg     : std_logic_vector(F-1 downto 0);


  -- next values for datapath registers
  signal P_next : std_logic_vector(F-1 downto 0);

  -- combinational datapath signals
  signal Multi, SD, Ext, Add : std_logic_vector(F-1 downto 0);

  -- Control path: FSM
  type state_type is (S_IDLE, S_PROCESS, S_DONE);
  signal state_reg, state_next : state_type;

  -- control signals from FSM to datapath
  signal ld_operands : std_logic;  -- load A_reg,B_reg,C_reg,D_reg
  signal ld_result   : std_logic;  -- load P_reg

begin

  -- Structural datapath
  -- Multiplier: Multi = A_reg * B_reg
  St1 : multiplier_opt
    generic map (F => F, W => W)
    port map (A => A_reg, B => B_reg, P => Multi);

  -- Shift/Div: SD = Multi / 2^D_reg
  St2 : Shift_Div
    generic map (F => F, S => S)
    port map (in1 => Multi, shift => D_reg, result => SD);

  -- Zero-extend C to F bits
  Ext(F-1 downto W) <= (others => '0');
  Ext(W-1 downto 0) <= C_reg;

  -- Adder: Add = SD + Ext(C)
  St3 : Adder
    generic map (F => F)
    port map (A => SD, B => Ext, P => Add);

  -- Datapath register process (separate from control)
  dp_reg : process(clk, reset)
  begin
    if reset = '0' then            -- asynchronous active-low reset
      A_reg    <= (others => '0');
      B_reg    <= (others => '0');
      C_reg    <= (others => '0');
      D_reg    <= (others => '0');
      P_reg    <= (others => '0');
    elsif (clk'event and clk='1') then
      -- load operands when FSM asserts ld_operands
      if ld_operands = '1' then
        A_reg <= A_next;
        B_reg <= B_next;
        C_reg <= C_next;
        D_reg <= D_next;
      end if;

      -- latch result when FSM asserts ld_result
      if ld_result = '1' then
        P_reg <= P_next;
      end if;
    end if;
  end process;

  P <= P_reg;                      -- output result

  -- FSM: state register (control path)
  ctrl_reg : process(clk, reset)
  begin
    if (reset = '0') then
      state_reg <= S_IDLE;
    elsif (clk'event and clk='1') then
      state_reg <= state_next;
    end if;
  end process;

  -- FSM: next-state and control logic
  ctrl_comb : process(state_reg, load)
  begin
    -- defaults
    ld_operands <= '0';
    ld_result   <= '0';
    state_next  <= state_reg;

    case state_reg is
      -- IDLE: wait for load=1, then capture A,B,C,D
      when S_IDLE =>
        if load = '1' then
          ld_operands <= '1';
          state_next  <= S_PROCESS;
        end if;

      -- PROCESS: datapath is purely combinational; Add already has
      -- (A*B)/2^D + C based on A_reg,B_reg,C_reg,D_reg from previous cycle.
      when S_PROCESS =>
        ld_result  <= '1';        -- latch Add into P_reg
        state_next <= S_DONE;

      -- DONE: P_reg is valid. New load starts next operation.
      when S_DONE =>
        if load = '1' then
          ld_operands <= '1';
          state_next  <= S_PROCESS;
        else
          state_next  <= S_IDLE;
        end if;
    end case;
  end process;
    
    -- data path: routing multiplexer  
  dp_next : process(state_reg, load,
                    A_reg, B_reg, C_reg, D_reg,
                    P_reg, A, B, C, D, Add)
  begin
    -- default: hold previous values
    A_next <= A_reg;
    B_next <= B_reg;
    C_next <= C_reg;
    D_next <= D_reg;
    P_next <= P_reg;

    case state_reg is
      -- In IDLE or DONE, with load='1', capture new operands
      when S_IDLE | S_DONE =>
        if load = '1' then
          A_next <= A;
          B_next <= B;
          C_next <= C;
          D_next <= D;
        end if;

      -- In PROCESS, capture the computed result
      when S_PROCESS =>
        P_next <= Add;
    end case;
  end process;


  -- Status output (Moore), following the table
  -- While reset=0: status = "01" (Reset).
  -- Otherwise: based only on current state.
  status <= "01" when reset = '0' else
            "00" when state_reg = S_IDLE else   -- Idle
            "10" when state_reg = S_PROCESS else-- Processing
            "11";                                -- Done (S_DONE)

end struct;