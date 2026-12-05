library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity synchronizer is
    generic (
        WIDTH  : integer := 1;
        STAGES : integer := 2
    );
    port (
        clk   : in  std_logic;
        rst_n : in  std_logic;
        din   : in  std_logic_vector(WIDTH-1 downto 0);
        dout  : out std_logic_vector(WIDTH-1 downto 0)
    );
end entity synchronizer;

architecture rtl of synchronizer is
    type sync_array_t is array (0 to STAGES) of std_logic_vector(WIDTH-1 downto 0);
    signal sync_reg : sync_array_t := (others => (others => '0'));
begin
    process(clk, rst_n)
    begin
        if rst_n = '0' then
            sync_reg <= (others => (others => '0'));
        elsif rising_edge(clk) then
            sync_reg(0) <= din;
            for i in 1 to STAGES loop
                sync_reg(i) <= sync_reg(i-1);
            end loop;
        end if;
    end process;

    dout <= sync_reg(STAGES);

end architecture rtl;