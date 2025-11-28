library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity mini_router_wrapper is
   port (
      clk       : in  std_logic;
      reset     : in  std_logic;
      data1     : in  std_logic_vector(129 downto 0);
      req1      : in  std_logic;
      grant1    : out std_logic;
      data2     : in  std_logic_vector(129 downto 0);
      req2      : in  std_logic;
      grant2    : out std_logic;
      data_out  : out std_logic_vector(127 downto 0);
      valid     : out std_logic
   );
end entity mini_router_wrapper;

architecture rtl of mini_router_wrapper is

   component mini_router
      port (
         clk       : in  std_logic;
         reset     : in  std_logic;
         data1     : in  std_logic_vector(129 downto 0);
         req1      : in  std_logic;
         grant1    : out std_logic;
         data2     : in  std_logic_vector(129 downto 0);
         req2      : in  std_logic;
         grant2    : out std_logic;
         data_out  : out std_logic_vector(127 downto 0);
         valid     : out std_logic
      );
   end component;

begin

   mini_router_inst : mini_router
      port map (
         clk       => clk,
         reset     => reset,
         data1     => data1,
         req1      => req1,
         grant1    => grant1,
         data2     => data2,
         req2      => req2,
         grant2    => grant2,
         data_out  => data_out,
         valid     => valid
      );

end architecture rtl;


