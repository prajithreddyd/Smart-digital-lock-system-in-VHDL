library ieee;
use ieee.std_logic_1164.all;

entity tb_digital_lock is
end entity;

architecture sim of tb_digital_lock is
  constant T : time := 10 ns;

  signal clk        : std_logic := '0';
  signal rst        : std_logic := '1';
  signal key_valid  : std_logic := '0';
  signal key        : std_logic_vector(3 downto 0) := (others => '0');
  signal change_req : std_logic := '0';
  signal unlock     : std_logic;
  signal alarm      : std_logic;
  signal warn       : std_logic;
  signal master_led : std_logic;
  signal wrong_cnt  : std_logic_vector(1 downto 0);
  signal seg        : std_logic_vector(6 downto 0);
  signal done       : boolean := false;

  procedure press (signal k : out std_logic_vector(3 downto 0);
                   signal v : out std_logic;
                   digit    : in  std_logic_vector(3 downto 0)) is
  begin
    k <= digit;
    v <= '1';
    wait until rising_edge(clk);
    v <= '0';
    wait until rising_edge(clk);
  end procedure;
begin

  clk_gen : process
  begin
    while not done loop
      clk <= '0';
      wait for T/2;
      clk <= '1';
      wait for T/2;
    end loop;
    wait;
  end process;

  dut : entity work.digital_lock
    generic map (UNLOCK_TIME => 20, LOCKOUT_TIME => 30)
    port map (clk => clk, rst => rst, key_valid => key_valid, key => key,
              change_req => change_req, unlock => unlock, alarm => alarm,
              warn => warn, master_led => master_led,
              wrong_cnt => wrong_cnt, seg => seg);

  stim : process
  begin
    rst <= '1';
    wait for 3*T;
    rst <= '0';
    wait until rising_edge(clk);

    -- TEST 1: default code 1234 unlocks, display shows O
    report "TEST 1: default code 1234";
    assert seg = "0111000" report "FAIL: display should show L" severity error;
    press(key, key_valid, x"1");
    press(key, key_valid, x"2");
    press(key, key_valid, x"3");
    press(key, key_valid, x"4");
    wait for 2*T;
    assert unlock = '1' report "FAIL: door should be unlocked" severity error;
    assert seg = "0111111" report "FAIL: display should show O" severity error;

    -- TEST 2: change password to 5678 while unlocked
    report "TEST 2: change password to 5678";
    change_req <= '1';
    wait until rising_edge(clk);
    change_req <= '0';
    wait until rising_edge(clk);
    assert seg = "1110011" report "FAIL: display should show P" severity error;
    press(key, key_valid, x"5");
    press(key, key_valid, x"6");
    press(key, key_valid, x"7");
    press(key, key_valid, x"8");
    wait for 2*T;
    assert unlock = '0' report "FAIL: door should lock after change" severity error;

    -- TEST 3: old code 1234 must now be rejected
    report "TEST 3: old code rejected";
    press(key, key_valid, x"1");
    press(key, key_valid, x"2");
    press(key, key_valid, x"3");
    press(key, key_valid, x"4");
    wait for 2*T;
    assert unlock = '0' report "FAIL: old code still works" severity error;
    assert wrong_cnt = "01" report "FAIL: wrong count should be 1" severity error;

    -- TEST 4: new code 5678 unlocks
    report "TEST 4: new code 5678";
    press(key, key_valid, x"5");
    press(key, key_valid, x"6");
    press(key, key_valid, x"7");
    press(key, key_valid, x"8");
    wait for 2*T;
    assert unlock = '1' report "FAIL: new code should unlock" severity error;
    wait for 25*T;
    assert unlock = '0' report "FAIL: door should have re-locked" severity error;

    -- TEST 5: three wrong attempts -> alarm, display A
    report "TEST 5: lockout";
    for n in 1 to 3 loop
      press(key, key_valid, x"5");
      press(key, key_valid, x"6");
      press(key, key_valid, x"9");   -- wrong 3rd digit
      press(key, key_valid, x"8");
      wait for 2*T;
      if n < 3 then
        assert alarm = '0' report "FAIL: alarm too early" severity error;
      end if;
    end loop;
    assert alarm = '1' report "FAIL: alarm should be ON" severity error;
    assert seg = "1110111" report "FAIL: display should show A" severity error;

    -- TEST 6: correct code ignored during lockout
    report "TEST 6: keypad blocked";
    press(key, key_valid, x"5");
    press(key, key_valid, x"6");
    press(key, key_valid, x"7");
    press(key, key_valid, x"8");
    assert unlock = '0' report "FAIL: unlocked during lockout" severity error;

    -- TEST 7: after lockout the new code works
    wait for 40*T;
    assert alarm = '0' report "FAIL: lockout should have ended" severity error;
    report "TEST 7: new code after lockout";
    press(key, key_valid, x"5");
    press(key, key_valid, x"6");
    press(key, key_valid, x"7");
    press(key, key_valid, x"8");
    wait for 2*T;
    assert unlock = '1' report "FAIL: door should be unlocked" severity error;

    -- TEST 8: wrong attempt alert (warn pulses, then clears)
    wait for 25*T;                       -- let the door re-lock
    report "TEST 8: wrong attempt alert";
    press(key, key_valid, x"5");
    press(key, key_valid, x"6");
    press(key, key_valid, x"9");
    press(key, key_valid, x"8");
    assert warn = '1' report "FAIL: warn should be ON" severity error;
    assert wrong_cnt = "01" report "FAIL: wrong count should be 1" severity error;
    wait for 12*T;
    assert warn = '0' report "FAIL: warn should clear" severity error;

    -- TEST 9: master reset 9-0-0-9 in normal mode restores 1234
    report "TEST 9: master reset (normal mode)";
    press(key, key_valid, x"9");
    press(key, key_valid, x"0");
    press(key, key_valid, x"0");
    press(key, key_valid, x"9");
    assert master_led = '1' report "FAIL: master LED should be ON" severity error;
    assert wrong_cnt = "00" report "FAIL: wrong count should clear" severity error;
    wait for 12*T;
    assert master_led = '0' report "FAIL: master LED should clear" severity error;
    press(key, key_valid, x"1");
    press(key, key_valid, x"2");
    press(key, key_valid, x"3");
    press(key, key_valid, x"4");
    wait for 2*T;
    assert unlock = '1' report "FAIL: default code 1234 should work" severity error;
    wait for 25*T;

    -- TEST 10: master reset during lockout ends the alarm
    report "TEST 10: master reset during lockout";
    for n in 1 to 3 loop
      press(key, key_valid, x"1");
      press(key, key_valid, x"2");
      press(key, key_valid, x"9");
      press(key, key_valid, x"4");
      wait for 2*T;
    end loop;
    assert alarm = '1' report "FAIL: alarm should be ON" severity error;
    press(key, key_valid, x"9");
    press(key, key_valid, x"0");
    press(key, key_valid, x"0");
    press(key, key_valid, x"9");
    assert alarm = '0' report "FAIL: master reset should end lockout" severity error;
    wait for 2*T;
    press(key, key_valid, x"1");
    press(key, key_valid, x"2");
    press(key, key_valid, x"3");
    press(key, key_valid, x"4");
    wait for 2*T;
    assert unlock = '1' report "FAIL: door should open after master reset" severity error;

    report "ALL TESTS FINISHED" severity note;
    wait for 30*T;
    done <= true;
    wait;
  end process;

end architecture;
