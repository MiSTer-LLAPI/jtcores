# Black Tiger: Enhanced 2.1 / LLAPI 1.2

This candidate continues the reviewed **Black Tiger (1987)** core, `btiger`.
The public launcher remains `Black Tiger.mra`, set `blktiger`, and the binary
remains `jtbtiger_llapi10.rbf`. The retained filename does not describe the
new LLAPI driver version. Preparation does not enable or dispatch this
candidate; registration follows confirmation of Commando's publication
and Update All index.

## Reproducible source

The source checkout is **MiSTer-LLAPI/jtcores** at
`b222692d4c0c9a26a6cb3c99c6820b1ed4a5d565`. This is the base used by accepted
historical integration `a2acdcec80a60355c5639134ddd0452d19d00e75`, build
`44744693972`.

`enhanced.patch` restores the historical shared integration, overrides and
Black Tiger configuration. `llapi-1.2.patch` applies the reviewed continuation.
`check.py apply` requires the exact base commit, checks the patch hashes,
applies each patch with Git's context check and verifies the before,
accepted and candidate file hashes in `PROVENANCE.json`.
`SOURCE-SHA256SUMS` is checked again before simulation and packaging.
The consolidated historical restoration also has a 95-path provenance
manifest. Historical build commands or downloaded workflow code are not
executed.

The workflow initializes the same explicit set of baseline submodules as
the accepted build. It neither decodes nor downloads game ROMs. The game,
CPU, MCU, clocks, SDC constraints and memory controller are preserved by
the incremental source review. The historical `JTFRAME_CLK24` declaration
and separate joystick inputs remain intact.

## Controls and interface contracts

- Enhanced 2.1 menu; LLAPI driver 1.2; Immediate Repoll fixed On.
- P1 and P2 autofire defaults to Off. Hold mode and Normal/Slow/Fast
  rates apply to Attack; Jump remains manual on the LLAPI path.
- LLAPI BTN4 and the established two-button BTN3 alias request Attack
  autofire. USB uses the existing fallback.
- SNAC programming uses an action held with Start pressed three times.
  Attack and Jump can be programmed independently and start manual.
  The reviewed compact-controller Start reservation/release behaviour
  is retained; physical Start wiring is preserved.
- Credits default Off and are controlled through the actual 128-bit HPS
  status path. Existing Jotego credits are preserved.
- The older base has no CRT480i/status `crt_on` interface. Validation uses
  the actual generated macros and a LIGHTGUN variant without adding CRT
  ports or options. Under Enhanced controls, Sinden uses status bit 31.

`JOIN_JOYSTICKS` remains declared in the core configuration. This pinned
framework has no consumer for that declaration. The unchanged game reads
P1 and P2 from separate I/O ports; neither the tests nor the continuation
introduce a merged joystick path.

The protocol update changes behaviour: receive-start DATA must stay high
for consecutive samples; a rejected command retains the command slot;
premature replies during standard and raw payloads terminate with E2.
The driver and mapper are byte identical to the accepted Pocket Gal
continuation. Extended Poll ACK is enabled for P1 only: a responsive
adapter may hold the acknowledged poll within the bounded extended window.
P2 keeps the normal poll deadline. This is a functional change from the
old Black Tiger mapper, as is fixed Immediate Repoll On for both ports;
the game action mapping remains intact.

## Preserved launcher

The source MRA is byte identical to jotego/jtbin commit
`7274a04840ba43ad529496b63bda9a18c491df68`, SHA256
`f6f9c56c822b5a2eb92ac04aa2eb71cb9a04ab13359ee0538f0f02c333fb2d8b`.
Packaging changes only the RBF tag and must recover the exact current
public MRA SHA256
`cec70689fa2dc785324fc45537f1402340e0ec1a351e0187c16b56b561e4761e`.

The single launcher retains two players, Attack/Jump, A/B defaults,
Start, Coin and the unassigned Core credits action. ROM/DIP data is
unchanged. This MRA has no leading inline ROM header.

## Simulation and generated configuration

Run `python3 validate.py SOURCE OUTPUT` with Go, Icarus Verilog and Python
available. This checks source/MRA identity, generates the real 2048-byte
menu and credits, and tests actual and LIGHTGUN QSF definitions. The
status bench uses the real helper, all generated macros and `!==` checks.
The focused Black Tiger runner also receives the QSF, without invented
fallback macros. It covers controls, SNAC programming/wiring and the
actual game CPU-input decoder. Only the Z80 is replaced by a deterministic
bus reader; these tests do not execute game ROMs or the MCU.

The CPU-input bench checks the real I/O select and `cpu_din`, both player
ports, service/start/coin, DIP B on port 3 and DIP A on port 4. It covers
all 16-by-16 low-button combinations with autofire Off, manual actions,
release, independent rates, mixed USB fallback and six SNAC modes. The
existing z80wait simulation warning about cycle recovery is retained;
the bench is not a proof of physical CPU or MCU timing.

Common tests cover eight command cases, DATA receive-start samples,
1024 credits/OSD combinations and four 128-bit HPS frames with repoll on
both ports. Build-control fixtures cover a rejected seed followed by an
accepted seed, missing STA, nonfinite values, compiler failure, missing
log, missing QSF and a QSF naming the wrong seed. Nine parser fixtures
exercise all five categories and malformed/nonfinite/negative data.

After compilation, `validate.py --post-build --generated-project ...`
rechecks the actual generated menu, macros, status helper and focused
controller tests. Locally generated preflight QSFs are not described as
original Quartus build artifacts.

## Compilation and evidence

Only `workflow_dispatch` on `test-black-tiger-llapi12` can enter this job.
The shared `jotego-llapi-quartus` concurrency lock prevents overlap with
the other reviewed Jotego candidates. The Docker image and Actions
revisions are pinned. Quartus must identify itself as **20.1.1 Build 720
Lite Edition**.

The reviewed seed policy is **1, 2, 3**, in that order. A next seed is
allowed only after complete, finite reports show a genuine negative
margin. A missing/malformed report, compiler error, or missing/mismatched
accepted evidence stops the job. There is no unbounded retry. No SDC,
clock or easy-STA relaxation is introduced.

Each attempt retains its original raw STA, compile log, timing JSON and
generated QSF when available. An accepted seed requires all five finite
nonnegative margins: setup, hold, recovery, removal and minimum pulse
width. Only the accepted attempt is promoted to canonical STA, log, JSON
and QSF. Its QSF must name exactly that seed and remain byte identical
to both its per-seed copy and the actual generated project file. The
package records its QSF SHA256. Negative-slack diagnostic `timing.rpt`
files remain within their rejected attempt and are not accepted reports.

The candidate artifact contains one RBF, one MRA, `build-info.json` and
their SHA256 manifest. The reports artifact includes the originals,
per-seed evidence, tool version and simulation/package logs. Publication
requires independent validation of those actual artifacts, source/run
identity, the queue receipt and the distribution/index comparison.

Simulation and five passing constrained margins do not establish complete
external-I/O/CDC coverage or physical hardware validation. Those limits
must be stated using the new original STA and source comparison. A
historical quantitative comparison requires the corresponding retained
original reports. New Quartus timing and hardware validation remain
pending during preparation.
