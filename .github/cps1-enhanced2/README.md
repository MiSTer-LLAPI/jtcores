# CPS1 Enhanced 2.1 / LLAPI 1.2

This candidate applies `enhanced.patch`, `cps1-multiplayer.patch` and
`cps1-hold-profile.patch`, in that order, to official `jotego/jtcores`
`301596e73170828dec95162f8f03994c2ca52ec5`. The pinned Quartus 20.1.1 Lite
Build 720 image and the five mandatory non-negative timing checks are unchanged.
The shared LLAPI 1.2 transport, mapper, SNAC Start x3 helper and
`enhanced_autofire` state machine retain the accepted source bytes.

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

The native B1 policy applies to Quiz & Dragons and the six-action Street Fighter
profiles: SF2 World Warrior, CE, CRE, Hyper Fighting, HFSCE and Street Fighter
Zero. These are seven MRAs sharing four header profiles. The other 24 MRAs retain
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

All 31 source MRAs are byte-identical to official `jotego/jtbin` commit
`c6f78d2ed5bc839a67175dc82e50271b48354be5`. `MRA-SHA256SUMS` pins their complete
bytes; `mra-profiles.csv` pins the action count, legend and header fields.
Packaging changes only the RBF tag to `jtcps1_llapi21`; ROM content, ROM checksums
and all other metadata are preserved. Source copyright and licence notices are
retained. No ROM payloads are included.

The directed Hold regression uses the actual header decoder, LLAPI mapper and
serial wrapper at the synchronized reader boundary. It checks all four native
header profiles and both players, non-Saturn/Saturn six-action mappings, B4
isolation, cadence, Off/manual behavior, release, saved settings across games,
OSD/reset/reconnect/type/mode changes, manual USB fallback, SNAC passage and
Sinden separation. The original SNAC six-action, LLAPI mapping, P3/P4 and game
port regressions remain in the workflow. The workflow checks the actual generated
menu and reruns the integrated Hold regression with the generated Quartus macros.

These are source and simulation checks. A successful FPGA build still requires
all five timing categories and a valid packaged artifact; physical controller
and game testing is a separate validation step. SF2 World Warrior can be built,
but its publication remains subject to the historical Final Fight physical-test
gate. A build or `ready_for_publication` receipt does not waive that gate.
