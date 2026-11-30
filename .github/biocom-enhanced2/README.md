# Bionic Commando: Enhanced 2.1 / LLAPI 1.2

This candidate updates the existing Bionic Commando core, `biocom`, from the
historical Enhanced 1.0 integration to Enhanced 2.1 and LLAPI driver 1.2.
The preserved public launcher is `Bionic Commando (Euro).mra`, set `bionicc`,
and the binary remains `jtbiocom_llapi10.rbf`. Its retained filename is not
the new driver version. Hardware validation remains **POR TESTAR**.

## Source and provenance

The historical integration is branch `test-biocom-enhanced-v1` at
`45489400ee6f476a5ca4b52cfbee1ee2ceea1374`. Its successful run is
[45084996345](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/45084996345).
The effective source uses the same pinned base,
`MiSTer-LLAPI/jtcores@b222692d4c0c9a26a6cb3c99c6820b1ed4a5d565`.

`enhanced.patch` reconstructs that exact historical integration;
`llapi-1.2.patch` applies the reviewed continuation. `check.py apply` requires
the exact base, verifies both patch digests, checks their Git context and
verifies the before, accepted and candidate hashes in `PROVENANCE.json`.
`SOURCE-SHA256SUMS` is checked again before simulation and packaging.
Historical downloaded build commands are not executed by this workflow.

The shared Enhanced 2.1 source follows the accepted Black Tiger candidate
[8c6b9cc](https://github.com/MiSTer-LLAPI/jtcores/tree/8c6b9ccff04f45b6ca52bafb6ea3da9f309d3095).
Core-specific changes are confined to the integration definitions and credits.
The game, 68000/MCU logic, memory layout, PLLs and timing constraints retain
their historical source. In particular, Bionic Commando's `JTFRAME_CLK24`,
6 MHz pixel-clock setting and stereo declaration are preserved. Its base
configuration does not declare `JOIN_JOYSTICKS`.

## Controls

The official MRA defines two actions, **Shoot** and **Arm**, for two players,
with the existing A/B defaults, Start, Coin and unassigned Core credits.
The core's actual cabinet word contains both six-bit player inputs plus
separate Start and Coin bits; a separate address selects the original DIP word.
The shared game module's Tiger Road mode is not the target of this candidate.

- The menu is Enhanced 2.1, with LLAPI Driver 1.2 and Immediate Repoll fixed On.
- P1 and P2 LLAPI autofire default to Off. Hold mode and Normal/Slow/Fast
  rates affect Shoot; Arm remains manual on the LLAPI path.
- The shared menu calls the first action `Attack`. In this game that means
  Shoot. BTN4 and the established two-button BTN3 alias request its autofire.
- SNAC programming uses an action held while Start is pressed three times.
  Shoot and Arm can be programmed independently and start manual.
- The accepted compact-controller Start reservation/release behaviour is
  retained. Original physical Start wiring and the USB fallback are preserved.
- Credits default Off and use the actual 128-bit HPS status path. The original
  authorship and Jotego credits remain present.

The serial-port choices retain LLAPI 2P, Saturn 1P, DB9 1P, DB15 2P, SNES 2P,
PCE 1P and NES 2P. Simulation does not establish physical adapter compatibility.
The base has no CRT480i/status `crt_on` interface. Actual generated definitions
and a LIGHTGUN interface configuration are checked without adding CRT ports.

The accepted protocol update requires consecutive DATA start samples, retains
a rejected command slot, and rejects premature standard/raw replies with E2.
Extended Poll ACK is enabled for P1 only. P2 keeps the normal poll deadline.
These protocol changes and fixed repoll are documented changes from driver
0.5.0; the game action mapping is preserved.

## Preserved MRA

The source MRA comes from `jotego/jtbin` at
`7274a04840ba43ad529496b63bda9a18c491df68`, path
`mra/Bionic Commando (Euro).mra`. Packaging changes only its RBF tag and must
recover the exact current public launcher bytes. Source and public digests
are recorded in the provenance and checked independently by `check.py`.

ROM names, interleave mappings, offsets, DIP values and controller metadata
are unchanged. The main data starts with the original 16-bit interleave;
there is no leading inline header. No game ROM or MCU firmware is downloaded
or added to the candidate.

## Validation

Run `python3 validate.py SOURCE OUTPUT` with Python, Go and Icarus Verilog.
It verifies the source and MRA, generates the real 2048-byte menu and credits,
and uses actual generated QSF definitions for the status and control checks.
A LIGHTGUN interface configuration checks the existing status allocation too.

The focused tests cover both players, the two game actions, Start/Coin,
autofire masks and rates, release, USB fallback and SNAC programming/wires.
The CPU-input test exercises the real game input-selection path using a
controlled bus reader. It does not execute game ROMs or prove MCU behaviour.
Common protocol tests cover the eight command cases and DATA start sampling;
credits tests use the actual HPS/status interface.

Build-control fixtures exercise finite negative timing followed by an
accepted seed, missing STA, nonfinite values, compiler failure, missing log,
missing QSF and a QSF naming the wrong seed. Parser fixtures cover all five
timing categories and malformed/nonfinite/negative reports.

After compilation, `validate.py --post-build --generated-project ...` checks
the actual generated menu, QSF macros, status and focused controller tests.
Preflight-generated QSFs are not original Quartus compilation evidence.

## Compilation and publication

The manual workflow is guarded to `test-biocom-llapi12`. It uses the shared
`jotego-llapi-quartus` concurrency group, pinned Actions and the same pinned
container as the accepted Jotego builds. Quartus must identify itself as
**20.1.1 Build 720 Lite Edition**.

Seeds **1, 2, 3** are tried in order. Another seed is permitted only after a
complete finite report shows a negative margin. Tool/source errors, missing
or malformed reports and inconsistent accepted evidence stop the job.
No clock, constraint or easy-STA relaxation is introduced.

Each attempt retains its raw STA, compile log, timing JSON and generated QSF.
Acceptance requires finite nonnegative setup, hold, recovery, removal and
minimum-pulse-width margins. The accepted canonical STA/log/JSON/QSF must
match the originals for that seed. Its QSF must name that seed and match
the actual generated project; its SHA-256 is bound in `build-info.json`.
Negative-slack diagnostics remain with their rejected attempt.

The candidate contains one RBF, one MRA, build metadata and a SHA-256 manifest.
The reports artifact retains the original evidence, tool version and checks.
Publication additionally requires independent artifact/provenance review,
queue reconciliation and a comparison of the distribution and Update All
index. Existing public filenames and unrelated catalog entries are preserved.

Five passing constrained margins do not establish complete external-I/O or
CDC coverage. Review and disclose the coverage in the new original STA;
physical hardware remains POR TESTAR until separately tested. No successful
build or publication is implied by the presence of this preparation branch.
