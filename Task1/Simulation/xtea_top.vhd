LIBRARY IEEE;
USE IEEE.STD_LOGIC_1164.ALL;
USE IEEE.NUMERIC_STD.ALL;

ENTITY xtea_top IS
    PORT(
        clk            : IN  STD_LOGIC;
        reset_n        : IN  STD_LOGIC;
        encryption     : IN  STD_LOGIC;
        key_data_valid : IN  STD_LOGIC;
        data_word_in   : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        key_word_in    : IN  STD_LOGIC_VECTOR(31 DOWNTO 0);
        data_word_out  : OUT STD_LOGIC_VECTOR(31 DOWNTO 0);
        data_ready     : OUT STD_LOGIC
    );
END ENTITY xtea_top;

ARCHITECTURE rtl OF xtea_top IS


    --control flags
    SIGNAL procDone     : STD_LOGIC;
    SIGNAL goProc       : STD_LOGIC;

    SIGNAL wcounter     : INTEGER RANGE 0 TO 3; --counts the words

    TYPE st_t           IS (S_IDLE, S_LOAD, S_PROC, S_OUT);     --different states
    SIGNAL st           : st_t;


    --internal registers
    
    SIGNAL regDataIn    : STD_LOGIC_VECTOR(127 DOWNTO 0);
    SIGNAL regDataOut   : STD_LOGIC_VECTOR(127 DOWNTO 0);
    SIGNAL regK         : STD_LOGIC_VECTOR(127 DOWNTO 0);

BEGIN

   ctrl_proc: PROCESS(clk, reset_n)
   BEGIN
      IF reset_n = '0' THEN      --reset set to 0 in the begining to initialise all the registers
        st         <= S_IDLE;
        wcounter   <= 0;
        regK       <= (OTHERS => '0');
        regDataIn  <= (OTHERS => '0');
        data_ready <= '0';
        goProc     <= '0';

      ELSIF rising_edge(clk) THEN
            -- defaults each cycle
          data_ready <= '0';
          goProc     <= '0';
          CASE st IS              -- look at which state program is in 
            WHEN S_IDLE =>
              IF key_data_valid = '1' THEN       --move to load state if data_key is valid
                  st       <= S_LOAD;
                  wcounter <= 1;              --word counter set to one to indicate the first word has been loaded
                  regK(127 DOWNTO 96) <= key_word_in;             --the first 32 bits of key and data are loaded in 
                  regDataIn(127 DOWNTO 96) <= data_word_in;
              END IF;

            WHEN S_LOAD =>
              IF key_data_valid = '1' THEN       --state to load the key and data values with the help of word counter
                 CASE wcounter IS              --word counter gets set to +1 (1 higher ) every clock cycle
                     WHEN 1 =>
                       regK(95 DOWNTO 64)<= key_word_in;
                       regDataIn(95 DOWNTO 64) <= data_word_in;
                       wcounter <= 2;                  
                     WHEN 2 =>
                       regK(63 DOWNTO 32)<= key_word_in;
                       regDataIn(63 DOWNTO 32) <= data_word_in;
                       wcounter <= 3;
                     WHEN 3 =>
                       regK(31 DOWNTO 0) <= key_word_in;
                       regDataIn(31 DOWNTO 0) <= data_word_in;
                       st       <= S_PROC;                --after final key and data value are loaded, state set to S_PROC
                       goProc   <= '1';
                       WHEN OTHERS =>
                            null;
                  END CASE;
               END IF;

             WHEN S_PROC =>      --processing state
               IF procDone = '1' THEN
                   st       <= S_OUT;        --state changed to output state and word counter is set to 0 
                   wcounter <= 0;
               END IF;
             WHEN S_OUT =>
               CASE wcounter IS             --word counter used to help get all the values into data_word_out 32 bits at a time
                 WHEN 0 =>
                    data_word_out <= regDataOut(127 DOWNTO 96);
                    data_ready <= '1';
                    wcounter  <= 1;
                    WHEN 1 =>
                       data_word_out <= regDataOut(95 DOWNTO 64);
                       data_ready    <= '1';
                       wcounter      <= 2;
                    WHEN 2 =>
                       data_word_out <= regDataOut(63 DOWNTO 32);
                       data_ready    <= '1';
                       wcounter      <= 3;
                    WHEN 3 =>
                        data_word_out <= regDataOut(31 DOWNTO 0);
                        data_ready    <= '1';
                        st            <= S_IDLE;                --state set to idle after final 32 bit chunk is loaded to data_word_out
                    WHEN OTHERS =>
                        st <= S_IDLE;
             END CASE;
         END CASE;
         END IF;
    END PROCESS ctrl_proc;

    crypt_proc: PROCESS(clk, reset_n)
        VARIABLE accSum      : UNSIGNED(31 DOWNTO 0);          
        VARIABLE DLT         : UNSIGNED(31 DOWNTO 0) := x"9E3779B9";  --delta value needed for the xtea algorithm
        VARIABLE D0, D1, D2, D3 : UNSIGNED(31 DOWNTO 0);       --used to store data used for calculation
        VARIABLE K0, K1, K2, K3 : UNSIGNED(31 DOWNTO 0);        --used to store keys used for calculation
        VARIABLE rndCntr     : INTEGER RANGE 0 TO 31;            --counts the loop number when encryption and decryption is done
    BEGIN
      IF reset_n = '0' THEN               
          procDone    <= '0';
          regDataOut  <= (OTHERS => '0');
      ELSIF rising_edge(clk) THEN
          IF st = S_PROC AND goProc = '1' THEN
            D0 := UNSIGNED(regDataIn(127 DOWNTO 96));
            D1 := UNSIGNED(regDataIn(95  DOWNTO 64));
            D2 := UNSIGNED(regDataIn(63  DOWNTO 32));
            D3 := UNSIGNED(regDataIn(31  DOWNTO 0));
            K0 := UNSIGNED(regK(127 DOWNTO 96));
            K1 := UNSIGNED(regK(95  DOWNTO 64));
            K2 := UNSIGNED(regK(63  DOWNTO 32));
            K3 := UNSIGNED(regK(31  DOWNTO 0));
          IF encryption = '1' THEN                --starts encryption function
                  
                accSum := (OTHERS => '0');
                DLT    := x"9E3779B9";
                  FOR rndCntr IN 0 TO 31 LOOP
                      D0 := D0 + ((((D1 sll 4) XOR (D1 srl 5)) + D1) XOR (accSum + K0));
                      D2 := D2 + ((((D3 sll 4) XOR (D3 srl 5)) + D3) XOR (accSum + K0));
                      accSum := accSum + DLT;
                      D1 := D1 + ((((D0 sll 4) XOR (D0 srl 5)) + D0) XOR (accSum + K1));
                      D3 := D3 + ((((D2 sll 4) XOR (D2 srl 5)) + D2) XOR (accSum + K1));
                  END LOOP;
          ELSE
               
                accSum := x"C6EF3720";
                DLT    := x"9E3779B9";
                FOR rndCntr IN 0 TO 31 LOOP
                      D3 := D3 - ((((D2 sll 4) XOR (D2 srl 5)) + D2) XOR (accSum + K1));
                      D1 := D1 - ((((D0 sll 4) XOR (D0 srl 5)) + D0) XOR (accSum + K1));
                      accSum := accSum - DLT;
                      D2 := D2 - ((((D3 sll 4) XOR (D3 srl 5)) + D3) XOR (accSum + K0));
                      D0 := D0 - ((((D1 sll 4) XOR (D1 srl 5)) + D1) XOR (accSum + K0));
                END LOOP;
         END IF;

  
            regDataOut(127 DOWNTO 96) <= STD_LOGIC_VECTOR(D0);        --the results of the calculations are put into the dataout register
            regDataOut(95  DOWNTO 64) <= STD_LOGIC_VECTOR(D1);
            regDataOut(63  DOWNTO 32) <= STD_LOGIC_VECTOR(D2);
            regDataOut(31  DOWNTO 0)  <= STD_LOGIC_VECTOR(D3);
            procDone <= '1';
            ELSE
                procDone <= '0';
            END IF;
        END IF;
    END PROCESS crypt_proc;

END ARCHITECTURE rtl;
