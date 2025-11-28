library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity mini_router is
   port (
      clk       : in  std_logic;
      reset     : in  std_logic; -- synchronous active-low reset
      data1     : in  std_logic_vector(129 downto 0); -- 2-bit priority + 128-bit payload
      req1      : in  std_logic;
      grant1    : out std_logic;
      data2     : in  std_logic_vector(129 downto 0); -- 2-bit priority + 128-bit payload
      req2      : in  std_logic;
      grant2    : out std_logic;
      data_out  : out std_logic_vector(127 downto 0); -- 128-bit payload
      valid     : out std_logic
   );
end entity mini_router;

architecture arch of mini_router is

   -- Internal signals for outputs
   signal grant1_int   : std_logic := '0';
   signal grant2_int   : std_logic := '0';
   signal data_out_int : std_logic_vector(127 downto 0) := (others => '0');
   signal valid_int    : std_logic := '0';

   -- Internal Round Robin toggle
   signal round_robin_int    : std_logic := '0';

begin

   -- Map internal signals to output ports
   grant1   <= grant1_int;
   grant2   <= grant2_int;
   data_out <= data_out_int;
   valid    <= valid_int;

   -- Main process
   process(clk)
   begin
      if rising_edge(clk) then
         if reset = '0' then
            -- Synchronous reset
            grant1_int   <= '0';
            grant2_int   <= '0';
            data_out_int <= (others => '0');
            valid_int    <= '0';
            round_robin_int    <= '0';

         else
            -- Default values on each clock
            grant1_int   <= '0';
            grant2_int   <= '0';
            data_out_int <= (others => '0');
            valid_int    <= '0';

            -- Arbitration
            if (req1 = '1' and req2 = '1') then
               if (data1(129 downto 128) > data2(129 downto 128)) then
                  data_out_int <= data1(127 downto 0);
                  valid_int    <= '1';
                  grant1_int   <= '1';

               elsif (data2(129 downto 128) > data1(129 downto 128)) then
                  data_out_int <= data2(127 downto 0);
                  valid_int    <= '1';
                  grant2_int   <= '1';

               else
                  if round_robin_int = '0' then
                     data_out_int <= data1(127 downto 0);
                     valid_int    <= '1';
                     grant1_int   <= '1';
                     round_robin_int    <= '1';
                  else
                     data_out_int <= data2(127 downto 0);
                     valid_int    <= '1';
                     grant2_int   <= '1';
                     round_robin_int    <= '0';
                  end if;
               end if;

            elsif (req1 = '1') then
               data_out_int <= data1(127 downto 0);
               valid_int    <= '1';
               grant1_int   <= '1';

            elsif (req2 = '1') then
               data_out_int <= data2(127 downto 0);
               valid_int    <= '1';
               grant2_int   <= '1';

            end if;
         end if;
      end if;
   end process;

end architecture arch;

