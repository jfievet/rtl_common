library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fifo_async is
    generic (
        G_DATA_WIDTH            : integer := 8;
        G_DEEPTH                : integer := 16;
        G_ADDR_WIDTH            : integer := 4;
        G_ALMOST_THRESHOLD      : integer := 2;
        G_ALMOST_EMPTY_THRESHOLD: integer := 2
    );
    port (
        -- Write domain
        clk_wr      : in  std_logic;
        rst_wr_n    : in  std_logic;
        wr_en       : in  std_logic;
        wr_data     : in  std_logic_vector(G_DATA_WIDTH-1 downto 0);
        full        : out std_logic;
        almost_full : out std_logic;

        -- Read domain
        clk_rd      : in  std_logic;
        rst_rd_n    : in  std_logic;
        rd_en       : in  std_logic;
        rd_data     : out std_logic_vector(G_DATA_WIDTH-1 downto 0);
        empty       : out std_logic;
        almost_empty: out std_logic
    );
end fifo_async;

architecture rtl of fifo_async is

    -- Memory
    type mem_t is array (0 to G_DEEPTH-1) of std_logic_vector(G_DATA_WIDTH-1 downto 0);
    signal mem : mem_t := (others => (others => '0'));

    -- Synchronize pointers across domains
    signal wr_ptr_gray_sync_rd_slv : std_logic_vector(G_ADDR_WIDTH downto 0);
    signal rd_ptr_gray_sync_wr_slv : std_logic_vector(G_ADDR_WIDTH downto 0);

    -- Write pointer and Gray code
    signal wr_ptr_bin  : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    signal wr_ptr_gray : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    signal wr_ptr_gray_sync_rd : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');

    -- Read pointer and Gray code
    signal rd_ptr_bin  : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    signal rd_ptr_gray : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    signal rd_ptr_gray_sync_wr : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');

    -- Output register
    signal rd_data_reg : std_logic_vector(G_DATA_WIDTH-1 downto 0) := (others => '0');

    -- Status
    signal full_int, empty_int, almost_full_int, almost_empty_int : std_logic := '0';

    -- Functions
    function bin2gray(bin : unsigned) return unsigned is
        variable gray : unsigned(bin'length-1 downto 0);
    begin
        gray := bin xor ('0' & bin(bin'length-1 downto 1));
        return gray;
    end function;

    function gray2bin(gray : unsigned) return unsigned is
        variable bin : unsigned(gray'length-1 downto 0);
    begin
        bin(gray'length-1) := gray(gray'length-1);
        for i in gray'length-2 downto 0 loop
            bin(i) := bin(i+1) xor gray(i);
        end loop;
        return bin;
    end function;

begin

    -- Write pointer logic
    process(clk_wr, rst_wr_n)
    variable v_wr_ptr_bin : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    begin
        if rst_wr_n = '0' then
            wr_ptr_bin  <= (others => '0');
            wr_ptr_gray <= (others => '0');
        elsif rising_edge(clk_wr) then
            if (wr_en = '1') and (full_int = '0') then
                wr_ptr_bin  <= wr_ptr_bin + 1;
                mem(to_integer(wr_ptr_bin(G_ADDR_WIDTH-1 downto 0))) <= wr_data;
                v_wr_ptr_bin := wr_ptr_bin + 1;
                wr_ptr_gray <= bin2gray(v_wr_ptr_bin);
            end if;
        end if;
    end process;

    -- Read pointer logic
    process(clk_rd, rst_rd_n)
    variable v_rd_ptr_bin : unsigned(G_ADDR_WIDTH downto 0) := (others => '0');
    begin
        if rst_rd_n = '0' then
            rd_ptr_bin  <= (others => '0');
            rd_ptr_gray <= (others => '0');
            rd_data_reg <= (others => '0');
        elsif rising_edge(clk_rd) then
            if (rd_en = '1') and (empty_int = '0') then
                rd_data_reg <= mem(to_integer(rd_ptr_bin(G_ADDR_WIDTH-1 downto 0)));
                rd_ptr_bin  <= rd_ptr_bin + 1;
                v_rd_ptr_bin := rd_ptr_bin + 1;
                rd_ptr_gray <= bin2gray(v_rd_ptr_bin);
            end if;
        end if;
    end process;

    rd_data <= rd_data_reg;

    sync_wr2rd : entity work.synchronizer
        generic map (WIDTH => G_ADDR_WIDTH+1, STAGES => 2)
        port map (
            clk   => clk_rd,
            rst_n => rst_rd_n,
            din   => std_logic_vector(wr_ptr_gray),
            dout  => wr_ptr_gray_sync_rd_slv
        );

    sync_rd2wr : entity work.synchronizer
        generic map (WIDTH => G_ADDR_WIDTH+1, STAGES => 2)
        port map (
            clk   => clk_wr,
            rst_n => rst_wr_n,
            din   => std_logic_vector(rd_ptr_gray),
            dout  => rd_ptr_gray_sync_wr_slv
        );

    wr_ptr_gray_sync_rd <= unsigned(wr_ptr_gray_sync_rd_slv);
    rd_ptr_gray_sync_wr <= unsigned(rd_ptr_gray_sync_wr_slv);

    -- Status logic (write domain)
    process(wr_ptr_gray, rd_ptr_gray_sync_wr)
        variable wr_bin : unsigned(G_ADDR_WIDTH downto 0);
        variable rd_bin : unsigned(G_ADDR_WIDTH downto 0);
        variable used   : unsigned(G_ADDR_WIDTH downto 0);
    begin
        wr_bin := gray2bin(wr_ptr_gray);
        rd_bin := gray2bin(unsigned(rd_ptr_gray_sync_wr));
        used   := wr_bin - rd_bin;
        if used = G_DEEPTH then
            full_int <= '1';
        else
            full_int <= '0';
        end if;
        if used >= (G_DEEPTH - G_ALMOST_THRESHOLD) then
            almost_full_int <= '1';
        else
            almost_full_int <= '0';
        end if;
    end process;

    -- Status logic (read domain)
    process(rd_ptr_gray, wr_ptr_gray_sync_rd)
        variable wr_bin : unsigned(G_ADDR_WIDTH downto 0);
        variable rd_bin : unsigned(G_ADDR_WIDTH downto 0);
        variable used   : unsigned(G_ADDR_WIDTH downto 0);
    begin
        wr_bin := gray2bin(unsigned(wr_ptr_gray_sync_rd));
        rd_bin := gray2bin(rd_ptr_gray);
        used   := wr_bin - rd_bin;
        if used = 0 then
            empty_int <= '1';
        else
            empty_int <= '0';
        end if;
        if used <= G_ALMOST_EMPTY_THRESHOLD then
            almost_empty_int <= '1';
        else
            almost_empty_int <= '0';
        end if;
    end process;

    -- Output assignments
    full        <= full_int;
    almost_full <= almost_full_int;
    empty       <= empty_int;
    almost_empty<= almost_empty_int;

end rtl;