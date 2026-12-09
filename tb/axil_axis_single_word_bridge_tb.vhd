library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library vunit_lib;
context vunit_lib.vunit_context;

use work.axi_tb_pkg.all;

entity axil_axis_single_word_bridge_tb is
    generic (runner_cfg : string);
end entity;

architecture beh of axil_axis_single_word_bridge_tb is

    constant CLK_PERIOD  : time := 10 ns;
    constant NUM_PACKETS : positive := 8;
    constant PACKET_SIZE : positive := 16;

    subtype word_t is std_logic_vector(31 downto 0);
    subtype addr_t is std_logic_vector(4 downto 0);

    constant ADDR_TX_DATA   : addr_t := "00000";
    constant ADDR_TX_CTRL   : addr_t := "00100";
    constant ADDR_TX_STATUS : addr_t := "01000";
    constant ADDR_RX_DATA   : addr_t := "01100";
    constant ADDR_RX_CTRL   : addr_t := "10000";
    constant ADDR_RX_STATUS : addr_t := "10100";

    signal clk   : std_logic := '0';
    signal reset : std_logic := '1';

    --------------------------------------------------------------------
    -- AXI-Lite
    --------------------------------------------------------------------

    signal awaddr  : addr_t := (others => '0');
    signal awvalid : std_logic := '0';
    signal awready : std_logic;

    signal wdata   : word_t := (others => '0');
    signal wstrb   : std_logic_vector(3 downto 0)
                     := (others => '0');
    signal wvalid  : std_logic := '0';
    signal wready  : std_logic;

    signal bresp   : std_logic_vector(1 downto 0);
    signal bvalid  : std_logic;
    signal bready  : std_logic := '0';

    signal araddr  : addr_t := (others => '0');
    signal arvalid : std_logic := '0';
    signal arready : std_logic;

    signal rdata   : word_t;
    signal rresp   : std_logic_vector(1 downto 0);
    signal rvalid  : std_logic;
    signal rready  : std_logic := '0';

    --------------------------------------------------------------------
    -- AXI-Stream TX
    --------------------------------------------------------------------

    signal tx_tdata  : word_t;
    signal tx_tvalid : std_logic;
    signal tx_tready : std_logic := '0';
    signal tx_tlast  : std_logic;

    --------------------------------------------------------------------
    -- AXI-Stream RX
    --------------------------------------------------------------------

    signal rx_tdata  : word_t := (others => '0');
    signal rx_tvalid : std_logic := '0';
    signal rx_tready : std_logic;
    signal rx_tlast  : std_logic := '0';

begin

    clk <= not clk after CLK_PERIOD / 2;

    --------------------------------------------------------------------
    -- DUT
    --------------------------------------------------------------------

    axil_axis_single_word_bridge_inst : entity work.axil_axis_single_word_bridge
        port map (
            clk         => clk,
            async_reset => reset,
            sync_reset  => '0',

            s_axi_awaddr  => awaddr,
            s_axi_awprot  => "000",
            s_axi_awvalid => awvalid,
            s_axi_awready => awready,

            s_axi_wdata   => wdata,
            s_axi_wstrb   => wstrb,
            s_axi_wvalid  => wvalid,
            s_axi_wready  => wready,

            s_axi_bresp   => bresp,
            s_axi_bvalid  => bvalid,
            s_axi_bready  => bready,

            s_axi_araddr  => araddr,
            s_axi_arprot  => "000",
            s_axi_arvalid => arvalid,
            s_axi_arready => arready,

            s_axi_rdata   => rdata,
            s_axi_rresp   => rresp,
            s_axi_rvalid  => rvalid,
            s_axi_rready  => rready,

            m_axis_tdata  => tx_tdata,
            m_axis_tlast  => tx_tlast,
            m_axis_tvalid => tx_tvalid,
            m_axis_tready => tx_tready,

            s_axis_tdata  => rx_tdata,
            s_axis_tlast  => rx_tlast,
            s_axis_tvalid => rx_tvalid,
            s_axis_tready => rx_tready
        );

    --------------------------------------------------------------------
    -- Main test process
    --------------------------------------------------------------------

    main : process

        variable expected_data : word_t;
        variable stream_data   : word_t;
        variable read_data     : word_t;
        variable status        : word_t;
        variable tx_ctrl       : word_t;

        variable expected_last : boolean;
        variable stream_last   : boolean;
        variable counter       : natural := 0;

        ----------------------------------------------------------------
        -- Local AXI-Lite write wrapper
        ----------------------------------------------------------------

        procedure write_reg (
            constant addr : in addr_t;
            constant data : in word_t
        ) is
        begin

            axi_lite_write(
                clk     => clk,
                awaddr  => awaddr,
                awvalid => awvalid,
                awready => awready,
                wdata   => wdata,
                wstrb   => wstrb,
                wvalid  => wvalid,
                wready  => wready,
                bresp   => bresp,
                bvalid  => bvalid,
                bready  => bready,
                addr    => addr,
                data    => data
            );

        end procedure;

        ----------------------------------------------------------------
        -- Local AXI-Lite read wrapper
        ----------------------------------------------------------------

        procedure read_reg (
            constant addr : in  addr_t;
            variable data : out word_t
        ) is
        begin

            axi_lite_read(
                clk     => clk,
                araddr  => araddr,
                arvalid => arvalid,
                arready => arready,
                rdata   => rdata,
                rresp   => rresp,
                rvalid  => rvalid,
                rready  => rready,
                addr    => addr,
                data    => data
            );

        end procedure;

        ----------------------------------------------------------------
        -- Local AXI-Stream push wrapper
        ----------------------------------------------------------------

        procedure push_stream (
            constant data : in word_t;
            constant last : in boolean
        ) is
        begin

            axi_stream_push(
                clk    => clk,
                tdata  => rx_tdata,
                tvalid => rx_tvalid,
                tready => rx_tready,
                tlast  => rx_tlast,
                data   => data,
                last   => last
            );

        end procedure;

        ----------------------------------------------------------------
        -- Local AXI-Stream pop wrapper
        ----------------------------------------------------------------

        procedure pop_stream (
            variable data : out word_t;
            variable last : out boolean
        ) is
        begin

            axi_stream_pop(
                clk    => clk,
                tdata  => tx_tdata,
                tvalid => tx_tvalid,
                tready => tx_tready,
                tlast  => tx_tlast,
                data   => data,
                last   => last
            );

        end procedure;

    begin

        test_runner_setup(runner, runner_cfg);

        ----------------------------------------------------------------
        -- Reset
        ----------------------------------------------------------------

        reset <= '1';

        wait for 5 * CLK_PERIOD;
        wait until falling_edge(clk);

        reset <= '0';

        wait for 2 * CLK_PERIOD;

        ----------------------------------------------------------------
        -- Loopback test
        ----------------------------------------------------------------

        if run("test_loopback_8_packets") then

            counter := 0;

            for packet in 0 to NUM_PACKETS - 1 loop

                info("Packet " & integer'image(packet));

                for beat in 0 to PACKET_SIZE - 1 loop

                    expected_data := std_logic_vector(
                        to_unsigned(counter, 32)
                    );

                    expected_last := (beat = PACKET_SIZE - 1);

                    ----------------------------------------------------
                    -- Arm RX
                    ----------------------------------------------------

                    write_reg(ADDR_RX_CTRL, x"00000001");

                    ----------------------------------------------------
                    -- Write TX data
                    ----------------------------------------------------

                    write_reg(ADDR_TX_DATA, expected_data);

                    ----------------------------------------------------
                    -- Start TX
                    ----------------------------------------------------

                    tx_ctrl := x"00000001";

                    if expected_last then
                        tx_ctrl(1) := '1';
                    end if;

                    write_reg(ADDR_TX_CTRL, tx_ctrl);

                    ----------------------------------------------------
                    -- Receive AXI-Stream TX
                    ----------------------------------------------------

                    pop_stream(stream_data, stream_last);

                    check_equal(
                        stream_data,
                        expected_data,
                        "TX data, word " & integer'image(counter)
                    );

                    check_equal(
                        stream_last,
                        expected_last,
                        "TX TLAST, word " & integer'image(counter)
                    );

                    ----------------------------------------------------
                    -- AXI-Stream loopback
                    ----------------------------------------------------

                    push_stream(stream_data, stream_last);

                    ----------------------------------------------------
                    -- Wait for RX_DONE
                    ----------------------------------------------------

                    loop

                        read_reg(ADDR_RX_STATUS, status);

                        exit when status(0) = '1';

                    end loop;

                    check_equal(
                        status(1) = '1',
                        expected_last,
                        "RX TLAST, word " & integer'image(counter)
                    );

                    check_equal(status(2), '0', "RX_BUSY");

                    ----------------------------------------------------
                    -- Read RX data
                    ----------------------------------------------------

                    read_reg(ADDR_RX_DATA, read_data);

                    check_equal(
                        read_data,
                        expected_data,
                        "RX data, word " & integer'image(counter)
                    );

                    ----------------------------------------------------
                    -- Check TX status
                    ----------------------------------------------------

                    read_reg(ADDR_TX_STATUS, status);

                    check_equal(status(0), '0', "TX_BUSY");
                    check_equal(status(1), '1', "TX_DONE");

                    ----------------------------------------------------
                    -- Clear RX
                    ----------------------------------------------------

                    write_reg(ADDR_RX_CTRL, x"00000002");

                    counter := counter + 1;

                end loop;

            end loop;

            check_equal(
                counter,
                NUM_PACKETS * PACKET_SIZE
            );

            info("Loopback completed successfully");

        end if;

        test_runner_cleanup(runner);

        wait;

    end process;

    test_runner_watchdog(runner, 1 ms);

end architecture beh;