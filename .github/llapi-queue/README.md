# Reviewed LLAPI build queue

This controller checks the reviewed queue at minutes **07 and 37 of every hour, UTC**. It can dispatch one build, wait for an existing build, or verify a completed candidate. It stops at `ready_for_publication`; publication and hardware testing remain separate actions.

The files are intended for `MiSTer-LLAPI/jtcores`, default branch `master`. The queue implementation is based on master `8901deda0e7f0d4181d6473fc0789c488078e52d`. The controller, copies of two build workflow files and a narrow guard on the inherited full-build workflow are installed on master. The core patches, HDL, MRAs and simulation support stay on their respective candidate branches.

## Current reviewed queue

| Order | Candidate branch | Exact integration commit | Enabled |
| --- | --- | --- | --- |
| 1 | `test-altbeast-llapi12` | `d7efd5f29979f53c411a9d7983e761635ccf6ab8` | Yes; remote head and full tree verified |
| 2 | `test-cps1-multiplayer-llapi12` | `664bebb524cb308188c30a7448278bec7d12d1af` | No; blocked by confirmed LLAPI Hold/B4 interference in four/six-action profiles |

Both entries pin confirmed remote commits. A targeted regression on 29 November confirmed that the current CPS1 candidate, with Hold enabled, can pulse B1 while the user presses the manual B4 action in four/six-action games. CPS1 is disabled until that policy is corrected and verified; it must not be compiled or published as accepted. Altered Beast moves first because its fourth LLAPI action is intentionally dedicated to autofire, while Punch/Kick/Jump remain manual. This queue change does not relax any acceptance condition.

The repository-wide Actions suspension has been cleared with explicit authorization. Manual dry-run [46325630430](https://github.com/MiSTer-LLAPI/jtcores/actions/runs/46325630430) succeeded against the prior order, before the CPS1 regression was confirmed. A new dry-run must inspect the current order before apply. The controller workflow was temporarily disabled while this correction was prepared.

The CPS1 complete tree (`7c929758efe508fa8a56553669cd1cd17087577b`) is identical to reviewed local commit `7b1aa57e3aeff7750a87cd7a0cae53380b07a2e7`; its only change from parent `41fc38cdcdab2ce5ce55cd7dec217dc883df8f3e` is the shared concurrency group. The Altered Beast complete tree (`b3d19b3f9e4c0f4999d10dfa21369e13d49cad8c`) is identical to reviewed local commit `bde9e7028e57fc04d4deebf1a7d90ef9b9102d40`, with exactly the reviewed 15 changed files over `acced8b322c1b0a67dcaeb1fbab35cbc39adb90b`.

Uploading the same files through GitHub's browser UI creates different commit identities. After each upload, confirm that the remote tree or every candidate file matches the reviewed source, then update the corresponding `sha` in `queue.json` to the exact remote branch head and record that installed SHA in this table. Retain the workflow and MRA-manifest hashes only if their bytes still match. Keep Actions paused until the installed queue pins those confirmed remote commits. The controller deliberately refuses a branch whose head differs from its configured SHA.

The configuration pins the workflow file hash, official MRA manifest hash, expected artifact names, RBF name, MRA count and required successful simulation/menu/timing steps. It never silently adopts a newer branch commit. A new source change requires a reviewed queue update.

## Installation status and first builds

1. Keep Actions paused until the controller files and exact queue configuration have been installed and checked. A repository maintainer must then re-enable Actions if the fork banner says workflows are suspended due to usage. A workflow API state of `active` does not prove this repository-level block is cleared. This controller does not change that setting or use another repository to work around it.
2. The four workflow files are already installed on master in commit `c7e863f1dc7477442cf51fc683b181dd431e525c`: `llapi-queue.yml`, `cps1-enhanced-2-1.yml`, `altered-beast-enhanced-2-1.yml` and the fork guard in `compile-all.yaml`. Their bytes were independently verified against review. Install the complete `.github/llapi-queue/` directory, then verify its final remote contents before enabling Actions. The two candidate workflow copies must remain byte-identical to the versions reviewed in `queue.json`. Do not merge the candidate branches wholesale into master.
3. Allow this workflow's `GITHUB_TOKEN` the declared `actions: write` and `contents: write` permissions. It uses the token supplied by GitHub; no PAT or secret is committed. Repository rules must allow creation and updates of `llapi-queue-state` for the durable decision ledger. If a ledger update is refused, no new build is dispatched.
4. Both reviewed candidate branches have already been published and their complete remote trees verified, as listed above. Check for an exact commit's existing run before any manual candidate dispatch. The controller adopts push-triggered runs and will not duplicate them.
5. Once installation is complete and Actions is enabled, run the controller manually with `dry_run: true` to inspect the queue. Scheduled ticks use apply mode automatically. A manual controller run with `dry_run: false` also applies one tick. Run the controller on master; run candidate workflows only on their listed test branches.
6. Only Altered Beast is currently enabled. CPS1 remains disabled pending the confirmed Hold/B4 regression fix and a review of the corrected commit. When a corrected CPS1 candidate is enabled, keep it after Altered Beast and let the controller verify the first result before advancing. Avoid dispatching either candidate separately; the controller manages the sequence and common Quartus slot.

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
