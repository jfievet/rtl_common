library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package axi_tb_pkg is

    --------------------------------------------------------------------
    -- AXI-Lite write
    --------------------------------------------------------------------

    procedure axi_lite_write (
        signal clk     : in  std_logic;
        signal awaddr  : out std_logic_vector;
        signal awvalid : out std_logic;
        signal awready : in  std_logic;
        signal wdata   : out std_logic_vector;
        signal wstrb   : out std_logic_vector;
        signal wvalid  : out std_logic;
        signal wready  : in  std_logic;
        signal bresp   : in  std_logic_vector(1 downto 0);
        signal bvalid  : in  std_logic;
        signal bready  : out std_logic;
        constant addr  : in  std_logic_vector;
        constant data  : in  std_logic_vector
    );

    --------------------------------------------------------------------
    -- AXI-Lite read
    --------------------------------------------------------------------

    procedure axi_lite_read (
        signal clk     : in  std_logic;
        signal araddr  : out std_logic_vector;
        signal arvalid : out std_logic;
        signal arready : in  std_logic;
        signal rdata   : in  std_logic_vector;
        signal rresp   : in  std_logic_vector(1 downto 0);
        signal rvalid  : in  std_logic;
        signal rready  : out std_logic;
        constant addr  : in  std_logic_vector;
        variable data  : out std_logic_vector
    );

    --------------------------------------------------------------------
    -- AXI-Stream push
    --------------------------------------------------------------------

    procedure axi_stream_push (
        signal clk     : in  std_logic;
        signal tdata   : out std_logic_vector;
        signal tvalid  : out std_logic;
        signal tready  : in  std_logic;
        signal tlast   : out std_logic;
        constant data  : in  std_logic_vector;
        constant last  : in  boolean := false
    );

    --------------------------------------------------------------------
    -- AXI-Stream pop
    --------------------------------------------------------------------

    procedure axi_stream_pop (
        signal clk     : in  std_logic;
        signal tdata   : in  std_logic_vector;
        signal tvalid  : in  std_logic;
        signal tready  : out std_logic;
        signal tlast   : in  std_logic;
        variable data  : out std_logic_vector;
        variable last  : out boolean
    );

end package axi_tb_pkg;


library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package body axi_tb_pkg is

    --------------------------------------------------------------------
    -- AXI-Lite write
    --------------------------------------------------------------------

    procedure axi_lite_write (
        signal clk     : in  std_logic;
        signal awaddr  : out std_logic_vector;
        signal awvalid : out std_logic;
        signal awready : in  std_logic;
        signal wdata   : out std_logic_vector;
        signal wstrb   : out std_logic_vector;
        signal wvalid  : out std_logic;
        signal wready  : in  std_logic;
        signal bresp   : in  std_logic_vector(1 downto 0);
        signal bvalid  : in  std_logic;
        signal bready  : out std_logic;
        constant addr  : in  std_logic_vector;
        constant data  : in  std_logic_vector
    ) is
        variable aw_done : boolean := false;
        variable w_done  : boolean := false;
    begin

        awaddr  <= addr;
        awvalid <= '1';

        wdata   <= data;
        wstrb   <= (wstrb'range => '1');
        wvalid  <= '1';

        bready  <= '0';

        -- AW and W channels are independent.

        while not (aw_done and w_done) loop

            wait until rising_edge(clk);

            if not aw_done and awready = '1' then
                awvalid <= '0';
                aw_done := true;
            end if;

            if not w_done and wready = '1' then
                wvalid <= '0';
                w_done := true;
            end if;

        end loop;

        -- Wait for write response.

        bready <= '1';

        loop
            wait until rising_edge(clk);
            exit when bvalid = '1';
        end loop;

        assert bresp = "00"
            report "AXI-Lite write response error"
            severity failure;

        bready <= '0';

    end procedure axi_lite_write;


    --------------------------------------------------------------------
    -- AXI-Lite read
    --------------------------------------------------------------------

    procedure axi_lite_read (
        signal clk     : in  std_logic;
        signal araddr  : out std_logic_vector;
        signal arvalid : out std_logic;
        signal arready : in  std_logic;
        signal rdata   : in  std_logic_vector;
        signal rresp   : in  std_logic_vector(1 downto 0);
        signal rvalid  : in  std_logic;
        signal rready  : out std_logic;
        constant addr  : in  std_logic_vector;
        variable data  : out std_logic_vector
    ) is
    begin

        araddr  <= addr;
        arvalid <= '1';
        rready  <= '0';

        -- Read address handshake.

        loop
            wait until rising_edge(clk);
            exit when arready = '1';
        end loop;

        arvalid <= '0';
        rready  <= '1';

        -- Read data handshake.

        loop
            wait until rising_edge(clk);
            exit when rvalid = '1';
        end loop;

        data := rdata;

        assert rresp = "00"
            report "AXI-Lite read response error"
            severity failure;

        rready <= '0';

    end procedure axi_lite_read;


    --------------------------------------------------------------------
    -- AXI-Stream push
    --------------------------------------------------------------------

    procedure axi_stream_push (
        signal clk     : in  std_logic;
        signal tdata   : out std_logic_vector;
        signal tvalid  : out std_logic;
        signal tready  : in  std_logic;
        signal tlast   : out std_logic;
        constant data  : in  std_logic_vector;
        constant last  : in  boolean := false
    ) is
    begin

        tdata  <= data;
        tvalid <= '1';

        if last then
            tlast <= '1';
        else
            tlast <= '0';
        end if;

        -- Wait for AXI-Stream handshake.

        loop
            wait until rising_edge(clk);
            exit when tready = '1';
        end loop;

        tvalid <= '0';
        tlast  <= '0';

    end procedure axi_stream_push;


    --------------------------------------------------------------------
    -- AXI-Stream pop
    --------------------------------------------------------------------

    procedure axi_stream_pop (
        signal clk     : in  std_logic;
        signal tdata   : in  std_logic_vector;
        signal tvalid  : in  std_logic;
        signal tready  : out std_logic;
        signal tlast   : in  std_logic;
        variable data  : out std_logic_vector;
        variable last  : out boolean
    ) is
    begin

        tready <= '1';

        -- Wait for AXI-Stream handshake.

        loop
            wait until rising_edge(clk);
            exit when tvalid = '1';
        end loop;

        data := tdata;
        last := (tlast = '1');

        tready <= '0';

    end procedure axi_stream_pop;

end package body axi_tb_pkg;