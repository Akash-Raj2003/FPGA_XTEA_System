LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;    -- Standard logic types (std_logic, std_logic_vector)
USE IEEE.NUMERIC_STD.ALL;       -- Numeric types and arithmetic for unsigned/signed

ENTITY xtea_top IS
    PORT (
        clk            : IN  STD_LOGIC;               -- System clock input
        reset_n        : IN  STD_LOGIC;               -- Active-low reset
        encryption     : IN  STD_LOGIC;               -- unused but required for compatibility
        key_data_valid : IN  STD_LOGIC;               -- Assert to load a new key word and data word
        data_word_in   : IN  STD_LOGIC_VECTOR(31 DOWNTO 0); -- 32-bit input data word
        key_word_in    : IN  STD_LOGIC_VECTOR(31 DOWNTO 0); -- 32-bit key word input
        data_word_out  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0); -- 32-bit output data word
        data_ready     : OUT STD_LOGIC                -- High when decrypted data is ready to read
    );
END ENTITY;

ARCHITECTURE rtl OF xtea_top IS

    -- Arrays to hold 4 words of key, input, and output
    TYPE word_array_t IS ARRAY(0 TO 3) OF STD_LOGIC_VECTOR(31 DOWNTO 0);
    -- Finite states for control FSM
    TYPE state_t IS (IDLE, LOAD, ENCRYPT, POST_ENCRYPT, PRE_DECRYPT, DECRYPT, OUTPUT);

    -- Internal storage signals
    SIGNAL key, data_in, data_out : word_array_t := (OTHERS => (OTHERS => '0'));
    SIGNAL input_index  : INTEGER RANGE 0 TO 3 := 0;  -- Index for loading key/data
    SIGNAL output_index : INTEGER RANGE 0 TO 3 := 0;  -- Index for streaming output words
    SIGNAL round_counter : INTEGER RANGE 0 TO 32 := 0; -- Round counter (0 to 32)
    SIGNAL state         : state_t := IDLE;           -- Current FSM state

    -- Working registers for the two 64-bit blocks (split into y/z and y_alt/z_alt)
    SIGNAL y, z, y_alt, z_alt : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL sum               : UNSIGNED(31 DOWNTO 0) := (OTHERS => '0'); -- Accumulated delta sum
    SIGNAL data_ready_int    : STD_LOGIC := '0'; -- Internal ready flag
    SIGNAL output_done       : BOOLEAN := FALSE; -- Tracks if output loop completed

    CONSTANT delta : UNSIGNED(31 DOWNTO 0) := X"9E3779B9"; -- XTEA delta constant

BEGIN

    -- Process sensitive to clock and asynchronous reset
    PROCESS(clk, reset_n)
        -- Local variables to simplify arithmetic operations
        VARIABLE v_y, v_z, v_y_alt, v_z_alt : UNSIGNED(31 DOWNTO 0);
        VARIABLE v_sum                      : UNSIGNED(31 DOWNTO 0);
        VARIABLE k0, k1                     : UNSIGNED(31 DOWNTO 0);
    BEGIN
        -- Reset logic: clear all state and buffers
        IF reset_n = '0' THEN
            state         <= IDLE;
            input_index   <= 0;
            output_index  <= 0;
            round_counter <= 0;
            key           <= (OTHERS => (OTHERS => '0'));
            data_in       <= (OTHERS => (OTHERS => '0'));
            data_out      <= (OTHERS => (OTHERS => '0'));
            y             <= (OTHERS => '0');
            z             <= (OTHERS => '0');
            y_alt         <= (OTHERS => '0');
            z_alt         <= (OTHERS => '0');
            sum           <= (OTHERS => '0');
            data_ready_int<= '0';
            output_done   <= FALSE;

        ELSIF rising_edge(clk) THEN
            CASE state IS
                -- IDLE: waiting for key and data words to be loaded
                WHEN IDLE =>
                    data_ready_int <= '0';
                    IF key_data_valid = '1' THEN
                        key(input_index)     <= key_word_in;   -- Load 32-bit key word
                        data_in(input_index) <= data_word_in;  -- Load 32-bit data word
                        -- Move to next index or next state when full
                        IF input_index = 3 THEN
                            input_index <= 0;
                            state <= LOAD;
                        ELSE
                            input_index <= input_index + 1;
                        END IF;
                    END IF;

                -- LOAD: initialize working registers for encryption pass
                WHEN LOAD =>
                    y     <= data_in(0);
                    z     <= data_in(1);
                    y_alt <= data_in(2);
                    z_alt <= data_in(3);
                    sum   <= (OTHERS => '0');
                    round_counter <= 0;
                    state <= ENCRYPT;

                -- ENCRYPT: single XTEA round on both blocks
                WHEN ENCRYPT =>
                    -- Move signals to variables for arithmetic
                    v_y     := unsigned(y);
                    v_z     := unsigned(z);
                    v_y_alt := unsigned(y_alt);
                    v_z_alt := unsigned(z_alt);
                    v_sum   := sum;

                    -- Block 1 operations (commented real XTEA lines kept)
                     k0 := unsigned(key(to_integer(v_sum(1 DOWNTO 0))));
                     v_y := v_y + (((v_z sll 4) xor (v_z srl 5)) + v_z) xor (v_sum + k0);
            --        v_sum := v_sum + delta;                  -- Add delta
--                    v_y   := v_y + 1;                        -- Simplified placeholder
  --                  v_z   := v_z + 1;

                     k1 := unsigned(key(to_integer(v_sum(12 DOWNTO 11))));
                     v_z := v_z + (((v_y sll 4) xor (v_y srl 5)) + v_y) xor (v_sum + k1);

                    -- Block 2 operations
                     k0 := unsigned(key(to_integer(v_sum(1 DOWNTO 0))));
                     v_y_alt := v_y_alt + (((v_z_alt sll 4) xor (v_z_alt srl 5)) + v_z_alt) xor (v_sum + k0);
                     k1 := unsigned(key(to_integer(v_sum(12 DOWNTO 11))));
                     v_z_alt := v_z_alt + (((v_y_alt sll 4) xor (v_y_alt srl 5)) + v_y_alt) xor (v_sum + k1);

                    -- Write back
                    y     <= std_logic_vector(v_y);
                    z     <= std_logic_vector(v_z);
                    y_alt <= std_logic_vector(v_y_alt);
                    z_alt <= std_logic_vector(v_z_alt);
                    sum   <= v_sum;

                    -- Loop control: after 32 rounds, transition
                    IF round_counter = 32 THEN
                        -- Store encrypted blocks
                        data_in(0) <= std_logic_vector(v_y);
                        data_in(1) <= std_logic_vector(v_z);
                        data_in(2) <= std_logic_vector(v_y_alt);
                        data_in(3) <= std_logic_vector(v_z_alt);
                        round_counter <= 0;
                        sum           <= X"C6EF3720";  -- Starting sum for decryption
                        state         <= POST_ENCRYPT;
                    ELSE
                        round_counter <= round_counter + 1;
                    END IF;

                -- POST_ENCRYPT: short pause to let registers update
                WHEN POST_ENCRYPT =>
                    state <= PRE_DECRYPT;

                -- PRE_DECRYPT: reload encrypted data to registers
                WHEN PRE_DECRYPT =>
                    y     <= data_in(0);
                    z     <= data_in(1);
                    y_alt <= data_in(2);
                    z_alt <= data_in(3);
                    state <= DECRYPT;

                -- DECRYPT: single round inverse of XTEA on both blocks
                WHEN DECRYPT =>
                    v_y     := unsigned(y);
                    v_z     := unsigned(z);
                    v_y_alt := unsigned(y_alt);
                    v_z_alt := unsigned(z_alt);
                    v_sum   := sum;

                    -- Block 1 inverse
                     k1 := unsigned(key(to_integer(v_sum(12 DOWNTO 11))));
                     v_z := v_z - (((v_y sll 4) xor (v_y srl 5)) + v_y) xor (v_sum + k1);

               --     v_sum := v_sum - delta;                  -- Subtract delta
   --                 v_y   := v_y - 1;                        -- Simplified placeholder
     --               v_z   := v_z - 1;

                    -- Block 2 inverse
                     k0 := unsigned(key(to_integer(v_sum(1 DOWNTO 0))));
                     v_y := v_y - (((v_z sll 4) xor (v_z srl 5)) + v_z) xor (v_sum + k0);
                     k0 := unsigned(key(to_integer(v_sum(1 DOWNTO 0))));
                     v_y_alt := v_y_alt - (((v_z_alt sll 4) xor (v_z_alt srl 5)) + v_z_alt) xor (v_sum + k0);

                    -- Write back
                    y     <= std_logic_vector(v_y);
                    z     <= std_logic_vector(v_z);
                    y_alt <= std_logic_vector(v_y_alt);
                    z_alt <= std_logic_vector(v_z_alt);
                    sum   <= v_sum;

                    -- Check rounds complete
                    IF round_counter = 32 THEN
                        -- Save decrypted result
                        data_out(0)      <= std_logic_vector(v_y);
                        data_out(1)      <= std_logic_vector(v_z);
                        data_out(2)      <= std_logic_vector(v_y_alt);
                        data_out(3)      <= std_logic_vector(v_z_alt);
                        output_index     <= 0;
                        output_done      <= FALSE;
                        data_ready_int   <= '1';        -- Signal output is ready
                        state            <= OUTPUT;
                    ELSE
                        round_counter    <= round_counter + 1;
                    END IF;

                -- OUTPUT: stream out four decrypted words
                WHEN OUTPUT =>
                    data_word_out <= data_out(output_index);
                    IF output_index = 3 THEN
                        IF output_done = TRUE THEN
                            data_ready_int <= '0';
                            state          <= IDLE;  -- Finished, go back to IDLE
                        ELSE
                            output_done <= TRUE;      -- First pass done, allow second pass to reset
                        END IF;
                    ELSE
                        output_index <= output_index + 1;
                    END IF;

                WHEN OTHERS =>
                    state <= IDLE; -- Fallback to safe state
            END CASE;
        END IF;
    END PROCESS;

    -- Drive external ready signal
    data_ready <= data_ready_int;

END ARCHITECTURE;
