# CPS1 Enhanced 2.1 / LLAPI 1.2

This candidate applies `enhanced.patch`, `cps1-multiplayer.patch` and
`cps1-hold-profile.patch`, in that order, to official `jotego/jtcores`
`301596e73170828dec95162f8f03994c2ca52ec5`. The pinned Quartus 20.1.1 Lite
Build 720 image and the five mandatory non-negative timing checks are unchanged.
The shared LLAPI 1.2 transport, mapper, SNAC Start x3 helper and
`enhanced_autofire` state machine retain the accepted source bytes.

This revision corrects the two four-answer quiz profiles missed by candidate
`a6f0ce491a87615779aba7b695fa8bbefad340aa`. That candidate passed FPGA timing in
[run 46328951227](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46328951227),
but its publication was stopped when review found that two historically fixed
MRAs had reverted to two actions. Their headers also selected spare BTN4 Hold,
which could make answer B4 generate B1. The reviewed publication branch was not
merged. This RTL correction requires its own new build, accepted timing and
queue receipt; the earlier RBF is not repackaged as the corrected candidate.

## Hold policy

P1/P2 Hold is Off by default and independent per player. The game header selects
the policy; loading another game clears the previous automatic-fire state even
when the saved menu settings remain enabled. All three control-profile fields
(header bytes 16, 34 and 39) are required; this is not a parser of the entire
64-byte ROM header. The separate player-count marker at byte 40 is retained.

| Controller / game profile | Hold input | Manual actions |
| --- | --- | --- |
| LLAPI, 1–3 game actions | Spare BTN4 (LLAPI bit 3) | B1 and all other game actions stay manual |
| LLAPI, 4 or 6 game actions | Hold B1 to repeat B1 | Off preserves B1; B2–B6 always stay manual, including B4 |
| USB P3/P4, where the MRA exposes those players | Hold B1 | Other actions stay manual |
| SNAC | Hold the selected action and tap Start three times | Repeat the gesture to disable that action's turbo |

The native B1 policy applies to Quiz & Dragons, Adventure Quiz Capcom World 2,
Quiz Tonosama no Yabou 2 and the six-action Street Fighter profiles: SF2 World
Warrior, CE, CRE, Hyper Fighting, HFSCE and Street Fighter Zero. These are nine
MRAs sharing six header profiles. The other 22 MRAs retain
the spare-BTN4 LLAPI policy. No new protocol button or silent controller remap is
introduced. Both the Autofire menu and Controller Guide describe the policies.

For the four/six-action profiles, P1/P2 menu Hold operates only in LLAPI mode.
Changing to SNAC leaves its established per-action Start x3 turbo in control;
the saved LLAPI Hold option cannot turn manual SNAC B4 into automatic B1. The
Hold menu controls are disabled for these profiles while SNAC is selected.
Disconnected LLAPI ports retain the existing manual USB fallback.

For LLAPI Hold and USB P3/P4 Hold, Normal, Slow and Fast use periods of six,
twelve and four video frames. SNAC Start x3 keeps its existing fixed four-frame
turbo period and does not use these menu speed settings. No physical Hz claim
is implied. Reset, OSD, link/type or mode changes, profile
changes and Hold/rate setting changes clear the automatic state. Release the
held action after a clear before starting Hold again. Releasing B1 stops native
Hold immediately; releasing BTN4 stops the spare-button policy. P1 and P2 do not
share the cadence counter.

The family exposes two LLAPI sockets. Captain Commando additionally exposes USB
P3/P4; Knights, Mercs and The King of Dragons expose USB P3; Magical Pumpkin has
P1 only. P3/P4 visibility and status bits remain controlled by the actual ROM
header. Enhanced Core 2.1 and LLAPI Driver 1.2 are independent version labels.
Immediate Repoll stays On; credits on pause remain Off by default. Sinden uses
its separate Enhanced status bit 31 when a lightgun core is built.

## Sources and evidence

The upstream source is official `jotego/jtbin` commit
`c6f78d2ed5bc839a67175dc82e50271b48354be5`. Twenty-nine MRAs remain byte-identical
to it. The other two preserve the four-answer metadata already published on
2026-11-28 in distribution source commit
[`139c850f7d171248b6c316c6b1319a00be07ef71`](https://github.com/MiSTer-LLAPI/LLAPI_folder_MiSTer/commit/139c850f7d171248b6c316c6b1319a00be07ef71)
and successful [distribution run 46129257689](https://github.com/MiSTer-LLAPI/LLAPI_folder_MiSTer/actions/runs/46129257689).

| Game | Header bytes 16/34/39 | Preserved action metadata |
| --- | --- | --- |
| Adventure Quiz Capcom World 2 (`cworld2j`) | `ff1801` | Four answer buttons, P1/P2; defaults A/B/X/Y |
| Quiz Tonosama no Yabou 2 (`qtono2j`) | `322601` | Four answer buttons, P1/P2; defaults A/B/X/Y |

`UPSTREAM-MRA-SHA256SUMS` pins the original 31 upstream files.
`MRA-PROVENANCE.json` records the exact original and historical buttons tags,
source/public hashes and history pins. The validator replaces only the two
corrected buttons tags to reproduce the upstream hashes; it also changes only
the RBF tag to reproduce the exact public quiz MRAs checked at main
`709e849d4e6e53e76ea01efba930b3c00ba83095`. This proves that no ROM/header, NVRAM,
switch, player or other metadata was changed by the historical correction.
The primary [MAME CPS1 source](https://github.com/mamedev/mame/blob/6a8836165eec6a16f29fcb7e78b88a91a881654d/src/mame/capcom/cps1.cpp)
also defines both games through the four-button `cps1_quiz` input profile.

`MRA-SHA256SUMS` pins the complete reviewed source bytes; `mra-profiles.csv`
pins the action count, legend and header fields. Packaging changes only the RBF
tag to `jtcps1_llapi21`. Source copyright and licence notices are retained. No
ROM payloads are included.

The directed Hold regression uses the actual header decoder, LLAPI mapper and
serial wrapper at the synchronized reader boundary. It checks all six native
header profiles and both players, non-Saturn/Saturn six-action mappings, B4
isolation, cadence, Off/manual behavior, release, saved settings across games,
OSD/reset/reconnect/type/mode changes, manual USB fallback, SNAC passage and
Sinden separation. The original SNAC six-action, LLAPI mapping, P3/P4 and game
port regressions remain in the workflow. The workflow checks the actual generated
menu and reruns the integrated Hold regression with the generated Quartus macros.

`cps1-quiz-controls-tb.sv` additionally connects the real header/serial wrapper,
JTFRAME joystick merge/reorder path and unmodified `jtcps1_main`. A deterministic
CPU bus-reader test double reads address `0x800000`; no game ROM or CPU program
is executed. Both quizzes verify P1/P2 B1–B4 at the CPU data input, Off/manual,
native B1 Hold, B4 isolation, release, disconnected USB fallback, and DB15/SNES
four-answer input with saved LLAPI Hold. B4 Start x3 is checked through the same
CPU input path. The workflow runs this check before compilation and with the
actual generated Quartus macros after compilation. Physical serial-wire and
controller validation remain separate.

## Build acceptance and installation

The workflow name and artifact names are unchanged. It is now dispatch-only and
guards the repository and `test-cps1-quiz-controls-llapi12` branch. The existing
`jotego-llapi-quartus` lock, cancellation policy, pinned source/container and
180-minute timeout remain unchanged. Install the complete reviewed source tree,
then the byte-identical default-branch workflow and exact queue entry; the
controller requests one reviewed build. Intermediate UI uploads cannot trigger
a partial CPS1 build.

Seeds remain 1–3. Acceptance requires both a successful `jtcore` invocation and
all five complete, finite, nonnegative timing categories. The parser retains the
minimum of repeated category results and rejects malformed values, NaN, Inf and
overflow. Only complete finite negative timing permits the next seed; source,
compiler or missing-report errors stop the build. Nine directed parser cases
exercise these decisions.

Each attempt retains its original STA as `seed-N/seed-N.sta.rpt` and its parsed
diagnostic as `seed-N/timing-seed-N.json`. Old STA and compiler logs are removed
before each attempt. Only the accepted seed supplies root `jtcps1.sta.rpt`,
`jtcps1.log`, `timing-acceptance.json` and `accepted-seed.txt`.
The optional `jtcps1.timing.rpt` is a detailed negative-slack diagnostic that
jtcore creates only for failed timing; it stays in that seed's directory and is
neither required nor reused as accepted-seed evidence.
The canonical timing/seed names therefore remain unique for the queue and
publisher. `quartus-version.txt` records the actual pinned tool version.

The SDC files and original `joydb15` reader remain unchanged. Acceptance of the
five reported categories does not claim complete coverage of inherited external
I/O clocks or physical-controller timing. The retained raw STA makes that
coverage and any inherited warnings inspectable for the exact accepted seed.

These are source and simulation checks. A successful FPGA build still requires
all five timing categories and a valid packaged artifact; physical controller
and game testing is a separate validation step. The user's later 2026-11-30
request, “Pública tudo no updateall”, authorizes full 31/31 publication including
SF2 World Warrior after technical acceptance. The explicit SHA-bound publication
selection records that request; it does not invent a physical Final Fight or
World Warrior test. Existing public assets and their generator checksums must
be integrated atomically into distribution develop through the established
publication process.
