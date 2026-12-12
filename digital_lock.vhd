-- Smart Digital Lock System (FSM based) - VHDL, version 3
-- Features: 4-digit passcode, wrong-attempt counter, WRONG ATTEMPT ALERT (warn),
--           alarm + lockout after 3 wrong attempts, auto re-lock,
--           change password (only while unlocked), 7-segment status display,
--           MASTER RESET code (restores default password and ends lockout).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity digital_lock is
  generic (
    UNLOCK_TIME  : positive := 20;  -- clock cycles door stays unlocked
    LOCKOUT_TIME : positive := 30;  -- clock cycles keypad is blocked
    WARN_TIME    : positive := 8;   -- clock cycles the wrong-attempt alert stays on
    ACK_TIME     : positive := 8    -- clock cycles the master-reset LED stays on
  );
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;                     -- hardware reset (restores 1234)
    key_valid  : in  std_logic;                     -- 1-clock pulse: a key was pressed
    key        : in  std_logic_vector(3 downto 0);  -- digit 0..9 (BCD)
    change_req : in  std_logic;                     -- 1-clock pulse: change password
    unlock     : out std_logic;                     -- '1' = door open
    alarm      : out std_logic;                     -- '1' = locked out (buzzer)
    warn       : out std_logic;                     -- '1' = short alert after a wrong attempt
    master_led : out std_logic;                     -- '1' = master reset was accepted
    wrong_cnt  : out std_logic_vector(1 downto 0);  -- wrong attempts so far
    seg        : out std_logic_vector(6 downto 0)   -- 7-segment, order g f e d c b a
  );
end entity;

architecture rtl of digital_lock is
  type state_t is (S_ENTRY, S_UNLOCKED, S_LOCKOUT, S_NEWCODE);
  type code_t  is array (0 to 3) of std_logic_vector(3 downto 0);

  constant DEFAULT_CODE : code_t := (x"1", x"2", x"3", x"4");
  constant MASTER_CODE  : code_t := (x"9", x"0", x"0", x"9");  -- master reset: 9-0-0-9

  signal code     : code_t := DEFAULT_CODE;        -- current stored password
  signal state    : state_t := S_ENTRY;
  signal idx      : integer range 0 to 3 := 0;
  signal midx     : integer range 0 to 3 := 0;     -- master-code matcher (lockout)
  signal bad      : std_logic := '0';              -- mismatch with user code
  signal mbad     : std_logic := '0';              -- mismatch with master code
  signal wrong    : integer range 0 to 3 := 0;
  signal timer    : integer range 0 to 255 := 0;
  signal warn_cnt : integer range 0 to 255 := 0;
  signal ack_cnt  : integer range 0 to 255 := 0;
begin

  process (clk, rst)
  begin
    if rst = '1' then
      code     <= DEFAULT_CODE;
      state    <= S_ENTRY;
      idx      <= 0;
      midx     <= 0;
      bad      <= '0';
      mbad     <= '0';
      wrong    <= 0;
      timer    <= 0;
      warn_cnt <= 0;
      ack_cnt  <= 0;
    elsif rising_edge(clk) then

      -- alert timers count down (later assignments below override this)
      if warn_cnt > 0 then warn_cnt <= warn_cnt - 1; end if;
      if ack_cnt  > 0 then ack_cnt  <= ack_cnt  - 1; end if;

      case state is

        when S_ENTRY =>
          if key_valid = '1' then
            if idx < 3 then
              if key /= code(idx) then bad  <= '1'; end if;
              if key /= MASTER_CODE(idx) then mbad <= '1'; end if;
              idx <= idx + 1;
            else
              idx  <= 0;
              bad  <= '0';
              mbad <= '0';
              if mbad = '0' and key = MASTER_CODE(3) then
                -- MASTER RESET: restore default password, clear counters
                code    <= DEFAULT_CODE;
                wrong   <= 0;
                ack_cnt <= ACK_TIME;
              elsif bad = '0' and key = code(3) then
                state <= S_UNLOCKED;
                wrong <= 0;
                timer <= 0;
              elsif wrong = 2 then
                state    <= S_LOCKOUT;
                wrong    <= 0;
                timer    <= 0;
                midx     <= 0;
                warn_cnt <= WARN_TIME;
              else
                wrong    <= wrong + 1;
                warn_cnt <= WARN_TIME;      -- wrong attempt alert
              end if;
            end if;
          end if;

        when S_UNLOCKED =>
          if change_req = '1' then
            state <= S_NEWCODE;
            idx   <= 0;
          elsif timer = UNLOCK_TIME - 1 then
            state <= S_ENTRY;
            timer <= 0;
          else
            timer <= timer + 1;
          end if;

        when S_NEWCODE =>
          if key_valid = '1' then
            code(idx) <= key;
            if idx = 3 then
              idx   <= 0;
              state <= S_ENTRY;
            else
              idx <= idx + 1;
            end if;
          end if;

        when S_LOCKOUT =>
          if key_valid = '1' and midx = 3 and key = MASTER_CODE(3) then
            -- MASTER RESET during lockout: end lockout, restore default password
            state   <= S_ENTRY;
            code    <= DEFAULT_CODE;
            wrong   <= 0;
            timer   <= 0;
            midx    <= 0;
            idx     <= 0;
            bad     <= '0';
            mbad    <= '0';
            ack_cnt <= ACK_TIME;
          else
            if key_valid = '1' then
              if midx < 3 and key = MASTER_CODE(midx) then
                midx <= midx + 1;
              elsif key = MASTER_CODE(0) then
                midx <= 1;
              else
                midx <= 0;
              end if;
            end if;
            if timer = LOCKOUT_TIME - 1 then
              state <= S_ENTRY;
              timer <= 0;
              midx  <= 0;
            else
              timer <= timer + 1;
            end if;
          end if;

      end case;
    end if;
  end process;

  unlock     <= '1' when state = S_UNLOCKED else '0';
  alarm      <= '1' when state = S_LOCKOUT  else '0';
  warn       <= '1' when warn_cnt > 0       else '0';
  master_led <= '1' when ack_cnt  > 0       else '0';
  wrong_cnt  <= std_logic_vector(to_unsigned(wrong, 2));

  -- 7-segment status: L = locked, O = open, A = alarm, P = new password
  with state select
    seg <= "0111000" when S_ENTRY,      -- L
           "0111111" when S_UNLOCKED,   -- O
           "1110111" when S_LOCKOUT,    -- A
           "1110011" when S_NEWCODE;    -- P

end architecture;
