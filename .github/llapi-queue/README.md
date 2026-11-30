# Reviewed LLAPI build queue

This controller is scheduled to check the reviewed queue at minutes **23 and 53 of every hour, UTC**. It can dispatch one build, wait for an existing build, or verify a completed candidate. It stops at `ready_for_publication`; publication and hardware testing remain separate actions.

The files are installed on the default `master` branch of `MiSTer-LLAPI/jtcores`. The core patches, HDL, MRAs and simulation support stay on their candidate branches. The fork's inherited full-build matrix is guarded so only an explicit manual request can run that matrix.

## Current reviewed queue

| Order | Candidate branch | Exact integration commit | Enabled |
| --- | --- | --- | --- |
| 1 | `test-altbeast-llapi12` | `d7efd5f29979f53c411a9d7983e761635ccf6ab8` | Yes; remote head and full tree verified |
| 2 | `test-1944-enhanced-2-1` | `af6d37fe9a315de6a35066efae824ef0e109585a` | Yes; approved baseline replay, control regressions and full tree verified |
| 3 | `test-pktgal-llapi12` | `793e8cc46060cfcc6aaa63f494be35c6e2aaaaf6` | Yes; all 18 changed files and both complete remote trees verified |
| 4 | `test-cps1-quiz-controls-seeds456` | `6c1a5c93eef9a1d153346db3cbc917d13d5ee846` | Yes; exact four files, both remote trees, modes and parent chain verified |

Altered Beast tree `b3d19b3f9e4c0f4999d10dfa21369e13d49cad8c` matches reviewed local commit `bde9e7028e57fc04d4deebf1a7d90ef9b9102d40`. Its common RTL and five-category timing checker were compared with the accepted Golden Axe build. Its eight official MRAs use three manual actions and a spare fourth LLAPI action for autofire.

CPS1 quiz-controls integration commit `1e350126ee123523fa6d81bd8ff801970137e915` has reviewed tree `1bb035d54148d48c1ebb7693ad789480cc0fbd08`, matching local commit `d269ff72706b5794d39bedaa8ac406d67f4bbe02`. All 17 changed files, their modes, the three upload commit trees and parent chain were verified before enabling this entry.

The previous CPS1 build [46328951227](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46328951227), source `a6f0ce491a87615779aba7b695fa8bbefad340aa`, passed its five timing gates. Publication review then found that the two upstream quiz MRAs would overwrite the existing four-answer corrections for Capcom World 2 and Quiz Tonosama 2. That source and its RBF are superseded for publication. The new candidate preserves those published MRA bytes after the established RBF-tag change and adds their two native-Hold header cases. It retains 29 upstream-exact MRAs, two provenance-recorded historical corrections and all 31 games. Nine four/six-action MRAs across six headers now use native B1 Hold in LLAPI; the remaining 22 retain spare BTN4. Other manual actions, SNAC Start x3 and USB fallback remain intact.

The actual generated menu/Quartus macros, all 31 profiles and both quizzes through the CPS1 CPU-input path passed directed regressions. The quiz bench uses an explicit CPU bus-reader stub; it does not execute game ROMs. The new workflow is dispatch-only, restricted to its candidate branch, and retains the shared Quartus lock. It requires complete finite nonnegative setup/hold/recovery/removal/pulse-width results, preserves the accepted seed's original STA and compilation log, and keeps negative-slack diagnostics only in the failed seed's folder. A new accepted FPGA build and SHA-bound receipt are required; the previous receipt cannot authorize this corrected source. See the candidate's `.github/cps1-enhanced2/README.md` and `MRA-PROVENANCE.json`.

The corrected-source CPS1 run [46340441218](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46340441218), at `1e350126ee123523fa6d81bd8ff801970137e915`, rejected seeds 1, 2 and 3 with setup margins of −0.606, −0.256 and −0.362 ns; all four other categories were positive. All 90 retained worst setup paths were in constrained 96 MHz SDRAM64 arbitration/address logic. The old a6f seed-2 diagnostic already shows the same path family; its accepted seed-3 original STA is unavailable. [Controller 46345182218](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46345182218) recorded `blocked_failed_run` for the exact failed source. No candidate RBF was uploaded or published.

The new bounded continuation keeps the corrected source HDL, constraints, all 31 MRAs and pinned toolchain byte-identical and explicitly reviews placement seeds **4, 5 and 6**. The source changes only its build range, accepted-seed package check, workflow name/branch guard and documentation. Installed integration `6c1a5c93eef9a1d153346db3cbc917d13d5ee846` has complete tree `11c57e5238e394e02bb225d1a535589b97c9e906`, matching reviewed local commit `0b0ea1844f0e2ee465460c0d3e2b1e221f63b288`. The support commit `4694532ffa42aa653ba148670ee0be3a0edd1799`, final workflow commit, parent chain, four changed files and modes were independently verified. Seeds 4–6 may also fail; all five finite nonnegative timing gates remain mandatory.

Altered Beast, 1944 and Pocket Gal retain their exact candidate objects, hashes, review digests, enabled flags and order from master `a2fc2e5e4283c55a0e2afe7d84c8074164a90085`. Only CPS1 receives a new source/workflow identity and explicit `reviewed_seeds: [4, 5, 6]`. No receipt or ledger entry is deleted, and the previous failed CPS1 commit is never retried. The new full commit has a separate ledger key.

1944 tree `7c79af5fe7c95cd400b2d8d109386ceac3184c70` matches reviewed local commit `ed6ba5887e5c5c36607b0bba2f1801318bdd317b`. The preparation reconstructs the exact previously accepted LLAPI 1.2 source before adding Enhanced 2.1 and the accepted SNAC Start x3 helper. The driver and mapper are unchanged. Directed tests cover Shot/Bomb, P1/P2, saved Hold/rate settings, the six SNAC modes, Start-first slow, release/reset/OSD, USB fallback, Sinden and the actual 1457-byte menu. The existing public MRA and `jt1944_llapi050` filename are preserved. The accepted seed-1 build [46335045228](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46335045228) passed all five timing categories. [Distribution run 46338245886](https://github.com/MiSTer-LLAPI/LLAPI_folder_MiSTer/actions/runs/46338245886) published its exact two payloads, and main `5b84bea40e26cd3b7ebe03879b5ee008211385f2` plus immutable index base `0539e30a5dfd1c6db0ca6dc00d9dd9b7408894eb` were verified. Hardware testing remains pending. The inherited unconstrained DB15 divider and incomplete external-I/O coverage were compared with the approved source and explicitly recorded; the five reported margins do not establish complete interface timing closure.

Pocket Gal is prepared from exact integration `1540c97b4d893781054a7953fa481fe2bd8e10aa`. Installed integration `793e8cc46060cfcc6aaa63f494be35c6e2aaaaf6` has reviewed tree `7677d231279005c733c065fbb6b3ca8b723645b4`, matching local commit `3c5d17c3af2b3446e54f5ee85b620b29092cd841`. All 18 changed files, modes, both upload trees and their parent chain were verified before enabling this entry. The three-patch replay preserves both previous patches, the mapper, CRT480I interface and SDCs. Seven source MRAs and all seven published launcher bytes are preserved after the established RBF-tag substitution. The public filename remains `jtpktgal_llapi20.rbf`.

The real LLAPI 1.2 DATA/E1/E2 protocol, two-player manual Shot/Trick, spare BTN4/BTN3 Hold, three cadences, Off, SNAC Start x3, USB fallback, release/state transitions, credits, repoll and Sinden/CRT480I isolation passed directed simulations. Pocket Gal receives no CPU-slow option. The queue requires the source-restore step plus the simulation, five-category compile/timing and generated-menu/package steps. A new accepted run and SHA-bound receipt are required; the accepted 2.0 run `45268039501` cannot authorize this 1.2 source. The workflow retains the exact accepted seed's raw STA, log and timing JSON; constraint coverage must be reviewed before publication and physical hardware testing remains pending. See the candidate's `.github/pktgal-enhanced2/README.md` and `PROVENANCE.json`.

Uploading reviewed files through the GitHub UI creates different commit identities. Confirm the whole remote tree or every changed file against the reviewed source before changing the candidate SHA in `queue.json`. The controller refuses a changed branch head. Workflow and MRA-manifest hashes remain pinned, and the default-branch workflow copy must match the candidate exactly.

Before preparing another core or repeating work, consult the existing project inventory requested by the user and compare it with source commits, accepted binaries and the actual Update All catalog. The user's GitHub.io reference URL remains unidentified after the recovered history and public repository metadata were checked; do not claim that specific site was consulted. This is a prior inventory check, not a second publication destination or a new approval requirement. Keep completed compatible cores unchanged.

The user reiterated on 2026-11-30 that timings must always be checked before Update All. Every publication requires all five complete, finite, nonnegative margins tied to the exact accepted seed, source SHA and run. A missing category, negative margin or NaN/Inf blocks publication even if the run's global status is successful.

## Activation and first runs

At the 2026-11-30 02:18 UTC review, no `schedule` event was visible in the repository's workflow-run history, despite the controller having been active since 00:02 UTC and five scheduled windows having passed. The earlier re-registration revision changed only the controller workflow's cron expression, from `7,37 * * * *` to `23,53 * * * *`, while retaining a 30-minute interval. The cause of the missing events has not been established; no actor fault or successful scheduled execution is claimed. A real `schedule` run must be observed before confirming the routine is firing, and the first new tick is not guaranteed. The Pocket Gal installation leaves that cron expression and controller code unchanged; install its workflow before the queue configuration and this README.

At 02:59 UTC, automatic approval review blocked a proposed Disable/Enable cycle before the disable confirmation. The dialog was cancelled and the controller remained active. The cycle was not performed and scheduled execution remains unconfirmed.

Repository-wide Actions was re-enabled after explicit confirmation. Dry-run [46325630430](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46325630430) checked the original CPS1-first order before the B4 regression was confirmed. The queue was briefly paused, reordered and re-enabled. Dry-run [46326509960](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326509960) then confirmed Altered Beast first. Apply [46326657922](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326657922) requested exactly one build: [Altered Beast 46326691011](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326691011), at the pinned commit. A requested or active build is not yet an accepted FPGA result.

The CPS1 workflow was separately paused during the corrected-source uploads and was re-enabled after its complete tree, default-branch workflow copy and queue configuration were verified. Apply [46328912388](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46328912388) accepted Altered Beast and dispatched [CPS1 46328951227](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46328951227) once. The accepted Altered Beast was then published through the existing source generator; [distribution run 46330743533](https://github.com/MiSTer-LLAPI/LLAPI_folder_MiSTer/actions/runs/46330743533) and the resulting main/index were verified. Its build receipt retains the original `publication: not_performed` field; that receipt is build evidence, while the later publication has its own evidence. 1944 has since been accepted and its publication/index verified as recorded above. The corrected quiz-controls CPS1 commit is a new queue identity; preserve prior receipts and do not dispatch duplicate builds.

1. Use the controller on master with `dry_run: true` for inspection. Scheduled ticks use apply mode; a manual `dry_run: false` applies one tick.
2. The declared `GITHUB_TOKEN` permissions are `actions: write` and `contents: write`. Repository rules must allow the separate `llapi-queue-state` ledger branch. No stored PAT is used.
3. Before dispatch, the controller adopts any existing exact run, checks the repository's active work and records a durable claim. No new build is sent if a ledger write fails or the dispatch result is uncertain.
4. Accepted Altered Beast and 1944 receipts remain valid, and Pocket Gal keeps its position and exact identity. After the installed new CPS1 tree, default-branch workflow and queue policy are verified, the controller may request that new CPS1 commit once, using the common Quartus slot and unchanged acceptance gates. The old failed commit remains blocked.
5. CPS1 builds and validates all 31 MRAs. The user's later 2026-11-30 request, “Pública tudo no updateall”, authorizes full 31/31 publication, including SF2 World Warrior, after technical acceptance. The explicit SHA-bound publication selection records that request. This supersedes the earlier publication deferral and does not claim a physical Final Fight or World Warrior test.

The four candidate workflows share `concurrency.group: jotego-llapi-quartus`, with cancellation disabled. The controller has its own concurrency group so it can inspect an active build. The controller checks all other active runs in this repository immediately before a dispatch. Older workflows do not yet use the common Quartus group: an operator must coordinate any legacy job started outside this controller. GitHub concurrency also allows only one pending run per group, so avoid pushing several additional candidate builds at once.

The inherited `compile-all.yaml` has a daily 01:00 UTC schedule and is called by non-draft PR checks. Its original cache check treats any new master commit as a reason to compile every eligible core for several FPGA targets. The added condition on its root `check_schedule` job permits all existing behavior in `jotego/jtcores`, but permits this full matrix in forks only for an explicit `workflow_dispatch`. All compilation and bundle jobs depend on that gate, so scheduled/PR/repository-dispatch invocations in this fork are skipped before core enumeration. The timing/build result logic itself is unchanged. A manual full-matrix build remains possible and must be coordinated separately from the LLAPI queue.

A normal push to master can also trigger the inherited beta checks, framework tests, Verilator/MRA lint and unit simulations if those workflows are enabled. They do not invoke the Quartus full-core matrix. They remain subject to their existing enabled/disabled settings; this installation does not re-enable them. The controller waits for other active repository runs before requesting its next core.

`workflow_dispatch` requires a workflow file on the default branch; the dispatch `ref` selects the candidate branch's workflow and source. Copying the four workflow definitions to master supplies this registration without moving candidate HDL there. Do not dispatch candidate workflows against master, where their support directories are intentionally absent. The 1944, corrected CPS1 and Pocket Gal workflows additionally guard the expected repository and candidate branch.

## Decisions and duplicate prevention

The controller evaluates enabled candidates in order. A candidate with an active run waits. A successful exact run proceeds to artifact verification. Failure, cancellation, missing acceptance evidence, a changed branch head or an uncertain dispatch stops progression. It never performs a blind rerun or changes placement seeds.

All run discovery matches workflow, branch and full commit SHA, regardless of whether the trigger was `push` or `workflow_dispatch`. Before a new dispatch, the controller writes a `dispatch_pending` claim into `.github/llapi-queue/state.json` on the separate `llapi-queue-state` branch. Optimistic content SHA checks prevent overwriting a competing ledger change. It checks the head and active runs again, then requests at most one dispatch. If the network response is ambiguous, that claim prevents a second request. Later ticks can adopt a run that becomes visible.

The ledger also preserves accepted or failed decisions if GitHub eventually removes run history. An existing ledger entry with no visible run requires manual reconciliation; it does not become an invitation to rebuild. Dry-run mode makes no API writes and does not persist its simulated decisions.

## Acceptance before ready_for_publication

The verifier requires all of the following:

- The exact reviewed commit succeeded in the expected workflow and attempt, and each named simulation, generated-menu and compilation/timing step succeeded.
- Exactly one unexpired candidate artifact and one unexpired reports artifact exist. Archive digests match GitHub metadata when available. Download redirects remove authentication before crossing to artifact storage.
- `timing-acceptance.json` reports acceptance with finite, nonnegative slack for **setup, hold, recovery, removal and minimum pulse width**. The accepted placement seed must belong to that candidate's exact reviewed policy. The default, or explicit `[1, 2, 3]`, applies to every candidate. Only `cps1-multiplayer-llapi12` may explicitly use `[4, 5, 6]`; no other seed set is accepted. The list must contain exact integers, never booleans or floats. These are bounded attempts in the reviewed source, with no automatic expansion or failed-run retries.
- `SHA256SUMS` covers every packaged file, and every file matches. There is one correctly named RBF larger than 1 MB.
- The candidate has exactly 31 CPS1 MRAs, 8 Altered Beast MRAs, 7 Pocket Gal MRAs or the one accepted public 1944 MRA. Replacing the packaged RBF tag with the source tag must reproduce the pinned SHA-256 of every source MRA. For 1944 both tags are already `jt1944_llapi050`, so the packaged MRA must remain byte-identical. This independently rejects changes to ROM definitions, headers, control metadata or other MRA bytes.
- Where present, `build-info.json` matches the integration commit, accepted seed and timing report.

The existing canonical candidate digest includes `reviewed_seeds` when specified, so a receipt is bound to that exact policy without changing the receipt schema. The receipt records the run URL and attempt, integration commit, review digest, artifact IDs and archive hashes, RBF hash, MRA count, seed and all timing margins. Its hardware-validation field remains `pending`. A timing-clean FPGA build and simulation evidence do not substitute for testing the physical controllers and display.

This workflow does **not** upload a release, update a distribution repository, modify HDL or generate new candidates. A publisher should consume the receipt and the exact artifact hashes, preserve the hardware-test status, and follow the approved distribution layout. The queue can proceed to the next enabled candidate after a receipt is recorded.

## Local inspection and verification

From the repository root:

```sh
python3 .github/llapi-queue/test_queue.py
python3 .github/llapi-queue/queue.py
```

The second command is read-only by default. Public source and run metadata may be inspected without a token, subject to GitHub's unauthenticated rate limit. Artifact downloads require authentication. Prefer applying a tick through the controller's manual Actions dispatch (`dry_run: false`), so state commits use that job's repository `GITHUB_TOKEN`.

An advanced local `--apply` also accepts an already authorized `GH_TOKEN` or `GITHUB_TOKEN` from the environment. A local PAT/OAuth token does **not** have the workflow recursion suppression of the job-issued `GITHUB_TOKEN`: its state-branch commits can generate push events. In the current workflow files, the all-branch beta check can match `llapi-queue-state` if enabled; master-only checks and candidate branch filters do not match. A new beta-check run appearing after the durable claim can make the second busy check stop and require manual reconciliation. Use the Actions controller for routine apply operations. Never paste a token into a command or file committed to the repository.

The offline suite covers push-run adoption, durable dispatch claims, network-uncertain dispatch, failed/cancelled commits, an occupied build slot, review head mismatch, sequential candidates, strict candidate-specific seed policies, artifact-seed mismatches, timing failures, MRA changes, damaged/unlisted package files, unsafe ZIP paths and authentication removal on artifact redirects. Synthetic test binaries are fixtures, not compiled cores.

## Recovery

For a failed core or failed gate, inspect the exact run and fix the cause before reviewing a new commit. Update the candidate SHA and any affected workflow/manifest digests on master. The ledger key includes the full commit, so a new reviewed commit has a separate decision history.

For `dispatch_pending` or `dispatch_unconfirmed` with no visible run, a maintainer must inspect all active/recent runs and the Actions suspension/permissions status. If a matching run exists, leave the claim for the next tick to reconcile. If it is certain no request created a run and the cause is resolved, remove only that candidate/SHA entry from the state file in a reviewed ledger edit. The next tick may then request it once. Do not clear uncertain claims merely because a run is slow to appear.

To pause the routine, disable `LLAPI reviewed build queue` in Actions, or disable the relevant queue entries. The routine's schedule is best-effort: GitHub may delay or drop scheduled jobs under load. Minutes 23/53 avoid the start of the hour; they do not provide a hard 30-minute service guarantee. Repository or account suspension can prevent the controller itself from running.

## References and project memory

- [GitHub: manually running a workflow and selecting a branch](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
- [GitHub: workflow events, schedules and default-branch requirements](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)
- [GitHub: GITHUB_TOKEN and workflow_dispatch triggering](https://docs.github.com/en/actions/concepts/security/github_token)
- [LLAPI continuation memory](https://docs.google.com/document/d/1Px4acIakJRO7LcC0XjAMWWmb77lx1_qU3zYg7aR2JII/edit)
