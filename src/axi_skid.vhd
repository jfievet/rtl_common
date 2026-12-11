library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity axi_skid is
generic(
    MODE       : integer := 1;
    DATA_WIDTH : integer := 8
);
port(
    clk      : in  std_logic;
    rst_n    : in  std_logic;

    -- upstream interface
    s_tvalid : in  std_logic;
    s_tdata  : in  std_logic_vector(DATA_WIDTH-1 downto 0);
    s_tready : out std_logic;
    s_tlast  : in  std_logic;

    -- downstream interface
    m_tvalid : out std_logic;
    m_tdata  : out std_logic_vector(DATA_WIDTH-1 downto 0);
    m_tready : in  std_logic;
    m_tlast  : out std_logic
);
end axi_skid;

architecture rtl of axi_skid is

    -- signal declarations

    signal s_tready_int : std_logic;
    signal m_tvalid_int : std_logic;

    signal overflow_data_reg  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal overflow_data_comb : std_logic_vector(DATA_WIDTH-1 downto 0);

    signal overflow_valid_reg  : std_logic;
    signal overflow_valid_comb : std_logic;

    signal overflow_tlast_reg  : std_logic;
    signal overflow_tlast_comb : std_logic;

    signal main_data_reg  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal main_data_comb : std_logic_vector(DATA_WIDTH-1 downto 0);

    signal main_valid_reg  : std_logic;
    signal main_valid_comb : std_logic;

    signal main_tlast_reg  : std_logic;
    signal main_tlast_comb : std_logic;

    signal m_tdata_int  : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal m_tlast_int  : std_logic;

begin

---------------------------------------------------------------------------------
-- Combinatorial
---------------------------------------------------------------------------------

GEN_MODE_OFF : if MODE = 0 generate

    s_tready_int <= '0';
    m_tvalid_int <= '0';

    overflow_data_comb  <= overflow_data_reg;
    overflow_valid_comb <= overflow_valid_reg;
    overflow_tlast_comb <= overflow_tlast_reg;

    main_data_comb  <= main_data_reg;
    main_valid_comb <= main_valid_reg;
    main_tlast_comb <= main_tlast_reg;

    m_tdata_int <= (others => '0');
    m_tlast_int <= '0';

end generate;

GEN_MODE_SKID_BUFFER : if MODE = 1 generate

    s_tready_int <= not overflow_valid_reg;

    m_tvalid_int <= overflow_valid_reg or main_valid_reg;

    m_tdata_int <= overflow_data_reg
        when overflow_valid_reg = '1'
        else main_data_reg;

    m_tlast_int <= overflow_tlast_reg
        when overflow_valid_reg = '1'
        else main_tlast_reg;

    main_valid_comb <= s_tvalid
        when s_tready_int = '1'
        else main_valid_reg;

    main_data_comb <= s_tdata
        when s_tready_int = '1'
        else main_data_reg;

    main_tlast_comb <= s_tlast
        when s_tready_int = '1'
        else main_tlast_reg;

    overflow_valid_comb <= '0'
        when m_tready = '1'
        else
            main_valid_reg
        when s_tready_int = '1' and m_tready = '0'
        else
            overflow_valid_reg;

    overflow_data_comb <= main_data_reg
        when s_tready_int = '1' and m_tready = '0'
        else
            overflow_data_reg;

    overflow_tlast_comb <= main_tlast_reg
        when s_tready_int = '1' and m_tready = '0'
        else
            overflow_tlast_reg;

end generate;

GEN_MODE_COMBI_BACKPRESSURE : if MODE = 2 generate

    s_tready_int <= m_tready or not m_tvalid_int;

    main_valid_comb <= s_tvalid
        when s_tready_int = '1'
        else main_valid_reg;

    main_data_comb <= s_tdata
        when s_tready_int = '1'
        else main_data_reg;

    main_tlast_comb <= s_tlast
        when s_tready_int = '1'
        else main_tlast_reg;

    overflow_valid_comb <= overflow_valid_reg;
    overflow_data_comb  <= overflow_data_reg;
    overflow_tlast_comb <= overflow_tlast_reg;

    m_tvalid_int <= main_valid_reg;
    m_tdata_int  <= main_data_reg;
    m_tlast_int  <= main_tlast_reg;

end generate;

---------------------------------------------------------------------------------
-- Registered
---------------------------------------------------------------------------------

GEN_REG_MODE1 : if MODE = 1 generate

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            overflow_data_reg  <= (others => '0');
            overflow_valid_reg <= '0';
            overflow_tlast_reg <= '0';

            main_data_reg  <= (others => '0');
            main_valid_reg <= '0';
            main_tlast_reg <= '0';

        elsif rising_edge(clk) then
            overflow_data_reg  <= overflow_data_comb;
            overflow_valid_reg <= overflow_valid_comb;
            overflow_tlast_reg <= overflow_tlast_comb;

            main_data_reg  <= main_data_comb;
            main_valid_reg <= main_valid_comb;
            main_tlast_reg <= main_tlast_comb;
        end if;
    end process;

end generate;

GEN_REG_MODE2 : if MODE = 2 generate

    process(clk, rst_n)
    begin
        if rst_n = '0' then
            main_data_reg  <= (others => '0');
            main_valid_reg <= '0';
            main_tlast_reg <= '0';

            overflow_data_reg  <= (others => '0');
            overflow_valid_reg <= '0';
            overflow_tlast_reg <= '0';

        elsif rising_edge(clk) then
            main_data_reg  <= main_data_comb;
            main_valid_reg <= main_valid_comb;
            main_tlast_reg <= main_tlast_comb;

            overflow_data_reg  <= overflow_data_comb;
            overflow_valid_reg <= overflow_valid_comb;
            overflow_tlast_reg <= overflow_tlast_comb;
        end if;
    end process;

end generate;

---------------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------------

    s_tready <= s_tready_int;
    m_tvalid <= m_tvalid_int;
    m_tdata  <= m_tdata_int;
    m_tlast  <= m_tlast_int;

end architecture rtl;