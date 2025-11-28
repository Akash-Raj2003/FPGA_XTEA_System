LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY xtea_tb IS
END ENTITY;

ARCHITECTURE sim OF xtea_tb IS

    COMPONENT xtea_top IS
        PORT (
            clk            : IN  STD_LOGIC;
            reset_n        : IN  STD_LOGIC;
            encryption     : IN  STD_LOGIC;
            key_data_valid : IN  STD_LOGIC;
            data_word_in   : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
            key_word_in    : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
            data_word_out  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
            data_ready     : OUT STD_LOGIC
        );
    END COMPONENT;

    SIGNAL clk            : STD_LOGIC := '0';
    SIGNAL reset_n        : STD_LOGIC := '0';
    SIGNAL encryption     : STD_LOGIC := '0';
    SIGNAL key_data_valid : STD_LOGIC := '0';
    SIGNAL data_word_in   : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL key_word_in    : STD_LOGIC_VECTOR(31 DOWNTO 0) := (OTHERS => '0');
    SIGNAL data_word_out  : STD_LOGIC_VECTOR(31 DOWNTO 0);
    SIGNAL data_ready     : STD_LOGIC;

    -- Input test vectors
    CONSTANT input_data : STD_LOGIC_VECTOR(127 DOWNTO 0) :=
        x"A5A5A5A501234567FEDCBA985A5A5A5A";
    CONSTANT key_data : STD_LOGIC_VECTOR(127 DOWNTO 0) :=
        x"DEADBEEF0123456789ABCDEFDEADBEEF";

    SIGNAL result       : STD_LOGIC_VECTOR(127 DOWNTO 0) := (OTHERS => '0');
    SIGNAL output_index : INTEGER := 0;

BEGIN

    -- Clock generation
    clk <= NOT clk AFTER 5 ns;

    -- Instantiate DUT
    DUT: xtea_top
        PORT MAP (
            clk            => clk,
            reset_n        => reset_n,
            encryption     => encryption,
            key_data_valid => key_data_valid,
            data_word_in   => data_word_in,
            key_word_in    => key_word_in,
            data_word_out  => data_word_out,
            data_ready     => data_ready
        );

    -- Stimulus process
    stim_proc: PROCESS
    BEGIN
        -- Reset
        reset_n <= '0';
        WAIT FOR 20 ns;
        reset_n <= '1';
        WAIT FOR 20 ns;

        -- Load key and data (4 cycles)
        FOR i IN 0 TO 3 LOOP
            key_word_in    <= key_data(127 - i*32 DOWNTO 96 - i*32);
            data_word_in   <= input_data(127 - i*32 DOWNTO 96 - i*32);
            key_data_valid <= '1';
            WAIT FOR 10 ns;
            key_data_valid <= '0';
            WAIT FOR 10 ns;
        END LOOP;

        -- Wait for data_ready
        WAIT UNTIL data_ready = '1';

        -- Capture 4 output words
        FOR i IN 0 TO 3 LOOP
            WAIT FOR 10 ns;
            result(127 - i*32 DOWNTO 96 - i*32) <= data_word_out;
        END LOOP;

        -- Wait and check result
        WAIT FOR 20 ns;
        ASSERT result = input_data
            REPORT "? Decryption failed: output does not match original data"
            SEVERITY ERROR;

        REPORT "? SUCCESS: Decryption matches original data";
        WAIT;

    END PROCESS;

END ARCHITECTURE;

