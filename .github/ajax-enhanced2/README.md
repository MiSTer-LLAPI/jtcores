# Ajax: Enhanced 2.1 / LLAPI 1.2

This candidate updates the existing Ajax integration while preserving its game
hardware and the currently published `Ajax.mra`. The public binary keeps its
existing name, `jtajax_llapi10.rbf`; that filename does not describe the new
driver version. No Ajax FPGA build or publication is authorized by this local
preparation. Bionic Commando must be published and verified first.

## Exact source and scope

The historical integration is `test-ajax-enhanced-v1` at
`9b87437e8fd188ddabbd41b25b6bee0013ed1e3f`, successful Actions run `44914033124`.
It checks out the official `jotego/jtcores` baseline
`660989b25f735814224dc3535db931041861f568`. This is different from Bionic's
baseline. `enhanced.patch` reconstructs the original accepted source, including
its pinned shared overlays; `llapi-1.2.patch` applies this reviewed continuation.
`HISTORICAL-SOURCE-PROVENANCE.json` records the original workflow inputs and
`PROVENANCE.json` binds both patches and all 17 source-contract files.

Fourteen shared files are byte-identical to the accepted Black Tiger
Enhanced 2.1 / LLAPI 1.2 reference. The fifteenth, the menu template, has one
textual condition for `CORENAME == JTAJAX`: `LLAPI: BTN4 for Machine Gun`.
Every other core retains the original help text. Actual template generation
for Bionic and Black Tiger, both with and without LIGHTGUN, was byte-identical.
No driver, mapper, serial-port or autofire logic was changed for this exception.

All 29 original Ajax files outside `cfg/macros.def` and `cfg/msg` remain
byte-identical. Game, CPU, sound, video, PLL, clock constraints and ROM layout
are preserved. Ajax retains three actions, `JTFRAME_JOY_DURL`, vertical video,
an eight-byte ROM header and four credit pages. The actual generated clock
definition is 48 MHz; `JTFRAME_CLK24` and `JOIN_JOYSTICKS` are absent.
The original 122 credit lines remain intact with five added attribution lines,
fitting 127 lines in the existing 128-line capacity.

The workflow initializes only actual public gitlinks selected by the accepted
historical workflow, including `jtkcpu` and `jt51`. `jt007232` is vendored in
this baseline. Gitlinks outside that reviewed allowlist are not initialized.

## Controls and inherited game limitation

| Input | Meaning |
|---|---|
| Game action 1 / LLAPI BTN1 | Machine Gun |
| Game action 2 / LLAPI BTN2 | Missile |
| Game action 3 / LLAPI BTN3 | Super Weapon, manual |
| LLAPI BTN4 | Request hold autofire for Machine Gun |
| SNAC action plus three Start presses | Existing serial turbo gesture |

The accepted two-action BTN3 autofire alias is disabled by the shared mapper
when a core has three actions. Ajax must therefore retain BTN3 as Super Weapon.
The normal and LIGHTGUN menu checks require the Ajax-specific BTN4 help and
reject the generic BTN3 alias text.

The original `jtajax_main` accepts only `joystick1[6:0]`. It reads Start,
Service and Coin at `0x0180`, the joystick at `0x0181`, DIP bytes at
`0x0182/0x0183`, and the final DIP nibble in the `0x01c0` block. It has no
independent P2 game joystick input: the `0x0100` decode is marked unused and
returns `0xff`. P2 Start/Coin and the second LLAPI port remain covered in the
wrapper tests, but that is not an independent P2 game joystick route.

This limitation is inherited from the accepted source and remains present in
the inspected current upstream. MAME documents a P2 input register at `0x0100`
and Single/Dual upright-control variants. The preserved MRA defaults to Single
and retains all existing cabinet options. Its `players=2` field does not prove
two independent joystick routes. This migration does not add a joystick join,
cabinet implementation or unverified Dual/Cocktail support. The CPU regression
explicitly checks the existing negative `0x0100` decode.

Primary references are the pinned [original Ajax core](https://github.com/jotego/jtcores/blob/660989b25f735814224dc3535db931041861f568/cores/ajax/hdl/jtajax_main.v)
and [MAME Ajax driver](https://github.com/mamedev/mame/blob/a914b3e285d65bfc84b7530b8917c24efe9dfa08/src/mame/konami/ajax.cpp).

## Preserved launcher

The source launcher is `jotego/jtbin` commit
`a1486684eed33a6c54f20bb445c313aed4fa6d56`, `mra/Ajax.mra`.
Its SHA-256 is
`3bd79f9abb7d9cdd26bc62bbac79b5b138d25f3a7c6809a1344c95804485942d`.
Packaging changes only the RBF tag to `jtajax_llapi10`, reproducing the existing
public 6,644-byte MRA exactly, SHA-256
`39da0bd47560015e8064f7feaee83f953d0f8ea8a8abec88c9a89b59c4fb192b`.

The eight leading zero header bytes, named ROM parts, ROM1 metadata `21 80`,
DIP defaults `ff,5a,ff`, three actions and control labels are all checked.
No game ROM data is downloaded, assembled or changed by this pipeline.

## Validation and timing acceptance

`validate.py` verifies the frozen source and MRA, generates the actual menu,
credits and Quartus definitions, then runs the command/first-sample protocol,
status, LLAPI, serial USER-wire, SNAC, credits/HPS and CPU-register tests.
Normal and LIGHTGUN variants use the real generated definitions, including
48 MHz, DURL, three buttons, eight-byte header and four credit pages.
The CPU fixture retains the production Ajax decoder and substitutes only a
deterministic reader at the CPU boundary. Test details live in `tests/README.md`.

The build uses the unchanged reviewed placement sequence, seeds 1, 2 and 3.
Compilation and all five timing categories must pass: setup, hold, recovery,
removal and minimum pulse width. Every reported margin must be finite and
nonnegative. Retries are limited to complete finite timing failures; missing
reports, invalid values, source/tool failures or stale evidence stop the build.

Each attempt retains its original STA, log, QSF and timing JSON. The accepted
canonical copies must match the chosen attempt; its QSF must match the actual
generated project and contain exactly the accepted seed. Packaging binds the
integration commit, source manifest, accepted seed, timing and QSF digest in
`build-info.json`. A post-build check reruns the menu and control checks using
the actual Quartus-generated definitions.

The manual Actions workflow is restricted to `test-ajax-llapi12`, shares the
existing Jotego Quartus concurrency group, and uses the same pinned
`jotego/jtcore20` image with Quartus 20.1.1 Build 720 Lite Edition. Only successful
gates produce a candidate artifact. Original reports are retained on failure.
The workflow does not publish or register a queue candidate.

Local generation and simulations are preparation evidence. Routed timing,
original-artifact review, Update All preservation checks and physical controller
testing remain separate requirements before claiming a published or tested core.
