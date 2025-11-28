library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Top-level mini router: arbitrates between two 2-port inputs based on priority, with round-robin
entity minirouter is
   port (
      clk       : in  std_logic;  -- system clock
      reset     : in  std_logic;  -- synchronous reset
      data1     : in  std_logic_vector(129 downto 0); -- [1:0]=prio, [127:0]=payload1
      req1      : in  std_logic;  -- request from port1
      grant1    : out std_logic;  -- grant signal back to port1
      data2     : in  std_logic_vector(129 downto 0); -- [1:0]=prio, [127:0]=payload2
      req2      : in  std_logic;  -- request from port2
      grant2    : out std_logic;  -- grant signal back to port2
      data_out  : out std_logic_vector(127 downto 0); -- selected payload
      valid     : out std_logic   -- pulses when data_out is valid
   );
end entity minirouter;

architecture humanified of minirouter is
   -- internal handshake flags
   signal g1_i    : std_logic := '0';  -- internal grant1
   signal g2_i    : std_logic := '0';  -- internal grant2
   signal dout_i  : std_logic_vector(127 downto 0) := (others=>'0');  -- routed data
   signal vld_i   : std_logic := '0';  -- internal valid flag

   -- tie-breaker: 0=>port1 gets next equal-prio, 1=>port2 next
   signal turn_i  : std_logic := '0';
begin

   -- map internal signals to outputs
   grant1  <= g1_i;
   grant2  <= g2_i;
   data_out<= dout_i;
   valid   <= vld_i;

   -------------------------------------------------------------------------
   -- main arbitration process: checks both req1 and req2 each clock
   proc_route : process(clk)
      variable p1   : unsigned(1 downto 0);  -- local copy of prio1
      variable p2   : unsigned(1 downto 0);  -- local copy of prio2
   begin
      if rising_edge(clk) then
         if reset = '1' then
            -- reset all flags and turn
            g1_i   <= '0';
            g2_i   <= '0';
            dout_i <= (others=>'0');
            vld_i  <= '0';
            turn_i <= '0';  -- default next tie-break to port1
         else
            -- default deassert for this cycle
            g1_i   <= '0';
            g2_i   <= '0';
            dout_i <= (others=>'0');
            vld_i  <= '0';

            -- grab priorities at top of each cycle
            p1 := unsigned(data1(129 downto 128));
            p2 := unsigned(data2(129 downto 128));

            -- if both are requesting
            if req1 = '1' and req2 = '1' then
               if p1 > p2 then
                  -- port1 has higher priority
                  dout_i <= data1(127 downto 0);
                  vld_i  <= '1';
                  g1_i   <= '1';
               elsif p2 > p1 then
                  -- port2 wins on higher priority
                  dout_i <= data2(127 downto 0);
                  vld_i  <= '1';
                  g2_i   <= '1';
               else
                  -- equal priority: use round-robin toggle
                  if turn_i = '0' then
                     dout_i <= data1(127 downto 0);
                     vld_i  <= '1';
                     g1_i   <= '1';
                     turn_i <= '1';  -- next time, port2 first
                  else
                     dout_i <= data2(127 downto 0);
                     vld_i  <= '1';
                     g2_i   <= '1';
                     turn_i <= '0';  -- next time, port1 first
                  end if;
               end if;

            -- only port1 requests
            elsif req1 = '1' then
               dout_i <= data1(127 downto 0);
               vld_i  <= '1';
               g1_i   <= '1';

            -- only port2 requests
            elsif req2 = '1' then
               dout_i <= data2(127 downto 0);
               vld_i  <= '1';
               g2_i   <= '1';
            end if;
         end if;
      end if;
   end process proc_route;

end architecture humanified;

