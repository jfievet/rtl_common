library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library vunit_lib;
context vunit_lib.vunit_context;
context vunit_lib.com_context;
context vunit_lib.data_types_context;

use vunit_lib.axi_stream_pkg.all;
use vunit_lib.stream_master_pkg.all;
use vunit_lib.stream_slave_pkg.all;
use vunit_lib.sync_pkg.all;

entity axis_norm2_tb is
generic (
    runner_cfg : string;

    g_id_length   : natural := 8;
    g_dest_length : natural := 8;
    g_user_length : natural := 8;

    g_stall_percentage_master : natural range 0 to 100 := 0;
    g_stall_percentage_slave  : natural range 0 to 100 := 0
);
end entity;

architecture rtl of axis_norm2_tb is

    constant DATA_WIDTH : integer := 8;

    --------------------------------------------------------------------------
    -- Stall config
    --------------------------------------------------------------------------

    constant min_stall_cycles : natural := 5;
    constant max_stall_cycles : natural := 15;

    constant master_stall_config : stall_config_t :=
        new_stall_config(
            stall_probability => real(g_stall_percentage_master)/100.0,
            min_stall_cycles  => min_stall_cycles,
            max_stall_cycles  => max_stall_cycles
        );

    constant slave_stall_config : stall_config_t :=
        new_stall_config(
            stall_probability => real(g_stall_percentage_slave)/100.0,
            min_stall_cycles  => min_stall_cycles,
            max_stall_cycles  => max_stall_cycles
        );

    --------------------------------------------------------------------------
    -- AXIS Master
    --------------------------------------------------------------------------

    constant master_axi_stream : axi_stream_master_t :=
        new_axi_stream_master(
            data_length => 16,
            id_length   => g_id_length,
            dest_length => g_dest_length,
            user_length => g_user_length,

            stall_config => master_stall_config,
            logger       => get_logger("master"),
            actor        => new_actor("master"),

            monitor => default_axi_stream_monitor,
            protocol_checker => default_axi_stream_protocol_checker
        );

    constant master_stream : stream_master_t :=
        as_stream(master_axi_stream);

    --------------------------------------------------------------------------
    -- AXIS Slave
    --------------------------------------------------------------------------

    constant slave_axi_stream : axi_stream_slave_t :=
        new_axi_stream_slave(
            data_length => 17,
            id_length   => g_id_length,
            dest_length => g_dest_length,
            user_length => g_user_length,

            stall_config => slave_stall_config,
            logger       => get_logger("slave"),
            actor        => new_actor("slave"),

            monitor => default_axi_stream_monitor,
            protocol_checker => default_axi_stream_protocol_checker
        );

    constant slave_stream : stream_slave_t :=
        as_stream(slave_axi_stream);

    --------------------------------------------------------------------------
    -- Clock
    --------------------------------------------------------------------------

    constant clk_const : time := 5 ns;

    signal aclk     : std_logic := '0';
    signal areset_n : std_logic := '0';

    --------------------------------------------------------------------------
    -- DUT
    --------------------------------------------------------------------------

    signal s_tvalid : std_logic;
    signal s_tready : std_logic;
    signal s_tlast  : std_logic;

    signal s_A_tdata : std_logic_vector(DATA_WIDTH-1 downto 0);
    signal s_B_tdata : std_logic_vector(DATA_WIDTH-1 downto 0);

    signal m_tvalid : std_logic;
    signal m_tready : std_logic;
    signal m_tlast  : std_logic;

    signal m_tdata : std_logic_vector(16 downto 0);

    --------------------------------------------------------------------------
    -- Master signals
    --------------------------------------------------------------------------

    signal master_axis_tvalid : std_logic;
    signal master_axis_tready : std_logic;
    signal master_axis_tdata  : std_logic_vector(15 downto 0);
    signal master_axis_tlast  : std_logic;

    signal master_axis_tkeep : std_logic_vector(1 downto 0);
    signal master_axis_tstrb : std_logic_vector(1 downto 0);

    signal master_axis_tid   : std_logic_vector(7 downto 0);
    signal master_axis_tdest : std_logic_vector(7 downto 0);
    signal master_axis_tuser : std_logic_vector(7 downto 0);

    --------------------------------------------------------------------------
    -- Slave signals
    --------------------------------------------------------------------------

    signal slave_axis_tvalid : std_logic;
    signal slave_axis_tready : std_logic;
    signal slave_axis_tdata  : std_logic_vector(16 downto 0);
    signal slave_axis_tlast  : std_logic;

    signal slave_axis_tkeep : std_logic_vector(1 downto 0);
    signal slave_axis_tstrb : std_logic_vector(1 downto 0);

    signal slave_axis_tid   : std_logic_vector(7 downto 0);
    signal slave_axis_tdest : std_logic_vector(7 downto 0);
    signal slave_axis_tuser : std_logic_vector(7 downto 0);

    --------------------------------------------------------------------------
    -- Helpers
    --------------------------------------------------------------------------

    function norm2(
        a : natural;
        b : natural
    ) return natural is
    begin
        return a*a + b*b;
    end function;

begin

    --------------------------------------------------------------------------
    -- Clock
    --------------------------------------------------------------------------

    clk_gen_pr : process
    begin
        aclk <= '1';
        wait for clk_const;
        aclk <= '0';
        wait for clk_const;
    end process;

    --------------------------------------------------------------------------
    -- Reset
    --------------------------------------------------------------------------

    rst_gen_pr : process
    begin
        areset_n <= '0';
        wait for 1 us;
        areset_n <= '1';
        wait;
    end process;

    --------------------------------------------------------------------------
    -- DUT
    --------------------------------------------------------------------------

    dut_inst : entity work.axis_norm2
    generic map(
        AXI_MODE  => 1,
        DATA_WIDTH => DATA_WIDTH
    )
    port map(
        clk      => aclk,
        rst_n    => areset_n,

        s_tvalid => s_tvalid,
        s_A_tdata => s_A_tdata,
        s_B_tdata => s_B_tdata,
        s_tready => s_tready,
        s_tlast  => s_tlast,

        m_tvalid => m_tvalid,
        m_tdata  => m_tdata,
        m_tready => m_tready,
        m_tlast  => m_tlast
    );

    --------------------------------------------------------------------------
    -- Input split
    --------------------------------------------------------------------------

    s_tvalid <= master_axis_tvalid;
    master_axis_tready <= s_tready;
    s_tlast <= master_axis_tlast;

    s_A_tdata <= master_axis_tdata(15 downto 8);
    s_B_tdata <= master_axis_tdata(7 downto 0);

    --------------------------------------------------------------------------
    -- Output connect
    --------------------------------------------------------------------------

    slave_axis_tvalid <= m_tvalid;
    slave_axis_tdata  <= m_tdata;
    slave_axis_tlast  <= m_tlast;

    m_tready <= slave_axis_tready;

    slave_axis_tkeep <= "11";
    slave_axis_tstrb <= "00";
    slave_axis_tid   <= x"00";
    slave_axis_tuser <= x"FF";
    slave_axis_tdest <= x"FF";

    --------------------------------------------------------------------------
    -- Test
    --------------------------------------------------------------------------

    test_runner : process

        variable data      : std_logic_vector(16 downto 0);
        variable last_bool : boolean;

    begin

        test_runner_setup(runner, runner_cfg);

        if run("Main_test") then

            wait until rising_edge(areset_n);

            ------------------------------------------------------------------
            -- 1 transaction
            ------------------------------------------------------------------

            push_stream(net, master_stream, x"0102", false);

            pop_stream(net, slave_stream, data, last_bool);

            check_equal(
                unsigned(data),
                to_unsigned(norm2(1,2), data'length)
            );

            ------------------------------------------------------------------
            -- 3 transactions
            ------------------------------------------------------------------

            push_stream(net, master_stream, x"0102", false);
            push_stream(net, master_stream, x"0304", false);
            push_stream(net, master_stream, x"0506", false);

            pop_stream(net, slave_stream, data, last_bool);
            check_equal(unsigned(data), to_unsigned(5 ,17));

            pop_stream(net, slave_stream, data, last_bool);
            check_equal(unsigned(data), to_unsigned(25,17));

            pop_stream(net, slave_stream, data, last_bool);
            check_equal(unsigned(data), to_unsigned(61,17));

            wait for 100 ns;

            ------------------------------------------------------------------
            -- TLAST
            ------------------------------------------------------------------

            push_stream(net, master_stream, x"0708", true);

            pop_stream(net, slave_stream, data, last_bool);

            check_true(last_bool);

            check_equal(
                unsigned(data),
                to_unsigned(norm2(7,8),17)
            );

            wait for 500 ns;

        end if;

        test_runner_cleanup(runner);

    end process;

    --------------------------------------------------------------------------
    -- AXIS Master
    --------------------------------------------------------------------------

    axi_stream_master_inst : entity vunit_lib.axi_stream_master
    generic map(
        master => master_axi_stream
    )
    port map(
        aclk    => aclk,
        areset_n => areset_n,

        tvalid => master_axis_tvalid,
        tready => master_axis_tready,
        tdata  => master_axis_tdata,
        tlast  => master_axis_tlast,

        tkeep => master_axis_tkeep,
        tstrb => master_axis_tstrb,

        tid    => master_axis_tid,
        tuser  => master_axis_tuser,
        tdest  => master_axis_tdest
    );

    --------------------------------------------------------------------------
    -- AXIS Slave
    --------------------------------------------------------------------------

    axi_stream_slave_inst : entity vunit_lib.axi_stream_slave
    generic map(
        slave => slave_axi_stream
    )
    port map(
        aclk    => aclk,
        areset_n => areset_n,

        tvalid => slave_axis_tvalid,
        tready => slave_axis_tready,
        tdata  => slave_axis_tdata,
        tlast  => slave_axis_tlast,

        tkeep => slave_axis_tkeep,
        tstrb => slave_axis_tstrb,

        tid    => slave_axis_tid,
        tuser  => slave_axis_tuser,
        tdest  => slave_axis_tdest
    );

end architecture;