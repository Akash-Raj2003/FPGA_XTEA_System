library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity mini_router_tb is
end mini_router_tb;

architecture arc of mini_router_tb is

    constant T_CLK      : time := 10 ns;                --clock period constant
    constant RESET_TIME : time := 25 ns;                --time of reset duration

    signal clk_tb      : std_logic := '1';              --testbench clock
    signal reset_tb    : std_logic := '0';             
    signal data1_tb    : std_logic_vector(9 downto 0) := (others => '0'); --data input 1
    signal req1_tb     : std_logic := '0';                                --request for data1
    signal grant1_tb   : std_logic;                                       --grant signal for data
    signal data2_tb    : std_logic_vector(9 downto 0) := (others => '0');    --data2 input
    signal req2_tb     : std_logic := '0';                                --request for data2
    signal grant2_tb   : std_logic;                                        --grant for data2
    signal data_out_tb : std_logic_vector(7 downto 0);
    signal valid_tb    : std_logic;                       --states if output data is valid

    signal end_sim     : std_logic := '1';

    component mini_router is
        port (
            clk      : in  std_logic;
            reset    : in  std_logic;
            data1    : in  std_logic_vector(9 downto 0);
            req1     : in  std_logic;
            grant1   : out std_logic;
            data2    : in  std_logic_vector(9 downto 0);
            req2     : in  std_logic;
            grant2   : out std_logic;
            data_out : out std_logic_vector(7 downto 0);
            valid    : out std_logic
        );
    end component;

begin

       --clock
    clk_tb <= (not clk_tb and end_sim) after T_CLK / 2;

    --device under test
    DUT : mini_router
    port map (
        clk      => clk_tb,
        reset    => reset_tb,
        data1    => data1_tb,
        req1     => req1_tb,                     --maps all the data
        grant1   => grant1_tb,
        data2    => data2_tb,
        req2     => req2_tb,
        grant2   => grant2_tb,
        data_out => data_out_tb,
        valid    => valid_tb
    );

    -- stimulus process
        stimuli_process : process(clk_tb)
    variable t : integer := 0;                    -- test case counter that starts at 0  
begin
    if rising_edge(clk_tb) then
        case t is                        --input sent based on value of t
            when 0 =>
                reset_tb <= '0';
                report "Testbench started. Applying reset.";

            when 1 =>
                reset_tb <= '1';

                req1_tb  <= '1';
                req2_tb  <= '0';
                data1_tb <= "01" & "00001010"; -- Priority 1, data 0x0A
                data2_tb <= "00" & "00001111"; -- Priority 0, data 0x0F
                report "Test 1: Only req1 active (P1), expect grant1 and data=0x0A";

            when 2 =>
                req1_tb  <= '0';
                req2_tb  <= '1';
                data1_tb <= "11" & "00001011"; -- Priority 3, data 0x0B
                data2_tb <= "10" & "00000101"; -- Priority 2, data 0x05
                report "Test 2: Only req2 active (P2), expect grant2 and data=0x05";

            when 3 =>
                req1_tb  <= '1';
                req2_tb  <= '1';
                data1_tb <= "11" & "00000001"; -- Priority 3, data 0x01
                data2_tb <= "01" & "00001100"; -- Priority 1, data 0x0C
                report "Test 3: Both active, data1 higher priority (P3), expect grant1 and data=0x01";

            when 4 =>
                data1_tb <= "10" & "00000010"; -- Priority 2, data 0x02
                data2_tb <= "11" & "00000011"; -- Priority 3, data 0x03
                report "Test 4: Both active, data2 higher priority (P3), expect grant2 and data=0x03";

            when 5 =>
                data1_tb <= "10" & "00000100"; -- Priority 2, data 0x04
                data2_tb <= "10" & "00000101"; -- Priority 2, data 0x05
                report "Test 5: Equal priority (P2), RR chooses data1, expect grant1 and data=0x04";

            when 6 =>
                report "Test 6: Equal priority again (P2), RR toggled to data2, expect grant2 and data=0x05";

            when 7 =>
                req1_tb <= '0';
                req2_tb <= '0';
                report "Test 7: No active requests, expect valid=0 and no grants";

            when 8 =>
                req1_tb <= '1';
                req2_tb <= '1';
                data1_tb <= "00" & "01010101"; -- Priority 0, data 0x55
                data2_tb <= "00" & "10101010"; -- Priority 0, data 0xAA
                report "Test 8: Equal lowest priority (P0), RR should choose data1, expect grant1 and data=0x55";

            when 9 =>
                report "Test 9: Repeat equal priority (P0), RR toggled to data2, expect grant2 and data=0xAA";

            when 10 =>
                data1_tb <= "01" & "11110000"; -- Priority 1, data 0xF0
                data2_tb <= "10" & "00001111"; -- Priority 2, data 0x0F
                report "Test 10: Data2 higher priority (P2), expect grant2 and data=0x0F";

            when 11 =>
                data1_tb <= "11" & "11001100"; -- Priority 3, data 0xCC
                data2_tb <= "11" & "00110011"; -- Priority 3, data 0x33
                report "Test 11: Equal highest priority (P3), RR should select data1, expect grant1 and data=0xCC";

            when 12 =>
                report "Test 12: Equal highest priority (P3), RR toggled to data2, expect grant2 and data=0x33";

            when 13 =>
                data1_tb <= "01" & std_logic_vector(to_unsigned(16#FE#, 8)); -- Priority 1, data 0xFE
                req1_tb  <= '1';
                req2_tb  <= '0';
                report "Test 13: Only req1 active (P1), expect grant1 and data=0xFE";

            when 14 =>
                data2_tb <= "10" & std_logic_vector(to_unsigned(16#A5#, 8)); -- Priority 2, data 0xA5
                req1_tb  <= '0';
                req2_tb  <= '1';
                report "Test 14: Only req2 active (P2), expect grant2 and data=0xA5";

            when 15 =>
                req1_tb <= '0';
                req2_tb <= '0';
                data1_tb <= (others => '0');
                data2_tb <= (others => '0');
                report "Test 15: Reset inputs, expect valid=0 and no grants";

            -- new tests to bring total cases to 25
            when 16 =>
                reset_tb <= '0';
                req1_tb  <= '0';
                req2_tb  <= '0';
                report "Test 16: Assert reset mid-sim, expect valid=0 and no grants";

            when 17 =>
                reset_tb <= '1';
                req1_tb  <= '1';
                req2_tb  <= '0';
                data1_tb <= "11" & "10101010"; -- P3, data=0xAA
                report "Test 17: Only req1 post-reset, expect grant1 and data=0xAA";

            when 18 =>
                req1_tb  <= '0';
                req2_tb  <= '1';
                data2_tb <= "00" & "11001100"; -- P0, data=0xCC
                report "Test 18: Only req2 post-reset, expect grant2 and data=0xCC";

            when 19 =>
                req1_tb  <= '1';
                req2_tb  <= '1';
                data1_tb <= "01" & "11111111"; -- P1, data=0xFF
                data2_tb <= "10" & "00000001"; -- P2, data=0x01
                report "Test 19: Both active, expect grant2 and data=0x01";

            when 20 =>
                data1_tb <= "10" & "10101010"; -- P2, data=0xAA
                data2_tb <= "10" & "01010101"; -- P2, data=0x55
                report "Test 20: Equal P2, RR link1, expect grant1 and data=0xAA";

            when 21 =>
                report "Test 21: Equal P2 again, RR toggled to link2, expect grant2 and data=0x55";

            when 22 =>
                req1_tb  <= '0';
                req2_tb  <= '0';
                report "Test 22: No active requests again, expect valid=0 and no grants";

            when 23 =>
                req1_tb  <= '1';
                data1_tb <= "11" & "00010001"; -- P3, data=0x11
                report "Test 23: Rapid req1 pulse only, expect grant1 and data=0x11";

            when 24 =>
                end_sim <= '0';
                report "All tests completed. Simulation stopping.";

            when others =>
                null;
        end case;
        t := t + 1;
    end if;
end process;


end architecture;



