library ieee;
use ieee.std_logic_1164.all;
use work.all;

entity multiplier_opt is
  generic(
    F : positive := 16;  -- product width (>= 2*W)
    W : positive := 8    -- operand width
  );
  port(
    A, B : in  std_logic_vector(W-1 downto 0);
    P    : out std_logic_vector(F-1 downto 0)
  );
end multiplier_opt;

architecture tree of multiplier_opt is

  -- Structural Adder component (same as your existing one)
  component Adder is
    generic(
      F : positive := 16
    );
    port(
      A, B : in  std_logic_vector(F-1 downto 0);
      P    : out std_logic_vector(F-1 downto 0)
    );
  end component;

  -- One-dimensional vector array
  type vec_array_F is array (natural range <>) of std_logic_vector(F-1 downto 0);

  -- Partial products: W rows of F bits
  signal partial : vec_array_F(0 to W-1);

  -- Helper: number of reduction levels = ceil(log2(W))
  -- Used ONLY to size the tree; it does NOT synthesize to hardware.
  function ceil_log2(n : natural) return natural is
    variable v : natural := 1;
    variable r : natural := 0;
  begin
    while v < n loop
      v := v * 2;
      r := r + 1;
    end loop;
    return r;
  end function;

  constant LEVELS : natural := ceil_log2(W);

  -- A "row" of the tree (one level) = W vectors of width F
  subtype tree_row_t is vec_array_F(0 to W-1);

  -- All levels of the tree: LEVELS+1 rows
  type tree_levels_t is array (natural range <>) of tree_row_t;
  signal tree_nodes : tree_levels_t(0 to LEVELS);

begin
  -- Generate partial products
  width_check : assert (F >= 2*W)
    report "In multiplier: F must be at least 2*W"
    severity failure;

  gen_pp : for i in 0 to W-1 generate
  begin
    -- bits below i are 0
    low_bits : if i > 0 generate
      partial(i)(i-1 downto 0) <= (others => '0');
    end generate low_bits;

    -- bits i..i+W-1 = A(j) AND B(i), shifted by i
    mid_bits : for j in 0 to W-1 generate
    begin
      partial(i)(i+j) <= A(j) and B(i);
    end generate mid_bits;

    -- bits above i+W-1 are 0 (if they exist)
    high_bits : if F > i+W generate
    begin
      partial(i)(F-1 downto i+W) <= (others => '0');
    end generate high_bits;
  end generate gen_pp;

  -- Level 0 of the tree is just the partial rows
  init_level0 : for i in 0 to W-1 generate
  begin
    tree_nodes(0)(i) <= partial(i);
  end generate init_level0;

  -- Adder reduction tree
  -- Level L has N_cur = ceil(W / 2^L) valid nodes.
  -- We add them pairwise; odd leftover is forwarded to next level.
  gen_levels : for L in 0 to LEVELS-1 generate
    constant N_cur : natural := (W + (2**L) - 1) / (2**L);
    begin
    gen_pairs : for k in 0 to W-1 generate
      constant left_idx  : integer := 2*k;
      constant right_idx : integer := 2*k + 1;
    begin
      -- Case 1: full pair -> use Adder
      with_pair : if (left_idx < N_cur) and (right_idx < N_cur) generate
      begin
        ADD_inst : Adder
          generic map (F => F)
          port map(
            A => tree_nodes(L)(left_idx),
            B => tree_nodes(L)(right_idx),
            P => tree_nodes(L+1)(k)
          );
      end generate with_pair;

      -- Case 2: only left exists -> pass it up
      left_only : if (left_idx < N_cur) and not (right_idx < N_cur) generate
      begin
        tree_nodes(L+1)(k) <= tree_nodes(L)(left_idx);
      end generate left_only;

      -- Case 3: no valid node here -> tie to zero
      unused : if (left_idx >= N_cur) generate
      begin
        tree_nodes(L+1)(k) <= (others => '0');
      end generate unused;

    end generate gen_pairs;

  end generate gen_levels;

  -- Final product
  P <= tree_nodes(LEVELS)(0);

end architecture tree;
