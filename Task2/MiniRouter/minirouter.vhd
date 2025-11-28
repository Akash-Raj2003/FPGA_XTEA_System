library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity mini_router is
   port (
         clk       : in  std_logic;                    --Clock
         reset     : in  std_logic;                    --reset
         data1     : in  std_logic_vector(9 downto 0); --Input data with 2 most significant bits for priority and rest for data
         req1      : in  std_logic;                    --Request for data1
         grant1    : out std_logic;                    --grant for data1
         data2     : in  std_logic_vector(9 downto 0); --Input data with 2 most significant bits for priority and rest for data
         req2      : in  std_logic;                    --Request for data2
         grant2    : out std_logic;                    --grant for data2
         data_out  : out std_logic_vector(7 downto 0); -- data selected from data1 or data2
         valid     : out std_logic                     --show if data_out is valid
        );
end entity;

architecture arch of mini_router is    
   signal selected_data : std_logic_vector(7 downto 0) := (others => '0');  --output data
   signal g1            : std_logic := '0';   -- Grant 1 signal
   signal g2            : std_logic := '0';   -- Grant 2 signal
   signal output_valid  : std_logic := '0';   -- internal signal to track if data_out has valid data
   signal rr_toggle     : std_logic := '0';   --toggle button to implement the round robin when there is equal proirity

  --procedure that simplifies the logic in mini router process 
   procedure select_input(
      signal in_data   : in  std_logic_vector(9 downto 0);  --priority and data from input
      signal sel_grant : out std_logic;
      signal data_r    : out std_logic_vector(7 downto 0);  --data sent to output
      signal valid_r   : out std_logic
   ) is
   begin
      data_r    <= in_data(7 downto 0);
      sel_grant <= '1';
      valid_r   <= '1';
   end procedure;

begin
  --signal assignments from internal signals to output ports
   data_out <= selected_data;
   grant1   <= g1;
   grant2   <= g2;
   valid    <= output_valid;
  --Begin mini router process
   router_logic : process(clk)
   begin
      if rising_edge(clk) then 
         if reset = '0' then
            selected_data <= (others => '0');
            g1            <= '0';
            g2            <= '0';
            output_valid  <= '0';
            rr_toggle     <= '0';   --toggle set to 0 initially to implement round robin algorithm
         else
            -- Default outputs
            g1           <= '0';
            g2           <= '0';
            output_valid <= '0';

            case std_logic_vector'(req1 & req2) is

               when "10" =>  --when req1 = 1 and req2 = 0
                 --data1 is selected. grant 1 is set to 1 and output is set to valid
                  select_input(data1, g1, selected_data, output_valid);

               when "01" =>   --when req1 = 0 and req2 = 1
                 --data2 is selected. grant 2 is set to 1 and output is set to valid
                  select_input(data2, g2, selected_data, output_valid);

               when "11" =>   --when req1 = 1 and req2 = 1
                 --priority of data1 and data2 is compared to check which one to select
                  if data1(9 downto 8) > data2(9 downto 8) then
                     --data1 selected if it has higher priority
                     select_input(data1, g1, selected_data, output_valid);
                  elsif data1(9 downto 8) < data2(9 downto 8) then
                     --data2 selected if it has higher priority
                     select_input(data2, g2, selected_data, output_valid);
                  else       --when data1 and data2 have same priority, use round robin algorithm
                     if rr_toggle = '0' then
                        --select data1 when rr_toggle is 0 and set it to 1 after
                        select_input(data1, g1, selected_data, output_valid);
                        rr_toggle <= '1';
                     else
                        --select data2 when rr_toggle is 1 and set it to 0 after
                        select_input(data2, g2, selected_data, output_valid);
                        rr_toggle <= '0';
                     end if;
                  end if;

               when others =>  --do nothing when req1 = 0 and req2 = 0
                  null;

            end case;
         end if;
      end if;
   end process;

end architecture;


