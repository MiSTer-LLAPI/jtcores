# Pocket Gal — Enhanced 2.1 / LLAPI 1.2

This candidate completes the existing Pocket Gal preparation while preserving its seven launchers, two manual actions and established public RBF filename. It is prepared for `test-pktgal-llapi12`; its queue identity is `pktgal-llapi12`. A new accepted FPGA build is required before publication. Physical MiSTer/controller testing remains pending.

## Exact source history

The accepted Enhanced 2.0 / LLAPI 1.0.0 integration is [41902ab79867d00a88ccf056be10b815e60b1316](https://github.com/MiSTer-LLAPI/jtcores/commit/41902ab79867d00a88ccf056be10b815e60b1316), [run 45268039501](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/45268039501), seed 1. Its published RBF has SHA256 `261304e5071a219588c922a9ae7ffe9ba1f377ac192df5f755c386eb6f3d15a3`, 2,955,028 bytes. The historical timing summary reports setup +0.565 ns, hold +0.180 ns, recovery +3.260 ns, removal +0.837 ns and minimum pulse width +0.694 ns. Its original reports archive contains the JSON summary, seed, toolchain version and wrapper log; it does not retain the raw STA. Those results belong only to that accepted source.

The existing [prepared Enhanced 2.1 commit 1540c97b4d893781054a7953fa481fe2bd8e10aa](https://github.com/MiSTer-LLAPI/jtcores/commit/1540c97b4d893781054a7953fa481fe2bd8e10aa) adds SNAC Start×3, menu 2.1 and selectable pause credits. Its displayed driver was still 1.0.0 and no run existed for that prepared branch at review. This candidate is based on that exact commit.

The workflow checks out upstream `ea0ef4e973a0010cc697090196251c4962846814` and applies three pinned patches in order:

1. `enhanced.patch` reconstructs the accepted 2.0 source.
2. `enhanced-2.1.patch` reconstructs the existing 2.1 preparation.
3. `llapi-1.2.patch` updates the protocol, reviewed SNAC helper/interface, version/help text and conditional Sinden selector.

`PROVENANCE.json` binds the clean, accepted, prepared and final source hashes, all three patch hashes and existing public MRA bytes. `SOURCE-SHA256SUMS` covers the seventeen integration files. The first two patches and all MRA sources remain unchanged. Original game logic, ROM assembly, clocks, SDRAM, audio, HPS implementation and SDC constraints remain at the pinned source. The final patch changes six files relative to the existing 2.1 preparation.

## Protocol and interface compatibility

The new protocol is byte-identical to the accepted System 16B LLAPI 1.2 implementation: SHA256 `e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a`. Its difference from the accepted 1944 driver is limited to comments. The upgrade makes three functional changes to the old 1.0.0 implementation:

- A low DATA sample resets the receive-start high-sample counter, so only a consecutive high run completes the start condition.
- Rejecting an invalid command with E1 preserves the available command slot and leaves the bus idle.
- Premature replies during payload transmission are detected for supported payload commands as well as raw commands, producing one E2 completion.

The actual driver is exercised by eight command cases and a DATA-glitch regression. The old accepted driver is retained in local review evidence for negative controls: it fails the DATA, E1 and both supported-command E2 cases. A displayed version string alone is not treated as an upgrade.

The Pocket Gal LLAPI mapper remains byte-identical to its accepted version and to the accepted 1944 mapper: SHA256 `90d86d4fb9a81f4a60cb2167e91f5c95e2c5754780a2537bb936b5bdf97ca363`. No four/six-action native-Hold policy is added.

The SNAC helper matches the accepted System 16B/1944 helper, SHA256 `c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1`. Its extended action inputs are active high and explicitly tied to zero for this two-action core. The resulting serial wrapper is byte-identical to the accepted 1944 wrapper. The existing Pocket Gal CRT480I status-module interface is preserved; only the Enhanced lightgun border selector changes from bit8 to bit31, avoiding overlap with P1 Autofire. The non-Enhanced selector remains bit8.

## Controls and menu

| Path | Preserved behavior |
|---|---|
| LLAPI P1/P2 | Shot and Trick remain manual. With that player's Hold enabled, spare BTN4 or the existing BTN3 alias pulses Shot. Each player's Normal/Slow/Fast cadence remains independent at 6/12/4 frames. Off is the first/default choice. |
| SNAC | Hold one game action before three distinct Start taps to toggle that action's turbo. Shot and Trick can be programmed independently. The accepted fixed four-frame cadence is preserved. |
| Two-player serial modes | DB15, SNES and NES retain independent P1/P2 actions and Start×3 programming. |
| One-player serial modes | Saturn, DB9 and PCE retain the existing USB route for the other game input. |
| Cabinet controls | Start alone, Start first and simultaneous Start+action remain available. An action held before Start reserves the recognized turbo gesture. Coin and OSD chords remain intact. |
| Release and transitions | Release stops the action. Reset/mode changes clear SNAC programming; OSD inhibits output while preserving selection. LLAPI Hold requires release before rearming after reset, OSD, disconnection/type or mode changes. |

Pocket Gal has no CPU/Start-for-slow option. “Slow” here refers solely to the autofire cadence. No CPU speed option is added.

The actual JTFRAME-generated menu must show Enhanced Core 2.1, LLAPI Driver 1.2, Immediate Repoll On and selectable pause credits with Off first. Only two player Hold/Speed options are present. Existing original/Jotego/Data East/LLAPI credits are retained, with the LLAPI version updated to 1.2.

Local generation uses 1,216 of 2,048 bytes for the actual game menu and 1,420 bytes for the extra lightgun+CRT480I interface fixture.

Pocket Gal has no lightgun gameplay. A separate generated lightgun+CRT480I configuration tests the shared status interface and Sinden/Autofire separation; it does not claim physical lightgun support for the game.

## Launchers and public layout

The seven source sets are `pcktgal`, `pcktgalb`, `pcktgalba`, `pcktgal2`, `pcktgal2j`, `spool3` and `spool3i`. Their four-byte headers, ROM/DIP definitions, two-player metadata, Shot/Trick labels and notices are unchanged. No game ROMs are decoded or distributed.

The public filename remains **jtpktgal_llapi20.rbf**. Its legacy suffix is independent of the current menu/driver versions. Replacing each source MRA's `jtpktgal` RBF tag with this established stem reproduces the existing published launcher bytes exactly. `check.py mras` verifies both the original manifest and all seven public hashes.

The reviewed public source is `.github/Enhanced-Jotego-2.0.zip` in `LLAPI_folder_MiSTer/develop`; no Pocket Gal override existed at review. Main `5b84bea40e26cd3b7ebe03879b5ee008211385f2` and immutable index base `0539e30a5dfd1c6db0ca6dc00d9dd9b7408894eb` contained the accepted RBF and all seven launchers. Publication must preserve this layout through the existing generator and verify the regenerated catalog/index.

The candidate artifact contains seven MRAs, `_Arcade/cores/jtpktgal_llapi20.rbf`, a SHA-bound `build-info.json` and a complete `SHA256SUMS`. The build metadata records the integration SHA, accepted seed, timing JSON and hardware-pending status.

## Validation and limits

On a clean checkout of the exact upstream base:

```sh
python3 /path/to/support/check.py apply /path/to/upstream
python3 /path/to/support/validate.py /path/to/upstream /path/to/validation-output
```

The validator builds the real JTFRAME generator, generates the actual menu/Quartus macros/credits and tests the real mapper, serial wrapper, protocol and SNAC readers. Coverage includes both players and all three Hold rates, manual Shot/Trick, Off, USB fallback, release/OSD/reset/reconnection, all six SNAC modes, saved Hold/Speed settings with Start×3, button/Start order, pin-driven digital reader simulations, credits Off/On and 128-bit HPS restore, fixed repoll on both ports, real Pocket Gal video cadence, all eight command cases and consecutive DATA samples. The nine timing-parser cases reject missing/negative/nonfinite/invalid values and preserve duplicate minima. Five synthetic build-control cases check seed retention and rejection of missing STA/logs, nonfinite timing and compiler errors; they never run Quartus.

The inherited short Controller Guide fixture uses a 16-byte configuration string while the HPS byte counter has a 64-byte minimum. Icarus reports truncation of that fixture's unused high address bit. The production generated string has a 2048-byte capacity with matching address widths and is separately validated. This does not establish electrical controller behavior or physical unplug detection on adapters without a presence signal.

The SDCs remain unchanged. The new build's actual raw STA and constraint coverage must be reviewed before publication. Neither the old timing summary nor successful digital simulations establish complete timing closure or a physical hardware pass for the new source.

## Build and automation contract

The workflow is dispatch-only, guarded to `MiSTer-LLAPI/jtcores` and `refs/heads/test-pktgal-llapi12`, with the common `jotego-llapi-quartus` lock and cancellation disabled. The 90-minute timeout, seeds1–3 and pinned Quartus 20.1.1 Build720 Lite image are retained. The default branch must contain the identical workflow before dispatching the reviewed candidate SHA.

Before each seed, the build removes stale STA and log outputs. It retains that seed's original STA, compilation log, wrapper log and timing result. Acceptance requires compilation plus all five complete finite nonnegative timing categories. Only a complete finite negative result can proceed to the next reviewed seed; source/tool errors and missing or malformed reports stop immediately. An accepted result writes `accepted-seed.txt`, canonical `jtpktgal.sta.rpt`, `jtpktgal.log` and `timing-acceptance.json`, equal to their accepted-seed copies. A negative-only `jtpktgal.timing.rpt` stays with the failed seed and is never required as positive evidence.

The required review steps are:

1. `Validate preserved MRAs and simulate Pocket Gal controls and LLAPI 1.2`
2. `Compile Pocket Gal and require all five timing categories to pass`
3. `Verify generated menu and package all seven Pocket Gal variants`

Artifacts are `Pocket-Gal-Enhanced-2.1-LLAPI-1.2` and `Pocket-Gal-Enhanced-2.1-LLAPI-1.2-reports`. The MRA manifest is `.github/pktgal-enhanced2/MRA-SHA256SUMS`, count7; source RBF tag `jtpktgal`, packaged/public stem `jtpktgal_llapi20`. These preparation files do not install a queue entry, dispatch CI or publish a binary.
