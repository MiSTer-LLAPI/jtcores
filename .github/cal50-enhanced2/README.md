# Caliber 50 — Enhanced 2.1 / LLAPI 1.2

This candidate continues the accepted Caliber 50 integration while preserving its launcher, rotary controls and public RBF filename. The candidate branch is `test-cal50-llapi12`; the queue identity is `cal50-llapi12`. A new accepted Quartus build and a separate publication review are required. Physical MiSTer/controller validation remains pending.

## Pinned source and protocol

The accepted Enhanced 2.0 / LLAPI 1.0.0 integration is [959f81c60e3d60f43186ee94fb95d12c5f956306](https://github.com/MiSTer-LLAPI/jtcores/commit/959f81c60e3d60f43186ee94fb95d12c5f956306), [run 45305717693](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/45305717693), seed 1. Its published RBF is 3,418,028 bytes, SHA256 `4183ed41da3a3eb816a13a1f86dd2f1476061f8984296342d51a25df46307ce6`. The historical JSON reports setup +0.552 ns, hold +0.249 ns, recovery +4.370 ns, removal +0.864 ns and minimum pulse width +0.694 ns. The original accepted raw STA was not retained. Those results belong only to the old source and cannot accept this migration.

The workflow checks out upstream `ea0ef4e973a0010cc697090196251c4962846814`, preserves the approved `crasm` HTTPS configuration and initializes the same `fx68k` and `crasm` dependencies. It applies two pinned patches:

1. The unchanged `enhanced.patch` reconstructs the accepted Cal50 2.0 source.
2. `llapi-1.2.patch` adds the reviewed 2.1 SNAC programming/arbitration, driver 1.2, menu/credits and shared status/board fixes.

`PROVENANCE.json` binds the clean upstream, accepted and candidate hashes, both patches and public MRA bytes. `ACCEPTED-SOURCE-SHA256SUMS` records the old effective files; `SOURCE-SHA256SUMS` protects all seventeen candidate integration files. The incremental patch changes eight files. The Cal50 mapper, rotary module, serial readers, original game/CPU/ROM assembly, SDRAM, clocks, audio and SDC constraints remain unchanged.

The protocol is the accepted LLAPI 1.2 implementation, SHA256 `e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a`. Compared with the old 1.0.0 driver, a low DATA sample resets the receive-start high-run counter, E1 rejection preserves the available command slot, and premature replies during supported payload commands receive the same single E2 completion as raw commands. The actual driver is tested through eight command cases and a consecutive-DATA regression. The version label is checked separately from those functional changes.

The Cal50 mapper remains `91545f68c0da6cdb3090c5c72c083633debf7f030f3e5691ae32a9a11ec2f05d`. The shared SNAC helper is the previously accepted implementation `c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1`; the Cal50 wrapper instantiates it for the two programmable actions and preserves the distinct rotary paths. No CPS1 native-Hold policy or placement-seed exception is imported.

## Controls

| Interface | Contract |
|---|---|
| Manual game controls | Shoot, Grenade, Turn Right and Turn Left retain the existing mappings. Both action buttons are manual by default. |
| LLAPI P1/P2 | Hold is opt-in per player. The auxiliary raw BTN4 requests autofire for Shoot only; Grenade and rotary controls remain independent. Normal/Slow/Fast rates retain the 6/12/4-frame cadence. |
| SNAC programming | Hold Shoot or Grenade before three distinct Start taps to toggle that action's turbo. Each action/player is independent. Repeat the gesture to return it to manual. |
| Rotary exclusion | Game buttons B3/B4 remain rotation. They are different from the raw LLAPI BTN4 auxiliary input. Direction, coin and rotary chords cannot program SNAC turbo. |
| Compact pads | The original Start tap/hold rotary modifier remains active; programming arbitration must preserve both press orders and both rotation directions. |
| Cabinet and fallback | Start/Coin/OSD, saved settings, one/two-player routes and existing USB allocation remain covered by the tests. |
| Release and transitions | Reset/mode changes clear SNAC programming; OSD inhibits output. LLAPI held inputs must release before rearming after the reviewed inhibition/reconnection transitions. |

The existing DB15 controller guide keeps C/D for rotation and E for its auxiliary autofire input. The guide and direct-reader tests are retained. The manual rotation mappings are not inferred from another core's number of actions.

The generated menu shows Enhanced Core 2.1, LLAPI Driver 1.2, fixed Immediate Repoll On, pause credits with Off first, and only the two player Hold/Speed settings. Original Jotego credits are retained and the LLAPI integration credits identify version 1.2. No CPU slow option is added; the Speed setting is the autofire cadence.

The actual menu occupies 1,468 of 2,048 bytes. The separate LIGHTGUN+CRT480I interface fixture occupies 1,672 bytes. Caliber 50 does not acquire lightgun gameplay: that variant checks the shared status interface, the preserved CRT port/offset contract and Sinden bit31 separation from P1 Autofire bit8. The non-Enhanced Sinden bit8 rule remains unchanged.

## Launcher and package

There is exactly one source MRA, setname `calibr50`, with the original sixteen-byte header, ROM/DIP definitions, player metadata, notices and manual controls. The public filename remains **jtcal50_llapi20.rbf**; the suffix preserves the existing distribution path independently of the new menu/driver versions.

Replacing only `<rbf>jtcal50</rbf>` with the public stem reproduces `Caliber 50 (Ver. 1.01).mra` exactly: 4,295 bytes, SHA256 `c1677ab7fd4f3996dd9a5304c640893f45491b73de2693d976fd71a3c4d15744`. `check.py mras` verifies source and public hashes. No game ROMs are decoded or packaged.

The candidate artifact contains the MRA, `_Arcade/cores/jtcal50_llapi20.rbf`, a source/seed/timing-bound `build-info.json`, and `SHA256SUMS` covering all three payload files. Packaging requires the original accepted STA, log and JSON copies to agree before producing any candidate.

## Validation

On a clean checkout of the exact upstream base:

```sh
python3 /path/to/support/check.py apply /path/to/upstream
python3 /path/to/support/validate.py /path/to/upstream /path/to/validation-output
```

The validator builds the real JTFRAME generator and derives the menu, credits and Quartus macros from Cal50. Both normal and LIGHTGUN+CRT480I configurations drive the functional regressions through their actual QSF definitions. A separate status bench checks all 64 input bits with CRT on/off and uses case-inequality comparisons to catch unknown outputs. The inherited mapping, pin-driven readers, compact rotary modifier and controller-guide tests remain in `simulate.sh`.

The focused tests additionally cover Cal50 rotary/LLAPI mapping and the integrated serial/turbo path. They exercise the real modules, including saved Off/Hold/rate settings, manual actions, Start×3, rotary exclusions, Start order, release/inhibition and USB fallback. The common protocol suite exercises the actual new driver. The nine timing-parser cases reject missing, negative, nonfinite and invalid values; five synthetic build-control cases verify per-seed retention and immediate rejection of missing STA/logs and tool errors. Synthetic tests never invoke Quartus and are not presented as FPGA timing results.

The credits/HPS cases are byte-identical to the accepted Pocket Gal fixtures. The runner extracts the actual Cal50 board credits logic and uses the real HPS receiver, mapper and protocol source. It checks 1,024 pause/OSD/credits combinations, four 128-bit HPS status restores (Off/On/Off/On) and forced Immediate Repoll on both ports. This explicit define matrix is separate from the QSF-driven rotary/status cases; it does not claim to elaborate the entire board.

The complete local preflight passed on a clean replay of the pinned upstream and both patches. Each generated configuration passed 89 rotary, 16 mapper and 1,889 integrated-control checks, plus 128 status-field cases. The four inherited suites, eight command cases, DATA regression, credits/HPS cases and all parser/build-control cases also passed. The seventeen protected source hashes were unchanged by validation. These are functional and build-control results; no new RBF or Quartus timing result was produced locally.

After Quartus, `validate.py --post-build --generated-project ...` checks the **actual compiled project's** menu/QSF and repeats the focused control/status regressions with those definitions before packaging. It does not replace the pre-build protocol or direct-reader checks.

## Build and queue contract

The workflow is dispatch-only, guarded to `MiSTer-LLAPI/jtcores` and `refs/heads/test-cal50-llapi12`, with concurrency `jotego-llapi-quartus` and cancellation disabled. It retains the 90-minute timeout, seeds 1–3 and the pinned Quartus 20.1.1 Build 720 Lite image. The source and default branch must carry the identical reviewed workflow before the controller dispatches it.

Every seed starts with stale output removal and retains its own wrapper log, compilation log, raw STA and timing JSON. Both compilation and all five finite nonnegative timing categories must pass. Only a complete finite timing failure may proceed to the next reviewed seed. Missing/malformed reports and tool/source errors stop the build. Successful acceptance promotes `jtcal50.sta.rpt`, `jtcal50.log`, `timing-acceptance.json` and `accepted-seed.txt`; the canonical reports must equal their accepted-seed copies. A negative-only `jtcal50.timing.rpt` stays with the failed seed and is not required as positive evidence.

Required queue steps:

1. `Restore the accepted source and apply the reviewed LLAPI 1.2 changes`
2. `Validate preserved MRA and simulate Caliber 50 rotary controls and LLAPI 1.2`
3. `Compile Caliber 50 and require all five timing categories to pass`
4. `Verify generated menu and package the preserved Caliber 50 launcher`

Artifacts are `Caliber-50-Enhanced-2.1-LLAPI-1.2` and `Caliber-50-Enhanced-2.1-LLAPI-1.2-reports`. Preflight and post-build validation logs are retained alongside the timing reports under distinct names. The queue manifest is `.github/cal50-enhanced2/MRA-SHA256SUMS`, count 1; source RBF tag `jtcal50`, packaged/public stem `jtcal50_llapi20`.

These source files do not install or activate a queue entry, dispatch a build or publish a binary. New raw STA/constraint coverage must be reviewed before publication, including any inherited clock/I/O/CDC limitations. Digital tests and nonnegative constrained margins do not establish complete external timing coverage or a physical hardware pass.
