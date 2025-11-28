library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity top is
  port(
    clk_i    : in  std_logic;                   -- main clock
    rst_i    : in  std_logic;                   -- active-high reset
    in_pkt1  : in  std_logic_vector(129 downto 0); -- input port1 (prio+payload)
    in_pkt2  : in  std_logic_vector(129 downto 0); -- input port2 (prio+payload)
    req1_i   : in  std_logic;                   -- request1 from port1
    req2_i   : in  std_logic                    -- request2 from port2
  );
end entity top;

architecture human_ver1 of top is
  -- signals from the router
  signal r_grant1   : std_logic;               -- grant back to port1
  signal r_grant2   : std_logic;               -- grant back to port2
  signal r_data_out : std_logic_vector(127 downto 0); -- selected payload
  signal r_valid    : std_logic;               -- indicates r_data_out is stable

  -- XTEA interface wires
  signal mode_enc   : std_logic := '1';        -- '1'=encrypt, '0'=decrypt
  signal kdv        : std_logic := '0';        -- key/data valid strobe
  signal wdin       : std_logic_vector(31 downto 0);  -- word into XTEA
  signal kwin       : std_logic_vector(31 downto 0);  -- key word into XTEA
  signal wdout      : std_logic_vector(31 downto 0);  -- word output from XTEA
  signal drdy       : std_logic;               -- data ready from XTEA

  -- local buffers for full 128-bit blocks
  signal buf_in     : std_logic_vector(127 downto 0); -- latch from router
  signal buf_enc    : std_logic_vector(127 downto 0); -- store encrypted block
  signal buf_dec    : std_logic_vector(127 downto 0); -- store decrypted block

  signal idx_cnt    : integer range 0 to 3 := 0;      -- index counter for words

  -- inactive-high reset for XTEA core
  signal rst_n      : std_logic;

  -- FSM states for feeding XTEA and capturing results
  type fsm_t is (
    S_IDLE,
    S_L0, S_L0D,
    S_L1, S_L1D,
    S_L2, S_L2D,
    S_L3, S_L3D,
    S_WAIT_ENC,
    S_CAP_ENC,
    S_D0, S_D0D,
    S_D1, S_D1D,
    S_D2, S_D2D,
    S_D3, S_D3D,
    S_WAIT_DEC
  );
  signal fsm_state  : fsm_t := S_IDLE;

begin
  -- invert reset for XTEA (it expects active-low)
  rst_n <= not rst_i;

  -----------------------------------------------------------------------
  -- mini router instantiation
  router_inst : entity work.minirouter
    port map(
      clk    => clk_i,
      reset  => rst_i,
      data1  => in_pkt1,
      req1   => req1_i,
      grant1 => r_grant1,
      data2  => in_pkt2,
      req2   => req2_i,
      grant2 => r_grant2,
      data_out => r_data_out,
      valid   => r_valid
    );

  -----------------------------------------------------------------------
  -- XTEA core instantiation
  xtea_inst : entity work.xtea_top
    port map(
      clk            => clk_i,
      reset_n        => rst_n,
      encryption     => mode_enc,
      key_data_valid => kdv,
      data_word_in   => wdin,
      key_word_in    => kwin,
      data_word_out  => wdout,
      data_ready     => drdy
    );

  -----------------------------------------------------------------------
  -- Main FSM: handles feeding and capturing of 128-bit blocks
  process(clk_i)
  begin
    if rising_edge(clk_i) then
      if rst_i = '1' then
        -- reset everything
        fsm_state   <= S_IDLE;
        kdv         <= '0';
        idx_cnt     <= 0;
        mode_enc    <= '1';  -- start in encrypt mode
      else
        case fsm_state is
          when S_IDLE =>
            if r_valid = '1' then
              buf_in    <= r_data_out;    -- latch 128-bit router data
              fsm_state <= S_L0;          -- go feed first word
            end if;

          -- load word 0 into XTEA
          when S_L0 =>
            wdin       <= buf_in(127 downto 96);
            kwin       <= x"DEADBEEF"; -- sample key
            kdv        <= '1';
            fsm_state  <= S_L0D;
          when S_L0D =>
            kdv        <= '0';
            fsm_state  <= S_L1;

          -- load word 1
          when S_L1 =>
            wdin       <= buf_in(95 downto 64);
            kwin       <= x"01234567";
            kdv        <= '1';
            fsm_state  <= S_L1D;
          when S_L1D =>
            kdv        <= '0';
            fsm_state  <= S_L2;

          -- load word 2
          when S_L2 =>
            wdin       <= buf_in(63 downto 32);
            kwin       <= x"89ABCDEF";
            kdv        <= '1';
            fsm_state  <= S_L2D;
          when S_L2D =>
            kdv        <= '0';
            fsm_state  <= S_L3;

          -- load word 3
          when S_L3 =>
            wdin       <= buf_in(31 downto 0);
            kwin       <= x"DEADBEEF";
            kdv        <= '1';
            fsm_state  <= S_L3D;
          when S_L3D =>
            kdv        <= '0';
            idx_cnt    <= 0;
            fsm_state  <= S_WAIT_ENC;

          -- wait for encryption output
          when S_WAIT_ENC =>
            if drdy = '1' then
              case idx_cnt is
                when 0 => buf_enc(127 downto 96) <= wdout;
                when 1 => buf_enc(95  downto 64) <= wdout;
                when 2 => buf_enc(63  downto 32) <= wdout;
                when 3 => buf_enc(31  downto  0) <= wdout;
                when others => null;
              end case;
              if idx_cnt = 3 then
                mode_enc   <= '0';  -- switch to decrypt mode
                fsm_state  <= S_D0;
              else
                idx_cnt <= idx_cnt + 1;
              end if;
            end if;

          -- decrypt word 0
          when S_D0 =>
            wdin       <= buf_enc(127 downto 96);
            kwin       <= x"DEADBEEF";
            kdv        <= '1';
            fsm_state  <= S_D0D;
          when S_D0D =>
            kdv        <= '0';
            fsm_state  <= S_D1;

          -- decrypt word 1
          when S_D1 =>
            wdin       <= buf_enc(95 downto 64);
            kwin       <= x"01234567";
            kdv        <= '1';
            fsm_state  <= S_D1D;
          when S_D1D =>
            kdv        <= '0';
            fsm_state  <= S_D2;

          -- decrypt word 2
          when S_D2 =>
            wdin       <= buf_enc(63 downto 32);
            kwin       <= x"89ABCDEF";
            kdv        <= '1';
            fsm_state  <= S_D2D;
          when S_D2D =>
            kdv        <= '0';
            fsm_state  <= S_D3;

          -- decrypt word 3
          when S_D3 =>
            wdin       <= buf_enc(31 downto 0);
            kwin       <= x"DEADBEEF";
            kdv        <= '1';
            fsm_state  <= S_D3D;
          when S_D3D =>
            kdv        <= '0';
            idx_cnt    <= 0;
            fsm_state  <= S_WAIT_DEC;

          -- capture decrypted output
          when S_WAIT_DEC =>
            if drdy = '1' then
              case idx_cnt is
                when 0 => buf_dec(127 downto 96) <= wdout;
                when 1 => buf_dec(95  downto 64) <= wdout;
                when 2 => buf_dec(63  downto 32) <= wdout;
                when 3 => buf_dec(31  downto  0) <= wdout;
                when others => null;
              end case;
              if idx_cnt = 3 then
                mode_enc   <= '1';  -- back to encrypt mode
                fsm_state  <= S_IDLE;
              else
                idx_cnt <= idx_cnt + 1;
              end if;
            end if;

          when others =>
            -- safety: go idle
            fsm_state <= S_IDLE;
        end case;
      end if;
    end if;
  end process;

end architecture human_ver1;

