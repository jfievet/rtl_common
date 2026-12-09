library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity axil_axis_single_word_bridge is
    generic (
        USE_ASYNC_RESET    : boolean   := TRUE;
        USE_SYNC_RESET     : boolean   := TRUE;
        ASYNC_RESET_ACTIVE : std_logic := '1';
        SYNC_RESET_ACTIVE  : std_logic := '1'
    );
    port (
        clk         : in  std_logic;
        async_reset : in  std_logic;
        sync_reset  : in  std_logic;

        -- AXI-Lite Slave: Write Address Channel
        s_axi_awaddr  : in  std_logic_vector(4 downto 0);
        s_axi_awprot  : in  std_logic_vector(2 downto 0);
        s_axi_awvalid : in  std_logic;
        s_axi_awready : out std_logic;

        -- AXI-Lite Slave: Write Data Channel
        s_axi_wdata   : in  std_logic_vector(31 downto 0);
        s_axi_wstrb   : in  std_logic_vector(3 downto 0);
        s_axi_wvalid  : in  std_logic;
        s_axi_wready  : out std_logic;

        -- AXI-Lite Slave: Write Response Channel
        s_axi_bresp   : out std_logic_vector(1 downto 0);
        s_axi_bvalid  : out std_logic;
        s_axi_bready  : in  std_logic;

        -- AXI-Lite Slave: Read Address Channel
        s_axi_araddr  : in  std_logic_vector(4 downto 0);
        s_axi_arprot  : in  std_logic_vector(2 downto 0);
        s_axi_arvalid : in  std_logic;
        s_axi_arready : out std_logic;

        -- AXI-Lite Slave: Read Data Channel
        s_axi_rdata   : out std_logic_vector(31 downto 0);
        s_axi_rresp   : out std_logic_vector(1 downto 0);
        s_axi_rvalid  : out std_logic;
        s_axi_rready  : in  std_logic;

        -- AXI-Stream Master: TX
        m_axis_tdata  : out std_logic_vector(31 downto 0);
        m_axis_tlast  : out std_logic;
        m_axis_tvalid : out std_logic;
        m_axis_tready : in  std_logic;

        -- AXI-Stream Slave: RX
        s_axis_tdata  : in  std_logic_vector(31 downto 0);
        s_axis_tlast  : in  std_logic;
        s_axis_tvalid : in  std_logic;
        s_axis_tready : out std_logic
    );
end entity axil_axis_single_word_bridge;


architecture rtl of axil_axis_single_word_bridge is

    --------------------------------------------------------------------
    -- Register mapping
    --------------------------------------------------------------------

    constant ADDR_TX_DATA   : std_logic_vector(4 downto 0) := "00000";
    constant ADDR_TX_CTRL   : std_logic_vector(4 downto 0) := "00100";
    constant ADDR_TX_STATUS : std_logic_vector(4 downto 0) := "01000";

    constant ADDR_RX_DATA   : std_logic_vector(4 downto 0) := "01100";
    constant ADDR_RX_CTRL   : std_logic_vector(4 downto 0) := "10000";
    constant ADDR_RX_STATUS : std_logic_vector(4 downto 0) := "10100";

    constant AXI_RESP_OKAY   : std_logic_vector(1 downto 0) := "00";
    constant AXI_RESP_SLVERR : std_logic_vector(1 downto 0) := "10";

    --------------------------------------------------------------------
    -- AXI-Lite write channel
    --------------------------------------------------------------------

    signal awaddr_q   : std_logic_vector(4 downto 0);
    signal aw_pending : std_logic;

    signal wdata_q    : std_logic_vector(31 downto 0);
    signal wstrb_q    : std_logic_vector(3 downto 0);
    signal w_pending  : std_logic;

    signal awready_i  : std_logic;
    signal wready_i   : std_logic;

    signal bvalid_q   : std_logic;
    signal bresp_q    : std_logic_vector(1 downto 0);

    signal wr_en      : std_logic;

    --------------------------------------------------------------------
    -- AXI-Lite read channel
    --------------------------------------------------------------------

    signal arready_i  : std_logic;
    signal rvalid_q   : std_logic;
    signal rdata_q    : std_logic_vector(31 downto 0);
    signal rresp_q    : std_logic_vector(1 downto 0);

    --------------------------------------------------------------------
    -- TX registers
    --------------------------------------------------------------------

    signal tx_data_q        : std_logic_vector(31 downto 0);
    signal tx_stream_data_q : std_logic_vector(31 downto 0);

    signal tx_last_cfg_q    : std_logic;
    signal tx_stream_last_q : std_logic;

    signal tx_busy_q        : std_logic;
    signal tx_done_q        : std_logic;

    signal tx_start         : std_logic;

    --------------------------------------------------------------------
    -- RX registers
    --------------------------------------------------------------------

    signal rx_data_q  : std_logic_vector(31 downto 0);
    signal rx_last_q  : std_logic;
    signal rx_done_q  : std_logic;
    signal rx_busy_q  : std_logic;

    signal rx_arm     : std_logic;
    signal rx_clear   : std_logic;

begin

    --------------------------------------------------------------------
    -- AXI-Lite write channel assignments
    --------------------------------------------------------------------

    awready_i <= not aw_pending and not bvalid_q;
    wready_i  <= not w_pending  and not bvalid_q;

    s_axi_awready <= awready_i;
    s_axi_wready  <= wready_i;

    s_axi_bvalid <= bvalid_q;
    s_axi_bresp  <= bresp_q;

    -- Execute a write only when both address and data are available.
    wr_en <= aw_pending and w_pending and not bvalid_q;

    --------------------------------------------------------------------
    -- AXI-Lite read channel assignments
    --------------------------------------------------------------------

    arready_i <= not rvalid_q;

    s_axi_arready <= arready_i;
    s_axi_rvalid  <= rvalid_q;
    s_axi_rdata   <= rdata_q;
    s_axi_rresp   <= rresp_q;

    --------------------------------------------------------------------
    -- AXI-Stream Master assignments
    --------------------------------------------------------------------

    m_axis_tdata  <= tx_stream_data_q;
    m_axis_tlast  <= tx_stream_last_q;
    m_axis_tvalid <= tx_busy_q;

    --------------------------------------------------------------------
    -- AXI-Stream Slave assignments
    --------------------------------------------------------------------

    s_axis_tready <= rx_busy_q;

    --------------------------------------------------------------------
    -- Command decoding
    --
    -- START, ARM and CLEAR are single-cycle commands.
    -- Control commands are located in the first byte.
    --------------------------------------------------------------------

    tx_start <= '1' when
        wr_en = '1' and
        awaddr_q = ADDR_TX_CTRL and
        wstrb_q(0) = '1' and
        wdata_q(0) = '1'
        else '0';

    rx_arm <= '1' when
        wr_en = '1' and
        awaddr_q = ADDR_RX_CTRL and
        wstrb_q(0) = '1' and
        wdata_q(0) = '1'
        else '0';

    rx_clear <= '1' when
        wr_en = '1' and
        awaddr_q = ADDR_RX_CTRL and
        wstrb_q(0) = '1' and
        wdata_q(1) = '1'
        else '0';

    --------------------------------------------------------------------
    -- AXI-Lite write process
    --
    -- Write address and write data channels are handled independently.
    -- Either channel may arrive before the other.
    --
    -- Only one outstanding write transaction is supported.
    --------------------------------------------------------------------

    p_axi_write : process(clk, async_reset)
    begin
        if USE_ASYNC_RESET and
           (async_reset = ASYNC_RESET_ACTIVE) then

            awaddr_q   <= (others => '0');
            aw_pending <= '0';

            wdata_q    <= (others => '0');
            wstrb_q    <= (others => '0');
            w_pending  <= '0';

            bvalid_q   <= '0';
            bresp_q    <= AXI_RESP_OKAY;

        elsif rising_edge(clk) then

            if USE_SYNC_RESET and
               (sync_reset = SYNC_RESET_ACTIVE) then

                awaddr_q   <= (others => '0');
                aw_pending <= '0';

                wdata_q    <= (others => '0');
                wstrb_q    <= (others => '0');
                w_pending  <= '0';

                bvalid_q   <= '0';
                bresp_q    <= AXI_RESP_OKAY;

            else

                -- Capture write address.
                if s_axi_awvalid = '1' and
                   awready_i = '1' then

                    awaddr_q   <= s_axi_awaddr;
                    aw_pending <= '1';

                end if;

                -- Capture write data and byte enables.
                if s_axi_wvalid = '1' and
                   wready_i = '1' then

                    wdata_q   <= s_axi_wdata;
                    wstrb_q   <= s_axi_wstrb;
                    w_pending <= '1';

                end if;

                -- Execute write transaction.
                if wr_en = '1' then

                    aw_pending <= '0';
                    w_pending  <= '0';

                    bvalid_q <= '1';
                    bresp_q  <= AXI_RESP_OKAY;

                    case awaddr_q is

                        when ADDR_TX_DATA =>
                            null;

                        when ADDR_TX_CTRL =>

                            -- Reject START while TX is busy.
                            if tx_start = '1' and
                               tx_busy_q = '1' then

                                bresp_q <= AXI_RESP_SLVERR;

                            end if;

                        when ADDR_RX_CTRL =>

                            -- Reject ARM while RX is busy or
                            -- while an unread word is available.
                            -- CLEAR has priority over ARM.
                            if rx_arm = '1' and
                               rx_clear = '0' and
                               (rx_busy_q = '1' or
                                rx_done_q = '1') then

                                bresp_q <= AXI_RESP_SLVERR;

                            end if;

                        when others =>

                            -- Invalid address or read-only register.
                            bresp_q <= AXI_RESP_SLVERR;

                    end case;

                end if;

                -- Complete write response handshake.
                if bvalid_q = '1' and
                   s_axi_bready = '1' then

                    bvalid_q <= '0';

                end if;

            end if;
        end if;
    end process p_axi_write;

    --------------------------------------------------------------------
    -- AXI-Lite read process
    --
    -- Read data and response remain stable until RREADY is asserted.
    -- Only one outstanding read transaction is supported.
    --------------------------------------------------------------------

    p_axi_read : process(clk, async_reset)
    begin
        if USE_ASYNC_RESET and
           (async_reset = ASYNC_RESET_ACTIVE) then

            rvalid_q <= '0';
            rdata_q  <= (others => '0');
            rresp_q  <= AXI_RESP_OKAY;

        elsif rising_edge(clk) then

            if USE_SYNC_RESET and
               (sync_reset = SYNC_RESET_ACTIVE) then

                rvalid_q <= '0';
                rdata_q  <= (others => '0');
                rresp_q  <= AXI_RESP_OKAY;

            else

                if rvalid_q = '1' and
                   s_axi_rready = '1' then

                    rvalid_q <= '0';

                end if;

                if s_axi_arvalid = '1' and
                   arready_i = '1' then

                    rvalid_q <= '1';
                    rdata_q  <= (others => '0');
                    rresp_q  <= AXI_RESP_OKAY;

                    case s_axi_araddr is

                        when ADDR_TX_DATA =>

                            rdata_q <= tx_data_q;

                        when ADDR_TX_CTRL =>

                            -- START is a write-only command.
                            rdata_q(1) <= tx_last_cfg_q;

                        when ADDR_TX_STATUS =>

                            rdata_q(0) <= tx_busy_q;
                            rdata_q(1) <= tx_done_q;

                        when ADDR_RX_DATA =>

                            rdata_q <= rx_data_q;

                        when ADDR_RX_CTRL =>

                            -- ARM and CLEAR are write-only commands.
                            null;

                        when ADDR_RX_STATUS =>

                            rdata_q(0) <= rx_done_q;
                            rdata_q(1) <= rx_last_q;
                            rdata_q(2) <= rx_busy_q;

                        when others =>

                            rresp_q <= AXI_RESP_SLVERR;

                    end case;

                end if;

            end if;
        end if;
    end process p_axi_read;

    --------------------------------------------------------------------
    -- TX process
    --
    -- TX_DATA is a software-accessible staging register.
    --
    -- On START, TX_DATA and TLAST are copied into dedicated
    -- AXI-Stream output registers.
    --
    -- TVALID, TDATA and TLAST remain stable until the transfer
    -- is completed.
    --
    -- DONE remains asserted until the next accepted START.
    --------------------------------------------------------------------

    p_tx : process(clk, async_reset)
    begin
        if USE_ASYNC_RESET and
           (async_reset = ASYNC_RESET_ACTIVE) then

            tx_data_q        <= (others => '0');
            tx_stream_data_q <= (others => '0');

            tx_last_cfg_q    <= '0';
            tx_stream_last_q <= '0';

            tx_busy_q        <= '0';
            tx_done_q        <= '0';

        elsif rising_edge(clk) then

            if USE_SYNC_RESET and
               (sync_reset = SYNC_RESET_ACTIVE) then

                tx_data_q        <= (others => '0');
                tx_stream_data_q <= (others => '0');

                tx_last_cfg_q    <= '0';
                tx_stream_last_q <= '0';

                tx_busy_q        <= '0';
                tx_done_q        <= '0';

            else

                --------------------------------------------------------
                -- TX_DATA register write with byte enables.
                --------------------------------------------------------

                if wr_en = '1' and
                   awaddr_q = ADDR_TX_DATA then

                    for i in 0 to 3 loop

                        if wstrb_q(i) = '1' then

                            tx_data_q(8*i+7 downto 8*i) <=
                                wdata_q(8*i+7 downto 8*i);

                        end if;

                    end loop;

                end if;

                --------------------------------------------------------
                -- TX_CTRL register write.
                --------------------------------------------------------

                if wr_en = '1' and
                   awaddr_q = ADDR_TX_CTRL and
                   wstrb_q(0) = '1' then

                    if tx_start = '0' or tx_busy_q = '0' then

                        tx_last_cfg_q <= wdata_q(1);

                    end if;

                end if;

                --------------------------------------------------------
                -- AXI-Stream transmission.
                --------------------------------------------------------

                if tx_busy_q = '1' then

                    -- TVALID is already asserted.
                    -- Wait for the receiver to assert TREADY.
                    if m_axis_tready = '1' then

                        tx_busy_q <= '0';
                        tx_done_q <= '1';

                    end if;

                elsif tx_start = '1' then

                    -- Capture the payload and TLAST.
                    -- TLAST is taken directly from the control write
                    -- to support START and TLAST in the same access.
                    tx_stream_data_q <= tx_data_q;
                    tx_stream_last_q <= wdata_q(1);

                    tx_busy_q <= '1';
                    tx_done_q <= '0';

                end if;

            end if;
        end if;
    end process p_tx;

    --------------------------------------------------------------------
    -- RX process
    --
    -- ARM enables TREADY for a single-word reception.
    --
    -- Once a word is received, TREADY is deasserted and DONE is set.
    --
    -- CLEAR resets the reception status without modifying RX_DATA.
    --
    -- A pending AXI-Stream handshake always captures the payload,
    -- even if CLEAR is issued during the same clock cycle.
    -- CLEAR then releases the receive slot.
    --------------------------------------------------------------------

    p_rx : process(clk, async_reset)
    begin
        if USE_ASYNC_RESET and
           (async_reset = ASYNC_RESET_ACTIVE) then

            rx_data_q <= (others => '0');
            rx_last_q <= '0';
            rx_done_q <= '0';
            rx_busy_q <= '0';

        elsif rising_edge(clk) then

            if USE_SYNC_RESET and
               (sync_reset = SYNC_RESET_ACTIVE) then

                rx_data_q <= (others => '0');
                rx_last_q <= '0';
                rx_done_q <= '0';
                rx_busy_q <= '0';

            else

                --------------------------------------------------------
                -- AXI-Stream reception.
                --------------------------------------------------------

                if rx_busy_q = '1' and
                   s_axis_tvalid = '1' then

                    rx_data_q <= s_axis_tdata;
                    rx_last_q <= s_axis_tlast;

                    rx_done_q <= '1';
                    rx_busy_q <= '0';

                end if;

                --------------------------------------------------------
                -- RX control commands.
                --------------------------------------------------------

                if rx_clear = '1' then

                    -- CLEAR has priority over ARM and status updates.
                    -- The received data register is preserved.
                    rx_done_q <= '0';
                    rx_last_q <= '0';
                    rx_busy_q <= '0';

                elsif rx_arm = '1' then

                    -- Do not overwrite an unread received word.
                    if rx_busy_q = '0' and
                       rx_done_q = '0' then

                        rx_busy_q <= '1';
                        rx_last_q <= '0';

                    end if;

                end if;

            end if;
        end if;
    end process p_rx;

end architecture rtl;