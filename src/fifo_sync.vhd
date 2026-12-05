library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fifo_sync is
    generic (
        G_DATA_WIDTH            : integer := 8;
        G_DEEPTH                : integer := 16;
        G_ADDR_WIDTH            : integer := 4;
        G_ALMOST_THRESHOLD      : integer := 2;
        G_ALMOST_EMPTY_THRESHOLD: integer := 2
    );
    port (
        clk         : in  std_logic;
        rst_n       : in  std_logic;
        wr_en       : in  std_logic;
        wr_data     : in  std_logic_vector(G_DATA_WIDTH-1 downto 0);
        rd_en       : in  std_logic;
        rd_data     : out std_logic_vector(G_DATA_WIDTH-1 downto 0);
        full        : out std_logic;
        almost_full : out std_logic;
        empty       : out std_logic;
        almost_empty: out std_logic
    );
end fifo_sync;

architecture rtl of fifo_sync is

    -- Memory
    type mem_t is array (0 to G_DEEPTH-1) of std_logic_vector(G_DATA_WIDTH-1 downto 0);
    signal mem : mem_t := (others => (others => '0'));

    -- Pointers and counters
    signal wr_ptr : unsigned(G_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal rd_ptr : unsigned(G_ADDR_WIDTH-1 downto 0) := (others => '0');
    signal used   : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');

    -- Output register
    signal rd_data_reg : std_logic_vector(G_DATA_WIDTH-1 downto 0) := (others => '0');

    -- Status
    signal full_int, empty_int, almost_full_int, almost_empty_int : std_logic := '0';

begin

    -- Write logic
    process(clk, rst_n)
    begin
        if rst_n = '0' then
            wr_ptr <= (others => '0');
        elsif rising_edge(clk) then
            if (wr_en = '1') and (full_int = '0') then
                mem(to_integer(wr_ptr)) <= wr_data;
                wr_ptr <= wr_ptr + 1;
            end if;
        end if;
    end process;

    -- Read logic
    process(clk, rst_n)
    begin
        if rst_n = '0' then
            rd_ptr <= (others => '0');
            rd_data_reg <= (others => '0');
        elsif rising_edge(clk) then
            if (rd_en = '1') and (empty_int = '0') then
                rd_data_reg <= mem(to_integer(rd_ptr));
                rd_ptr <= rd_ptr + 1;
            end if;
        end if;
    end process;

    rd_data <= rd_data_reg;

    -- Used words counter
    process(clk, rst_n)
    variable v_wr_en_and_rd_en : std_logic_vector(1 downto 0):="00";
    begin
        if rst_n = '0' then
            used <= (others => '0');
        elsif rising_edge(clk) then
            v_wr_en_and_rd_en := wr_en & rd_en;
            case (v_wr_en_and_rd_en) is
                when "10" => -- Write only
                    if full_int = '0' then
                        used <= used + 1;
                    end if;
                when "01" => -- Read only
                    if empty_int = '0' then
                        used <= used - 1;
                    end if;
                when others => -- Both or none
                    null;
            end case;
        end if;
    end process;

    -- Status logic
    full_int        <= '1' when used = G_DEEPTH else '0';
    almost_full_int <= '1' when used >= (G_DEEPTH - G_ALMOST_THRESHOLD) else '0';
    empty_int       <= '1' when used = 0 else '0';
    almost_empty_int<= '1' when used <= G_ALMOST_EMPTY_THRESHOLD else '0';

    -- Output assignments
    full        <= full_int;
    almost_full <= almost_full_int;
    empty       <= empty_int;
    almost_empty<= almost_empty_int;

end rtl;