# Bionic Commando control regressions

Run `run_biocom_regressions.py SOURCE --output DIR --quartus-definitions QSF`
against a prepared, hash-checked source tree and the QSF produced by its real
`jtframe cfgstr biocom -t mister --nodbg -o quartus` command. The runner does not
patch source or invent a substitute set of production macros. It requires two
actions, the Bionic core name, the original `JTFRAME_CLK24`, and the Enhanced
LLAPI definitions. It rejects `JOIN_JOYSTICKS`, `NOMAIN`, and `JTFRAME_CRT480I`.
The pipeline repeats the cases with a separately generated LIGHTGUN interface
to check that the shared Sinden border remains isolated from autofire bits.

## Cases and boundaries

| Case | Real logic exercised | Test boundary and limitations |
| --- | --- | --- |
| `controls` | LLAPI mapper, serial wrapper, status decoder | Inputs are supplied at the synchronized LLAPI boundary. Checks independent P1/P2 Shoot cadence, manual Arm, spare BTN4 and legacy BTN3, Start/Coin, USB allocation, OSD/reset/disconnect/type/mode release, and all 64 status positions for Sinden separation. |
| `snac-saved` | Serial wrapper and per-action SNAC turbo in all six modes | Inputs are supplied at the synchronized controller-reader boundary. Checks saved LLAPI Hold/rates, Start ×3 programming, release/bounce/reset/mode changes, Start-first and simultaneous manual actions, and P2 where supported. |
| `snac-wires` | Real controller readers, serial wrapper and turbo | Independent digital controller models drive external USER signals without forcing internal state. Exercises six modes, P2 on DB15/SNES/NES, manual action and turbo programming. Scan constants are shortened for simulation. These are digital pin simulations, not measurements on a physical adapter. |
| `cpu-inputs` | Serial wrapper, JTFRAME joystick path, unchanged `jtbiocom_main` with `GAME=0`, cabinet register, read mux, DTACK helper, and shared CPU/MCU address mux | Only `fx68k` is replaced with a deterministic data-read requester. No game ROM, real CPU instruction stream, full MCU emulation or physical board is executed. |

The CPU case exhausts 16 × 16 combinations of two manual and two spare LLAPI
bits across both sockets. It also checks directions, individual Coin inputs,
historical cross-socket Start conventions, Saturn Start/Coin, manual USB with
saved Hold, and both Shoot and Arm turbo programming through all six SNAC modes.
Each CPU transfer uses actual address and data strobes and waits for the real
DTACK helper. No internal game decoder or cabinet register is forced.

## Cabinet ABI checked independently

The active-low 16-bit cabinet word is read at byte address `0x0E4000`.

| Control | P1 asserted mask | P2 asserted mask |
| --- | --- | --- |
| Directions, normalized bits 0–3 | `0x0100`, `0x0200`, `0x0400`, `0x0800` | `0x0004`, `0x0008`, `0x0010`, `0x0020` |
| Shoot | `0x0080` | `0x0002` |
| Arm | `0x0040` | `0x0001` |
| Start | `0x2000` | `0x1000` |
| Coin | `0x8000` | `0x4000` |

`0x0E4002` must return DIP B in the upper byte and DIP A in the lower byte.
The fixture uses distinct DIP values to detect a swapped byte. The GAME=0
cabinet word has no service bit; toggling that input must not change it.
Negative checks cover an address with the same low bits in ROM space and an
inactive address strobe. Four further checks exercise the real MCU/DMA address
selection and low-byte readout, including DIP selection and CPU-address
isolation. This covers the input address mux, not a complete DMA transaction.

## Credits and HPS restore

Run `run_biocom_credits.py SOURCE OUTPUT`. The three fixtures recorded in
`CREDITS_REFERENCE.json` are preserved byte for byte from the accepted shared
test lineage. They exercise the selected real JTFRAME board/HPS/LLAPI files:
1,024 credits/OSD combinations and four 128-bit HPS restore frames, with
Off/On/Off/On transitions and forced Immediate Repoll on both ports.

All runners record source hashes and verify that input files remain unchanged.
Passing these cases supports a functional simulation result. Publication still
requires the actual Actions build, accepted timing reports and artifact
provenance. Controller compatibility on a MiSTer/BlisSTer remains a separate
hardware test.
