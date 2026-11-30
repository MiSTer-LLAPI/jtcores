# 1944 Enhanced 2.1 / LLAPI 1.2

This candidate continues the accepted 1944 Enhanced 2.0 / LLAPI 1.2 build without replacing its protocol driver or game implementation. It adds the accepted Enhanced 2.1 SNAC action+Start×3 helper, explains the interaction with the game's Start-for-slow option, updates the menu/credits labels and keeps Sinden's Enhanced status bit separate from P1 Autofire.

## Source and review boundary

The historical acceptance remains [commit b97c28d72d3a1fd28b434cd76f9d63074608575d](https://github.com/MiSTer-LLAPI/jtcores/commit/b97c28d72d3a1fd28b434cd76f9d63074608575d), [run 45633841924](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/45633841924). This candidate is prepared for `test-1944-enhanced-2-1`; it does not turn that earlier acceptance into an FPGA or hardware approval for the new candidate.

The build checks out `b222692d4c0c9a26a6cb3c99c6820b1ed4a5d565`. `approved-2.0.patch` restores the 21 relevant compiled source/configuration files obtained by replaying the accepted workflow, including its shared integration at `a5d760a27c09aea53071788038d8a66512365be8` and subsequent 2.0/1.1/1.2 patches. Unrelated old Contra/1943 adaptations and unused test output are omitted. `enhanced-2.1.patch` changes seven files relative to that effective 1944 source. `PROVENANCE.json` records both patch hashes and before/after hashes. The apply gate verifies the clean baseline and both intermediate and final results.

The final manifest covers all 22 restored/added files, including the otherwise ignored PAL lookup table. Existing CPS2 game/CPU logic, SDRAM, clocks, HPS integration and LLAPI timing constraints stay at the reviewed baseline or the byte-identical accepted 1944 integration. New source changes are limited to the serial wrapper, accepted SNAC helper and its file-list entry, menu/credit labels, a comment in the core definitions, and the Sinden status selector.

| Component | Evidence |
|---|---|
| LLAPI driver 1.2 | Unchanged SHA256 `51390e287fc34d035badbf614921108e6931ed3f407cb5162eacad9f3edea99d` |
| 1944 LLAPI arcade mapper | Unchanged SHA256 `90d86d4fb9a81f4a60cb2167e91f5c95e2c5754780a2537bb936b5bdf97ca363` |
| SNAC Start×3 helper | Byte-identical to accepted System 16B/Golden Axe helper, SHA256 `c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1` |
| Game controls | Two actions, Shot/Bomb; two players; 44-byte CPS2 MRA header |
| CPU options | Turbo On by default, Off available; `1P hold for slow` Off by default |
| Shared menu | Enhanced Core 2.1, LLAPI Driver 1.2, Immediate Repoll On, credits Off by default |

Enhanced 2.1 describes the controls/menu integration; LLAPI 1.2 describes the protocol driver. They are independent versions. The driver is deliberately the accepted 1944 revision, rather than a different core's driver with the same displayed version.

## Controller behavior

| Input path | P1/P2 and autofire behavior |
|---|---|
| LLAPI | Two serial players. With that player's menu Hold enabled, spare BTN4, or BTN3 alias for this two-action core, pulses Shot. Manual Shot remains continuous and Bomb remains manual. Normal/Slow/Fast periods are 6/12/4 frames. Off preserves manual input. No four/six-action native-Hold policy is imported. |
| Saturn / DB9 / PCE SNAC | One serial player; the remaining game input retains the established USB routing. Each game action can be independently programmed by holding that action before three distinct Start taps. |
| DB15 / SNES / NES SNAC | Two serial players with independent Start×3 programming for Shot and Bomb. |
| SNAC Start×3 cadence | Fixed four-frame period, as in the accepted helper. Menu Hold/Speed values do not change this period when the spare Hold control is not pressed. Existing spare-button Hold mapping is retained where available; its menu remains disabled in PCE/NES modes. |
| Release, reset, OSD | Release stops the relevant action. SNAC programming clears on reset or mode change; OSD inhibits output and preserves the programmed selection. The accepted LLAPI Hold logic requires release before rearming after reset/OSD/disconnect/type or mode change. |

Start alone, Start first and a simultaneous Start+action remain available to the game. With `1P hold for slow` On, **hold Start first**, then press Shot/Bomb. This also works after that action has already been programmed for SNAC turbo: actions remain continuous while Start is held and return to programmed cadence when Start is released. An action already held before Start reserves that Start gesture for turbo programming; it does not also start the game or request slow. The menu's Autofire and Controller Guide pages state “Slow: hold Start first.”

Original coin and menu chords are retained, including the DB15 chord and its accepted long-hold handling. SNAC has no universal passive disconnect signal; the simulations do not claim physical unplug detection on every adapter.

1944 has no lightgun and exposes no Sinden option. The shared Enhanced lightgun selector uses bit31 when compiled with lightgun support, rather than overlapping P1 Autofire bit8; a directed variant of the control bench checks all 64 status bits. This does not add lightgun gameplay to 1944.

## Launcher, ROM data and attribution

`mra/1944.mra` is the existing public 1944 launcher, preserved byte-for-byte (SHA256 `e59be389c3fb5d5252d122b1b6d3e831785bdd959bdd9fb2939c3f9c73805b8c`). `MRA-SHA256SUMS` binds it. The public RBF stem stays **jt1944_llapi050**, despite the legacy number in its filename. `source_rbf` and `packaged_rbf` are therefore both `jt1944_llapi050`; reversing the RBF tag replacement reproduces the exact original MRA bytes.

The preserved accepted pilot `1944-LLAPI-Test.mra` proves the historical title/RBF rename. Its ROM list, DIP switches, 44-byte header, `1944.zip|qsound.zip` assembly and NVRAM index2/size128 are unchanged. Neither validation nor the build decodes or distributes game ROMs. The MRA's GPLv2/Jotego notices, LLAPI MIT author notices, GPLv3-or-later SNAC/JTFRAME notices and original on-screen credits remain in their respective sources.

The package contains exactly:

- `_Arcade/1944.mra`
- `_Arcade/cores/jt1944_llapi050.rbf`
- A complete `SHA256SUMS` covering both files.

Publication must use the existing Update All generator/override process, with accepted source/run identity and verified artifact hashes. The workflow only prepares candidate artifacts; it does not publish them.

## Reproduction and validation

On a clean checkout of the exact baseline, with Python3, Go compatible with the pinned module and Icarus Verilog installed:

```sh
python3 /path/to/support/check.py apply /path/to/baseline
python3 /path/to/support/test-timing.py
python3 /path/to/support/validate.py /path/to/baseline /tmp/1944-validation
```

`validate.py` builds the real JTFRAME generator, generates the actual menu/Quartus macro definitions/credits, checks the MRA and source hashes, and runs the integration benches with those definitions. The menu is 1457 of 2048 bytes. Local tests passed for independent LLAPI cadence, manual Shot/Bomb, release/OSD/reset/type/mode/reconnect and USB fallback; SNAC Shot/Bomb Start×3 on/off in all six modes, two-player modes, bounce/interruption, menu/coin, Start/slow ordering, and saved P1/P2 Hold with Slow/Fast alongside programmed SNAC turbo. The latter measures three rising edges in 12 frames to distinguish the fixed four-frame period from another 50% duty cycle. CPU Turbo On/Off and Sinden separation also passed.

The SNAC bench forces synchronized reader outputs. Its slow fixture is extracted from the real CPS2 `skip_en=status[7]` and active-low Start `skip_but` assignments. It verifies logical routing, not adapter electrical behavior or the CPU's real-time speed. Physical MiSTer/controller tests remain pending. The protocol is hash-identical to the accepted driver; `--protocol-regression` additionally runs its unchanged eight command cases in CI without claiming a new local hardware validation.

The timing regression tests positive and duplicate minima, a missing category, a negative value, and NaN/Inf/overflow/invalid tokens mixed with a valid value of the same category. Invalid or non-finite tokens close the gate. All five required categories—setup, hold, recovery, removal and minimum pulse width—must exist and be nonnegative; repeated categories use their minimum margin.

## Workflow and automation contract

Workflow `.github/workflows/1944-enhanced-2-1.yml`, displayed as **1944 Enhanced 2.1 LLAPI 1.2**, is dispatch-only and guarded to `MiSTer-LLAPI/jtcores`, branch `test-1944-enhanced-2-1`. Install the identical workflow file on the default branch for dispatch discovery, then the complete reviewed support files on the candidate branch. Record the resulting remote HEAD in the queue only after comparing the uploaded tree. No workflow or queue entry is installed by these local preparation files.

The common concurrency group is `jotego-llapi-quartus`, with `cancel-in-progress: false`. The original 90-minute timeout and seeds1–3 are retained. Each seed prints a start and final outcome with UTC timestamps. A seed is accepted only after compilation and all five timing categories pass. Another seed is attempted only after a complete finite negative timing result; tool/source errors, missing/malformed STA and contradictory outcomes stop for review. Prior STA/receipts are removed before the next attempt. `accepted-seed.txt` is written only after acceptance.

The toolchain is Quartus20.1.1 Build720 Lite, image `jotego/jtcore20@sha256:a0397645aeac483f90718c89e5fd491c4889db6e4202bcba7f7f7770e14beb6b`. Both the compile log and original STA are retained per seed; the accepted original `jt1944.sta.rpt`, `timing-acceptance.json`, `accepted-seed.txt` and `quartus-version.txt` are in the reports artifact.

Required review/build steps are:

1. `Restore accepted LLAPI 1.2 and apply reviewed Enhanced 2.1 changes`
2. `Validate the preserved MRA and simulate 1944 controls and LLAPI commands`
3. `Compile 1944 and require all five timing categories to pass`
4. `Verify the generated menu and package the preserved 1944 launcher`

Artifacts are `1944-Enhanced-2.1-LLAPI-1.2` and `1944-Enhanced-2.1-LLAPI-1.2-reports`. The MRA manifest path is `.github/1944-enhanced2/MRA-SHA256SUMS`, with `mra_count: 1`. No new FPGA run, timing margin or hardware result is asserted by this local preparation.
