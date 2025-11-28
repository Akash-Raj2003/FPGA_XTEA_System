LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY xtea_top IS
  PORT(
    clk            : IN  STD_LOGIC;                 -- system clock
    reset_n        : IN  STD_LOGIC;                 -- active-low reset
    encryption     : IN  STD_LOGIC;                 -- '1' = encrypt, '0' = decrypt
    key_data_valid : IN  STD_LOGIC;                 -- pulse when new key/data is available
    data_word_in   : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);  -- 32-bit input piece
    key_word_in    : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);  -- 32-bit key piece
    data_word_out  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);  -- 32-bit result
    data_ready     : OUT STD_LOGIC;                 -- pulses when data_word_out is valid
    decrypt_done   : OUT STD_LOGIC                  -- pulses once per full 128-bit decryption
  );
END ENTITY xtea_top;

ARCHITECTURE obf OF xtea_top IS

  -- buffer for the 128-bit key (4 × 32 bits)
  SIGNAL kb      : STD_LOGIC_VECTOR(127 DOWNTO 0);
  -- buffer for the 128-bit data to encrypt/decrypt
  SIGNAL db_in   : STD_LOGIC_VECTOR(127 DOWNTO 0);
  -- buffer to hold the 128-bit output from XTEA core
  SIGNAL db_out  : STD_LOGIC_VECTOR(127 DOWNTO 0);

  -- FSM for controlling the algorithm phases
  TYPE st_t IS (S_IDLE, S_LOAD, S_WORK, S_EJECT);
  SIGNAL st      : st_t := S_IDLE;               -- current state
  SIGNAL idx     : INTEGER RANGE 0 TO 3 := 0;    -- selects which 32-bit chunk

  -- handshake pulses between FSM and core
  SIGNAL kick        : STD_LOGIC := '0';         -- start processing
  SIGNAL finish      : STD_LOGIC := '0';         -- processing done
  SIGNAL dd_flag     : STD_LOGIC := '0';         -- decrypt_done pulse

BEGIN

  -- connect internal flag to the output port
  decrypt_done <= dd_flag;
  -- control_fsm: loads 4 words in, then ejects 4 words out
  control_fsm: PROCESS(clk, reset_n)
  BEGIN
    IF reset_n = '0' THEN
      -- reset all the signals and go to idle
      st         <= S_IDLE;
      idx        <= 0;
      kb         <= (OTHERS => '0');
      db_in      <= (OTHERS => '0');
      data_ready <= '0';
      kick       <= '0';
      dd_flag    <= '0';

    ELSIF rising_edge(clk) THEN
      -- default: clear these one-shot signals
      data_ready <= '0';
      kick       <= '0';
      dd_flag    <= '0';

      CASE st IS

        WHEN S_IDLE =>
          -- waiting for the first 32-bit word + key to arrive
          IF key_data_valid = '1' THEN
            kb(127 DOWNTO 96)    <= key_word_in;   -- load key word0
            db_in(127 DOWNTO 96) <= data_word_in;  -- load data word0
            idx   <= 1;                            -- next index = 1
            st    <= S_LOAD;                      -- move to LOAD state
          END IF;

        WHEN S_LOAD =>
          -- load words 1..3
          IF key_data_valid = '1' AND idx >= 1 AND idx <= 3 THEN
            kb((4-idx)*32-1 DOWNTO (3-idx)*32)    <= key_word_in;
            db_in((4-idx)*32-1 DOWNTO (3-idx)*32) <= data_word_in;
            IF idx = 3 THEN
              kick <= '1';      -- tell core to start processing
              st   <= S_WORK;   -- go to work state
            ELSE
              idx <= idx + 1;   -- load next chunk
            END IF;
          END IF;

        WHEN S_WORK =>
          -- core is processing; wait for finish flag
          IF finish = '1' THEN
            idx <= 0;          -- prepare to eject word0
            st  <= S_EJECT;    -- move to eject state
          END IF;

        WHEN S_EJECT =>
          -- output the 4 × 32-bit result words
          IF idx <= 3 THEN
            data_word_out <= db_out(127-idx*32 DOWNTO 96-idx*32);
            data_ready    <= '1';       -- pulse output valid
            IF idx = 0 THEN
              dd_flag <= '1';          -- signal decrypt_done on first eject
            END IF;
            IF idx = 3 THEN
              st <= S_IDLE;            -- all done, back to idle
            ELSE
              idx <= idx + 1;          -- next word
            END IF;
          END IF;

      END CASE;
    END IF;
  END PROCESS control_fsm;

  -- xtea_core: does the actual 32-round encrypt/decrypt
  xtea_core: PROCESS(clk, reset_n)
    VARIABLE vsum    : UNSIGNED(31 DOWNTO 0);     -- running sum
    VARIABLE vdelta  : UNSIGNED(31 DOWNTO 0) := x"9E3779B9";
    VARIABLE a, b, c, d : UNSIGNED(31 DOWNTO 0);   -- four data words
    VARIABLE k0,k1,k2,k3 : UNSIGNED(31 DOWNTO 0);  -- four key words
    VARIABLE rnd     : INTEGER RANGE 0 TO 31;     -- round counter
  BEGIN
    IF reset_n = '0' THEN
      finish <= '0';       -- clear finish flag
      db_out <= (OTHERS => '0');

    ELSIF rising_edge(clk) THEN
      IF st = S_WORK AND kick = '1' THEN
        -- unpack 128 bits into a,b,c,d
        a := UNSIGNED(db_in(127 DOWNTO 96));
        b := UNSIGNED(db_in(95  DOWNTO 64));
        c := UNSIGNED(db_in(63  DOWNTO 32));
        d := UNSIGNED(db_in(31  DOWNTO  0));

        -- unpack the 128-bit key into k0..k3
        k0 := UNSIGNED(kb(127 DOWNTO 96));
        k1 := UNSIGNED(kb(95  DOWNTO 64));
        k2 := UNSIGNED(kb(63  DOWNTO 32));
        k3 := UNSIGNED(kb(31  DOWNTO  0));

        -- initialize sum: C6EF3720 for decrypt, 0 for encrypt
        IF encryption = '0' THEN
          vsum := x"C6EF3720";
        ELSE
          vsum := (OTHERS => '0');
        END IF;

        -- run 32 rounds
        FOR rnd IN 0 TO 31 LOOP
          IF encryption = '1' THEN
            -- encryption steps
            a := a + ((((b sll 4) XOR (b srl 5)) + b) XOR (vsum + k0));
            c := c + ((((d sll 4) XOR (d srl 5)) + d) XOR (vsum + k0));
            vsum := vsum + vdelta;
            b := b + ((((a sll 4) XOR (a srl 5)) + a) XOR (vsum + k1));
            d := d + ((((c sll 4) XOR (c srl 5)) + c) XOR (vsum + k1));
          ELSE
            -- decryption steps
            d := d - ((((c sll 4) XOR (c srl 5)) + c) XOR (vsum + k1));
            b := b - ((((a sll 4) XOR (a srl 5)) + a) XOR (vsum + k1));
            vsum := vsum - vdelta;
            c := c - ((((d sll 4) XOR (d srl 5)) + d) XOR (vsum + k0));
            a := a - ((((b sll 4) XOR (b srl 5)) + b) XOR (vsum + k0));
          END IF;
        END LOOP;

        -- pack result back into 128-bit buffer
        db_out(127 DOWNTO 96) <= STD_LOGIC_VECTOR(a);
        db_out(95  DOWNTO 64) <= STD_LOGIC_VECTOR(b);
        db_out(63  DOWNTO 32) <= STD_LOGIC_VECTOR(c);
        db_out(31  DOWNTO  0) <= STD_LOGIC_VECTOR(d);

        finish <= '1';       -- tell FSM we?re done

      ELSE
        finish <= '0';       -- clear finish if not working
      END IF;
    END IF;
  END PROCESS xtea_core;

END ARCHITECTURE obf;

