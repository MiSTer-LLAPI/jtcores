# Reviewed LLAPI build queue

This controller checks the reviewed queue at minutes **07 and 37 of every hour, UTC**. It can dispatch one build, wait for an existing build, or verify a completed candidate. It stops at `ready_for_publication`; publication and hardware testing remain separate actions.

The files are installed on the default `master` branch of `MiSTer-LLAPI/jtcores`. The core patches, HDL, MRAs and simulation support stay on their candidate branches. The fork's inherited full-build matrix is guarded so only an explicit manual request can run that matrix.

## Current reviewed queue

| Order | Candidate branch | Exact integration commit | Enabled |
| --- | --- | --- | --- |
| 1 | `test-altbeast-llapi12` | `d7efd5f29979f53c411a9d7983e761635ccf6ab8` | Yes; remote head and full tree verified |
| 2 | `test-cps1-multiplayer-llapi12` | `a6f0ce491a87615779aba7b695fa8bbefad340aa` | Yes; corrected Hold policy and full tree verified |

Altered Beast tree `b3d19b3f9e4c0f4999d10dfa21369e13d49cad8c` matches reviewed local commit `bde9e7028e57fc04d4deebf1a7d90ef9b9102d40`. Its common RTL and five-category timing checker were compared with the accepted Golden Axe build. Its eight official MRAs use three manual actions and a spare fourth LLAPI action for autofire.

Corrected CPS1 tree `a4d6b26799d28bc5cb30659be6c7059d1162bb47` matches reviewed local commit `c36bf9842bf901cf699684760feb5a1823e30e61`. The earlier candidate `664bebb524cb308188c30a7448278bec7d12d1af` was blocked before compilation after a directed simulation found that Hold could pulse B1 when a manual B4 action was pressed. The six-file correction keeps B4 independent: seven four/six-action MRAs use native B1 Hold in LLAPI, while the remaining 24 retain spare BTN4. Off, other manual actions, SNAC Start x3 and USB fallback remain intact. The actual generated menu and Quartus macros passed the integrated regression. See the candidate's `.github/cps1-enhanced2/README.md` for the precise policy.

Uploading reviewed files through the GitHub UI creates different commit identities. Confirm the whole remote tree or every changed file against the reviewed source before changing the candidate SHA in `queue.json`. The controller refuses a changed branch head. Workflow and MRA-manifest hashes remain pinned, and the default-branch workflow copy must match the candidate exactly.

## Activation and first runs

Repository-wide Actions was re-enabled after explicit confirmation. Dry-run [46325630430](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46325630430) checked the original CPS1-first order before the B4 regression was confirmed. The queue was briefly paused, reordered and re-enabled. Dry-run [46326509960](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326509960) then confirmed Altered Beast first. Apply [46326657922](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326657922) requested exactly one build: [Altered Beast 46326691011](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46326691011), at the pinned commit. A requested or active build is not yet an accepted FPGA result.

The CPS1 workflow was separately paused during the two corrected-source uploads. Re-enable it only after its complete tree, default-branch workflow copy and queue configuration have been verified. The corrected candidate stays second; do not start it separately while Altered Beast is pending.

1. Use the controller on master with `dry_run: true` for inspection. Scheduled ticks use apply mode; a manual `dry_run: false` applies one tick.
2. The declared `GITHUB_TOKEN` permissions are `actions: write` and `contents: write`. Repository rules must allow the separate `llapi-queue-state` ledger branch. No stored PAT is used.
3. Before dispatch, the controller adopts any existing exact run, checks the repository's active work and records a durable claim. No new build is sent if a ledger write fails or the dispatch result is uncertain.
4. After an accepted first result, the controller can proceed to the corrected CPS1 entry, using the common Quartus slot and unchanged acceptance gates.
5. CPS1 builds and validates all 31 MRAs. The historical physical-test condition for SF2 World Warrior still applies to publication. A separately reviewed publication may select the other thirty explicitly; `ready_for_publication` does not waive that condition.

The two candidate workflows share `concurrency.group: jotego-llapi-quartus`, with cancellation disabled. The controller has its own concurrency group so it can inspect an active build. The controller checks all other active runs in this repository immediately before a dispatch. Older workflows do not yet use the common Quartus group: an operator must coordinate any legacy job started outside this controller. GitHub concurrency also allows only one pending run per group, so avoid pushing several additional candidate builds at once.

The inherited `compile-all.yaml` has a daily 01:00 UTC schedule and is called by non-draft PR checks. Its original cache check treats any new master commit as a reason to compile every eligible core for several FPGA targets. The added condition on its root `check_schedule` job permits all existing behavior in `jotego/jtcores`, but permits this full matrix in forks only for an explicit `workflow_dispatch`. All compilation and bundle jobs depend on that gate, so scheduled/PR/repository-dispatch invocations in this fork are skipped before core enumeration. The timing/build result logic itself is unchanged. A manual full-matrix build remains possible and must be coordinated separately from the LLAPI queue.

A normal push to master can also trigger the inherited beta checks, framework tests, Verilator/MRA lint and unit simulations if those workflows are enabled. They do not invoke the Quartus full-core matrix. They remain subject to their existing enabled/disabled settings; this installation does not re-enable them. The controller waits for other active repository runs before requesting its next core.

`workflow_dispatch` requires a workflow file on the default branch; the dispatch `ref` selects the candidate branch's workflow and source. Copying the two workflow definitions to master supplies this registration without moving candidate HDL there. Do not dispatch either candidate workflow against master, where its support directory is intentionally absent.

## Decisions and duplicate prevention

The controller evaluates enabled candidates in order. A candidate with an active run waits. A successful exact run proceeds to artifact verification. Failure, cancellation, missing acceptance evidence, a changed branch head or an uncertain dispatch stops progression. It never performs a blind rerun or changes placement seeds.

All run discovery matches workflow, branch and full commit SHA, regardless of whether the trigger was `push` or `workflow_dispatch`. Before a new dispatch, the controller writes a `dispatch_pending` claim into `.github/llapi-queue/state.json` on the separate `llapi-queue-state` branch. Optimistic content SHA checks prevent overwriting a competing ledger change. It checks the head and active runs again, then requests at most one dispatch. If the network response is ambiguous, that claim prevents a second request. Later ticks can adopt a run that becomes visible.

The ledger also preserves accepted or failed decisions if GitHub eventually removes run history. An existing ledger entry with no visible run requires manual reconciliation; it does not become an invitation to rebuild. Dry-run mode makes no API writes and does not persist its simulated decisions.

## Acceptance before ready_for_publication

The verifier requires all of the following:

- The exact reviewed commit succeeded in the expected workflow and attempt, and each named simulation, generated-menu and compilation/timing step succeeded.
- Exactly one unexpired candidate artifact and one unexpired reports artifact exist. Archive digests match GitHub metadata when available. Download redirects remove authentication before crossing to artifact storage.
- `timing-acceptance.json` reports acceptance with finite, nonnegative slack for **setup, hold, recovery, removal and minimum pulse width**. The accepted placement seed is 1, 2 or 3. These are the existing build scripts' reviewed attempts, not new automated retries.
- `SHA256SUMS` covers every packaged file, and every file matches. There is one correctly named RBF larger than 1 MB.
- The candidate has exactly 31 CPS1 MRAs or 8 Altered Beast MRAs. Replacing the packaged RBF tag with the source tag must reproduce the SHA-256 of each official source MRA. This independently rejects changes to ROM definitions, headers, control metadata or other MRA bytes.
- Where present, `build-info.json` matches the integration commit, accepted seed and timing report.

The receipt records the run URL and attempt, integration commit, review digest, artifact IDs and archive hashes, RBF hash, MRA count, seed and all timing margins. Its hardware-validation field remains `pending`. A timing-clean FPGA build and simulation evidence do not substitute for testing the physical controllers and display.

This workflow does **not** upload a release, update a distribution repository, modify HDL or generate new candidates. A publisher should consume the receipt and the exact artifact hashes, preserve the hardware-test status, and follow the approved distribution layout. The queue can proceed to the next enabled candidate after a receipt is recorded.

## Local inspection and verification

From the repository root:

```sh
python3 .github/llapi-queue/test_queue.py
python3 .github/llapi-queue/queue.py
```

The second command is read-only by default. Public source and run metadata may be inspected without a token, subject to GitHub's unauthenticated rate limit. Artifact downloads require authentication. Prefer applying a tick through the controller's manual Actions dispatch (`dry_run: false`), so state commits use that job's repository `GITHUB_TOKEN`.

An advanced local `--apply` also accepts an already authorized `GH_TOKEN` or `GITHUB_TOKEN` from the environment. A local PAT/OAuth token does **not** have the workflow recursion suppression of the job-issued `GITHUB_TOKEN`: its state-branch commits can generate push events. In the current workflow files, the all-branch beta check can match `llapi-queue-state` if enabled; master-only checks and candidate branch filters do not match. A new beta-check run appearing after the durable claim can make the second busy check stop and require manual reconciliation. Use the Actions controller for routine apply operations. Never paste a token into a command or file committed to the repository.

The offline suite covers push-run adoption, durable dispatch claims, network-uncertain dispatch, failed/cancelled commits, an occupied build slot, review head mismatch, sequential candidates, timing failures, MRA changes, damaged/unlisted package files, unsafe ZIP paths and authentication removal on artifact redirects. Synthetic test binaries are fixtures, not compiled cores.

## Recovery

For a failed core or failed gate, inspect the exact run and fix the cause before reviewing a new commit. Update the candidate SHA and any affected workflow/manifest digests on master. The ledger key includes the full commit, so a new reviewed commit has a separate decision history.

For `dispatch_pending` or `dispatch_unconfirmed` with no visible run, a maintainer must inspect all active/recent runs and the Actions suspension/permissions status. If a matching run exists, leave the claim for the next tick to reconcile. If it is certain no request created a run and the cause is resolved, remove only that candidate/SHA entry from the state file in a reviewed ledger edit. The next tick may then request it once. Do not clear uncertain claims merely because a run is slow to appear.

To pause the routine, disable `LLAPI reviewed build queue` in Actions, or disable the relevant queue entries. The routine's schedule is best-effort: GitHub may delay or drop scheduled jobs under load. Minutes 07/37 avoid the start of the hour; they do not provide a hard 30-minute service guarantee. Repository or account suspension can prevent the controller itself from running.

## References and project memory

- [GitHub: manually running a workflow and selecting a branch](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
- [GitHub: workflow events, schedules and default-branch requirements](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows)
- [GitHub: GITHUB_TOKEN and workflow_dispatch triggering](https://docs.github.com/en/actions/concepts/security/github_token)
- [LLAPI continuation memory](https://docs.google.com/document/d/1Px4acIakJRO7LcC0XjAMWWmb77lx1_qU3zYg7aR2JII/edit)
