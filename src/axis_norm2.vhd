library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity axis_norm2 is
generic(
    AXI_MODE   : integer := 1;
    DATA_WIDTH : integer := 8
);
port(
    clk      : in  std_logic;
    rst_n    : in  std_logic;

    -- upstream interface
    s_tvalid  : in  std_logic;
    s_A_tdata : in  std_logic_vector(DATA_WIDTH-1 downto 0);
    s_B_tdata : in  std_logic_vector(DATA_WIDTH-1 downto 0);
    s_tready  : out std_logic;
    s_tlast   : in  std_logic;

    -- downstream interface
    m_tvalid : out std_logic;
    m_tdata  : out std_logic_vector(2*DATA_WIDTH downto 0);
    m_tready : in  std_logic;
    m_tlast  : out std_logic
);
end axis_norm2;

architecture rtl of axis_norm2 is

    constant NB_STAGES    : integer := 2;
    constant SQR_WIDTH    : integer := 2*DATA_WIDTH;
    constant RESULT_WIDTH : integer := 2*DATA_WIDTH + 1;
    constant PIPE_WIDTH   : integer := 2*SQR_WIDTH;

    type t_pipe_data_pre_skid is array (0 to NB_STAGES-1) of std_logic_vector(PIPE_WIDTH-1 downto 0);
    type t_pipe_data      is array (0 to NB_STAGES)   of std_logic_vector(PIPE_WIDTH-1 downto 0);
    type t_pipe_ctrl      is array (0 to NB_STAGES)   of std_logic;

    signal pipe_data_pre_skid : t_pipe_data_pre_skid;
    signal pipe_data          : t_pipe_data;
    signal pipe_valid         : t_pipe_ctrl;
    signal pipe_ready         : t_pipe_ctrl;
    signal pipe_last          : t_pipe_ctrl;

    signal sum_sq : unsigned(RESULT_WIDTH-1 downto 0);

begin

    ---------------------------------------------------------------------------
    -- Connexions top <-> pipeline
    ---------------------------------------------------------------------------
    pipe_valid(0) <= s_tvalid;
    pipe_last(0)  <= s_tlast;
    s_tready      <= pipe_ready(0);

    m_tvalid <= pipe_valid(NB_STAGES);
    m_tlast  <= pipe_last(NB_STAGES);
    m_tdata  <= pipe_data(NB_STAGES)(RESULT_WIDTH-1 downto 0);

    pipe_ready(NB_STAGES) <= m_tready;

    ---------------------------------------------------------------------------
    -- Stage 0
    -- Multiplications : A^2 en partie haute, B^2 en partie basse
    ---------------------------------------------------------------------------
    pipe_data_pre_skid(0) <=
        std_logic_vector(unsigned(s_A_tdata) * unsigned(s_A_tdata)) &
        std_logic_vector(unsigned(s_B_tdata) * unsigned(s_B_tdata));

    ---------------------------------------------------------------------------
    -- Stage 1
    -- Somme des deux carrés
    ---------------------------------------------------------------------------
    sum_sq <=
        resize(unsigned(pipe_data(1)(PIPE_WIDTH-1 downto SQR_WIDTH)), RESULT_WIDTH) +
        resize(unsigned(pipe_data(1)(SQR_WIDTH-1 downto 0)), RESULT_WIDTH);

    pipe_data_pre_skid(1) <=
        (PIPE_WIDTH-1 downto RESULT_WIDTH => '0') & std_logic_vector(sum_sq);

    ---------------------------------------------------------------------------
    -- AXI skid stages
    ---------------------------------------------------------------------------
    GEN_SKID : for i in 0 to NB_STAGES-1 generate
    begin

        U_SKID : entity work.axi_skid
        generic map (
            MODE       => AXI_MODE,
            DATA_WIDTH => PIPE_WIDTH
        )
        port map (
            clk      => clk,
            rst_n    => rst_n,

            s_tvalid => pipe_valid(i),
            s_tdata  => pipe_data_pre_skid(i),
            s_tready => pipe_ready(i),
            s_tlast  => pipe_last(i),

            m_tvalid => pipe_valid(i+1),
            m_tdata  => pipe_data(i+1),
            m_tready => pipe_ready(i+1),
            m_tlast  => pipe_last(i+1)
        );

    end generate;

end rtl;