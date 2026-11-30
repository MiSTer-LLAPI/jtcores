# Ajax control regressions

These fixtures exercise the selected Ajax Enhanced 2.1 / LLAPI 1.2 source.
They run functional simulations. They do not compile Quartus, execute a game
ROM, prove timing closure, or validate a physical MiSTer, BlisSTer or adapter.

## Run against the real generated interface

```sh
python3 run_ajax_regressions.py SOURCE --output RESULTS --quartus-definitions GENERATED/jtajax.qsf
python3 run_ajax_credits.py SOURCE CREDITS_RESULTS
```

The first command requires `cfgstr.hex` beside the generated QSF. It uses the
actual QSF macro assignments for compilation, verifies the Ajax three-action
interface, DURL ordering, vertical orientation, eight-byte ROM header, four
credit pages and original clock declarations. It rejects `JOIN_JOYSTICKS`,
`JTFRAME_CLK24`, `NOMAIN` and `JTFRAME_CRT480I`. The generated menu must contain
`P2-,LLAPI: BTN4 for Machine Gun;` exactly once, with no old BTN3 autofire help.
Run the same command against the separately generated LIGHTGUN interface to
exercise Sinden/status isolation; that interface test does not add a lightgun
to Ajax. All compiled source, fixture, QSF and menu bytes are hashed before
and after the run.

## Coverage

| Fixture | Exercised behavior |
| --- | --- |
| `ajax-controls-tb.sv` | Actual LLAPI mapper and serial wrapper at the synchronized input boundary. All three actions on both ports, directions, Start/Coin, BTN4-only Machine Gun autofire, separate rates and enable states, manual USB fallback, OSD/reset/reconnect/controller-change/mode-change guards, and all 64 status bits for Sinden isolation. BTN3 stays manual Super Weapon with Hold Off and On at every two-bit rate value. |
| `snac_turbo_tb.sv` | Actual generic SNAC helper and serial wrapper at the normalized reader boundary, for all six modes and all three actions. Start three times while an action is already held enables/disables only that action's turbo. Saved Hold/Slow/Fast, other manual actions, supported P2 ports, bounced/interrupted gestures, menu/coin, release and reset are checked. |
| `snac_wires_tb.sv` | Independent digital controllers drive USER pins; no internal reader or normalized pad signal is forced. Each available action is tested manually, with Start three times on/off and with saved Hold settings. Three actions are available in the Saturn, Mega Drive 3-button, DB15 and SNES models. PCE 2-button and NES provide two actions, and the absence of a third action is explicitly asserted. P2 is exercised on DB15, SNES and NES. Scan clocks are accelerated, so this is not electrical timing validation. |
| `ajax-cpu-inputs-tb.sv` | Actual serial wrapper, JTFRAME joystick merge/rotation/DURL, and unchanged `jtajax_main` cabinet decoder, registered data and CPU read mux. Only `jtkcpu` is replaced by a deterministic address requester. Tests cover three manual actions, BTN4 cadence, Start/Coin/Service, USB allocation, normalized SNAC programming, all three orientation settings, DIP banks and negative address selections. |
| `run_ajax_credits.py` | The previously reviewed credits and HPS fixtures run against the selected real board/HPS/LLAPI source: 1,024 credits/OSD combinations and four 128-bit status frames, including restored Off/On/Off/On and forced Immediate Repoll on both ports. |

## Cabinet scope and inherited behavior

The preserved Ajax game/main interface has only `joystick1[6:0]`. There is no
second game joystick input or `JOIN_JOYSTICKS` transformation. The tests verify
P2 actions independently at the wrapper and confirm that they do not leak
into the single game joystick register. Both players' Start and Coin inputs
do reach the real cabinet register. Passing these tests does **not** establish
independent P2 directions or actions inside the game.

| CPU address | Preserved source behavior |
| --- | --- |
| `0x0180` | Active-low Coin1/2, Service, Start1/2; idle byte `0x1f`. |
| `0x0181` | Active-low joystick1; Machine Gun, Missile and Super Weapon in bits 4, 5 and 6; idle byte `0x7f`. |
| `0x0182`, `0x0183` | First and second DIP bytes. |
| `0x01c0`–`0x01ff` | Third DIP nibble with upper nibble `0xf`. |
| `0x0100` | Not selected as cabinet I/O by the preserved Jotego main; returns `0xff`. This explicit negative test records an inherited gap, rather than claiming another joystick register. |

The CPU fixture also verifies lower cabinet aliases and wrong address/device
selections. There is no synthetic 68000 AS/DTACK or GAME-parameter fixture:
Ajax uses the actual `jtkcpu` address interface and its existing read mux.

DB15 retains its original Start + third-action menu chord. Holding one action
first and then tapping Start three times uses the reserved programming gesture.
Starting with Start, or pressing Start with the third action simultaneously,
opens the menu; a long reserved third-action chord also retains that behavior.
The tests distinguish these sequences explicitly.

Normalized helper coverage for three actions in six modes does not create a
physical third button on NES or two-button PCE pads. Super Weapon requires a
controller/interface that exposes the third action. The digital models do not
prove the firmware/profile mapping of an actual connected controller.

## Preserved shared fixtures

`creditos_pausa.py`, `creditos_select_tb.sv` and `status-select.hex` remain byte
identical to the accepted Pocket Gal lineage recorded in
`CREDITS_REFERENCE.json`. Their contents are shared regression cases, not Ajax
game emulation. The original Ajax game RTL is never rewritten by these runners.

Physical tests, fitted Quartus reports and timing acceptance remain separate
requirements before a candidate can be accepted for publication.
