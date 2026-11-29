# Altered Beast Enhanced 2.1 / LLAPI 1.2 candidate

This candidate uses Jotego's Sega System 16B core with the existing Enhanced
controller integration and the LLAPI 1.2 transport. With the LLAPI Hold option
enabled, holding the **spare autofire action** (the fourth LLAPI action, bit 3;
see the controller guide for the pad mapping) repeats **Punch (B1)** independently
for each player. Holding the original Punch button remains manual, as do Kick
and Jump. SNAC keeps the existing per-button triple-Start turbo shortcut. The
default autofire setting is Off.

## Installation and validation scope

Copy the contents of `_Arcade` to a test installation. The separately named
`jtaltbeast_llapi21.rbf` is selected by the eight included Altered Beast/Juuouki
MRAs. The official descriptor bytes are preserved except for the RBF reference.
Supply your own compatible ROM files; this package contains no game ROMs.

The candidate is packaged only after controller simulations, generated-menu
checks, and Quartus setup, hold, recovery, removal and minimum-pulse-width timing
checks pass. `build-info.json` records the exact integration commit, source pins,
accepted placement seed and timing values. **Physical MiSTer/controller testing
is still pending**, including both players together, all three game actions,
independent autofire speeds, menu entry/exit, reconnect and protocol switching.
The simulations inject synchronized reader outputs; they do not measure latency
or replace tests of cables, adapters and original controllers.

## Pinned sources

- Official source: [jotego/jtcores, 8bc8172993b9b9488cb45ee8a913090fc4d9b143](https://github.com/jotego/jtcores/commit/8bc8172993b9b9488cb45ee8a913090fc4d9b143).
- Official MRAs: [jotego/jtbin, a1486684eed33a6c54f20bb445c313aed4fa6d56](https://github.com/jotego/jtbin/tree/a1486684eed33a6c54f20bb445c313aed4fa6d56/mra). The default set is `altbeast`; alternatives are `altbeast2`, `altbeast4`, `altbeast5`, `altbeast6`, `altbeastj`, `altbeastj1` and `altbeastj3`.
- The MRA source checksums are in `MRA-ALTBEAST-SHA256SUMS` alongside this file.
- The integration applies `enhanced.patch`, `apply-llapi12.py`, then the existing
  `altered-beast-autofire.patch`. The shared source and strict timing scripts are
  retained from the previously successful System 16B LLAPI 1.2 build.
- Build environment: `jotego/jtcore20@sha256:a0397645aeac483f90718c89e5fd491c4889db6e4202bcba7f7f7770e14beb6b`, checked for Quartus 20.1.1 Build 720 Lite Edition.

Original Jotego, JTFRAME and LLAPI credits and licenses are preserved. This is an
independent MiSTer-LLAPI test candidate, not an official Jotego release.
