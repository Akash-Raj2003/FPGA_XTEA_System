library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity mini_router is
   port (
      clk       : in  std_logic;
      reset     : in  std_logic;  -- synchronous active-low reset
      data1     : in  std_logic_vector(129 downto 0);
      req1      : in  std_logic;
      grant1    : out std_logic;
      data2     : in  std_logic_vector(129 downto 0);
      req2      : in  std_logic;
      grant2    : out std_logic;
      data_out  : out std_logic_vector(127 downto 0);
      valid     : out std_logic
   );
end entity mini_router;

architecture behavioral of mini_router is

   -- parameterise your widths for clarity
   constant PAYLOAD_WIDTH  : natural := 128;
   constant PRIORITY_WIDTH : natural := 2;
   constant TOTAL_WIDTH    : natural := PAYLOAD_WIDTH + PRIORITY_WIDTH;

   -- extract priority fields
   signal prio1 : std_logic_vector(PRIORITY_WIDTH-1 downto 0);
   signal prio2 : std_logic_vector(PRIORITY_WIDTH-1 downto 0);

   -- registered outputs
   signal grant1_reg : std_logic := '0';
   signal grant2_reg : std_logic := '0';
   signal data_reg   : std_logic_vector(PAYLOAD_WIDTH-1 downto 0) := (others => '0');
   signal valid_reg  : std_logic := '0';

   -- round-robin toggle
   signal rr_toggle  : std_logic := '0';

begin

   -- map our regs to the outside ports
   grant1   <= grant1_reg;
   grant2   <= grant2_reg;
   data_out <= data_reg;
   valid    <= valid_reg;

   -- slice off the 2-bit priorities
   prio1 <= data1(TOTAL_WIDTH-1 downto PAYLOAD_WIDTH);
   prio2 <= data2(TOTAL_WIDTH-1 downto PAYLOAD_WIDTH);

   process(clk)
   begin
      if rising_edge(clk) then

         if reset = '0' then
            -- synchronous active-low reset
            grant1_reg <= '0';
            grant2_reg <= '0';
            data_reg   <= (others => '0');
            valid_reg  <= '0';
            rr_toggle  <= '0';

         else
            -- default on each clock
            grant1_reg <= '0';
            grant2_reg <= '0';
            data_reg   <= (others => '0');
            valid_reg  <= '0';

            -- both requests active?
            if req1 = '1' and req2 = '1' then

               -- compare priorities first
               if unsigned(prio1) > unsigned(prio2) then
                  data_reg   <= data1(PAYLOAD_WIDTH-1 downto 0);
                  valid_reg  <= '1';
                  grant1_reg <= '1';

               elsif unsigned(prio2) > unsigned(prio1) then
                  data_reg   <= data2(PAYLOAD_WIDTH-1 downto 0);
                  valid_reg  <= '1';
                  grant2_reg <= '1';

               else
                  -- equal priority: round-robin
                  if rr_toggle = '0' then
                     data_reg   <= data1(PAYLOAD_WIDTH-1 downto 0);
                     valid_reg  <= '1';
                     grant1_reg <= '1';
                     rr_toggle  <= '1';
                  else
                     data_reg   <= data2(PAYLOAD_WIDTH-1 downto 0);
                     valid_reg  <= '1';
                     grant2_reg <= '1';
                     rr_toggle  <= '0';
                  end if;
               end if;

            elsif req1 = '1' then
               data_reg   <= data1(PAYLOAD_WIDTH-1 downto 0);
               valid_reg  <= '1';
               grant1_reg <= '1';

            elsif req2 = '1' then
               data_reg   <= data2(PAYLOAD_WIDTH-1 downto 0);
               valid_reg  <= '1';
               grant2_reg <= '1';
            end if;

         end if;
      end if;
   end process;

end architecture behavioral;

