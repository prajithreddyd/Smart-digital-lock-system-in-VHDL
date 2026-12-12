# Smart Digital Lock System (VHDL)

A keypad-based digital door lock written in VHDL as a finite state machine (FSM). It is simulated entirely online on [EDA Playground](https://www.edaplayground.com/), so no software installation is needed.

## Features

- 4-digit passcode (default **1-2-3-4**)
- Wrong-attempt counter with a short **alert** (`warn`) after every wrong entry
- **Alarm and keypad lockout** after 3 wrong attempts
- **Auto re-lock** after a timeout
- **Change password** (only allowed while the door is unlocked)
- **7-segment status display**: `L` locked, `O` open, `A` alarm, `P` new password
- **Master reset code** (default **9-0-0-9**) that restores the default password and ends a lockout

## Files

| File | Description |
|---|---|
| `digital_lock.vhd` | Design: the lock FSM |
| `tb_digital_lock.vhd` | Self-checking testbench (10 tests, uses `assert`) |

## FSM

```
                 correct code
   +----------+ ---------------> +------------+
   | S_ENTRY  |                  | S_UNLOCKED |--- timeout ---> S_ENTRY
   |  (L)     | <--------------- |    (O)     |
   +----------+   new code done  +------------+
     |   ^   ^                         |
     |   |   |                         | change_req
     |   |   +---- S_NEWCODE (P) <-----+
     |   |
     |   +-- lockout timeout / master code --+
     | 3 wrong attempts                      |
     +--------------> S_LOCKOUT (A) --------+
```

## Ports

| Port | Dir | Description |
|---|---|---|
| `clk` | in | Clock |
| `rst` | in | Hardware reset (active high), restores the default password |
| `key_valid` | in | One-clock pulse when a key is pressed |
| `key[3:0]` | in | Digit 0-9 in BCD |
| `change_req` | in | One-clock pulse to start a password change |
| `unlock` | out | `1` = door open |
| `alarm` | out | `1` = locked out (buzzer) |
| `warn` | out | `1` for `WARN_TIME` cycles after a wrong attempt |
| `master_led` | out | `1` for `ACK_TIME` cycles after a master reset |
| `wrong_cnt[1:0]` | out | Wrong attempts so far |
| `seg[6:0]` | out | 7-segment output, order `g f e d c b a` |

### Generics

| Generic | Default | Meaning |
|---|---|---|
| `UNLOCK_TIME` | 20 | Clock cycles the door stays open |
| `LOCKOUT_TIME` | 30 | Clock cycles the keypad stays blocked |
| `WARN_TIME` | 8 | Clock cycles the wrong-attempt alert stays on |
| `ACK_TIME` | 8 | Clock cycles the master-reset LED stays on |

The defaults are short so the waveform is easy to read. For real hardware, compute them from your clock frequency.

## How to simulate online (EDA Playground)

1. Open https://www.edaplayground.com/ and log in (free).
2. Set *Testbench + Design* to **VHDL**.
3. Choose the simulator **GHDL** (or Aldec Riviera-PRO if your account has it).
4. Paste `tb_digital_lock.vhd` into the testbench pane and `digital_lock.vhd` into the design pane.
5. Enter **`tb_digital_lock`** in the **Top entity** box.
6. Tick **Open EPWave after run** and click **Run**.

The console should print `TEST 1` to `TEST 10` and `ALL TESTS FINISHED`, with no `FAIL` lines. In EPWave, add `unlock`, `alarm`, `warn`, `master_led`, `wrong_cnt`, `seg` and `state` to see the behaviour.

> The testbench ends by stopping its own clock, so it works with VHDL-93 and VHDL-2008.

## Run locally with GHDL (optional)

```bash
ghdl -a digital_lock.vhd tb_digital_lock.vhd
ghdl -e tb_digital_lock
ghdl -r tb_digital_lock --vcd=wave.vcd
gtkwave wave.vcd
```

## Testbench coverage

| Test | What it checks |
|---|---|
| 1 | Default code 1234 unlocks, display shows `O` |
| 2 | Password change to 5678 while unlocked, display shows `P` |
| 3 | Old code 1234 is rejected |
| 4 | New code 5678 unlocks, and the door auto re-locks |
| 5 | Three wrong attempts trigger the alarm, display shows `A` |
| 6 | Keypad is blocked during lockout |
| 7 | New code works again after lockout |
| 8 | Wrong-attempt alert (`warn`) turns on, then clears |
| 9 | Master reset in normal mode restores 1234 |
| 10 | Master reset during lockout ends the alarm |

## Simulation result

Add your EPWave screenshot here:

```
<img width="735" height="355" alt="Screenshot 2026-12-13 010638" src="https://github.com/user-attachments/assets/770670a5-6160-4fdc-9478-01336c6dec73" />
<img width="1897" height="847" alt="Screenshot 2026-12-13 010456" src="https://github.com/user-attachments/assets/b04b2d5b-5609-4c13-94a7-a7f433102551" />

```

```mermaid
flowchart LR
    subgraph IN[Inputs]
        K[key 3:0]
        KV[key_valid]
        CR[change_req]
        CLK[clk]
        RST[rst]
    end

    subgraph CORE[digital_lock]
        FSM[FSM<br/>S_ENTRY / S_UNLOCKED<br/>S_LOCKOUT / S_NEWCODE]
        CODE[Password register<br/>4 x 4 bit]
        CMP[Digit comparator<br/>user code + master code]
        CNT[Wrong-attempt counter]
        TMR[Timers<br/>unlock / lockout / alert]
        DEC[7-segment decoder]
    end

    subgraph OUT[Outputs]
        U[unlock]
        A[alarm]
        W[warn]
        M[master_led]
        WC[wrong_cnt 1:0]
        S[seg 6:0]
    end

    K --> CMP
    KV --> FSM
    CR --> FSM
    CLK --> FSM
    RST --> FSM
    CMP --> FSM
    CODE <--> CMP
    FSM <--> CODE
    FSM <--> CNT
    FSM <--> TMR
    FSM --> DEC
    FSM --> U
    FSM --> A
    TMR --> W
    TMR --> M
    CNT --> WC
    DEC --> S
```

## Notes

- A hardware `rst` or a master reset always restores the password to **1234**.
- If a user sets their own password to 9009, the master code takes priority.
- The password is stored in a register, so it is not kept after power-off unless you add non-volatile memory.

## Possible improvements

- Keypad debouncing and a key scanner
- Non-volatile password storage
- Per-user codes and an access log
- Synthesis and implementation on an FPGA board (for example Basys 3 or Nexys A7)

## License

Add a license of your choice (for example MIT).
