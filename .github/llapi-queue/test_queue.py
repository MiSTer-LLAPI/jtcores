"""Offline tests for duplicate dispatches and false artifact acceptance."""
import copy
import importlib.util
import io
import json
from pathlib import Path
from types import SimpleNamespace
import unittest
import urllib.request
import zipfile

spec = importlib.util.spec_from_file_location("llapi_queue", Path(__file__).with_name("queue.py"))
q = importlib.util.module_from_spec(spec)
spec.loader.exec_module(q)


class FakeAPI:
    def __init__(self, item):
        self.item = item
        self.head_sha = item["sha"]
        self.existing = []
        self.active = []
        self.events = []
        self.dispatch_error = False

    def head(self, branch):
        return self.head_sha

    def content(self, path, ref):
        return b"reviewed workflow\n", "blob"

    def runs(self, item):
        return self.existing

    def busy(self, controller):
        return self.active

    def get(self, path):
        return {"state": "active"}

    def write_state(self, config, state, blob_sha):
        self.events.append(("state", copy.deepcopy(state)))
        return "new-blob"

    def dispatch(self, item):
        self.events.append(("dispatch", item["sha"]))
        if self.dispatch_error:
            raise q.APIError("POST", "/dispatches", 403)


class ControllerTests(unittest.TestCase):
    def setUp(self):
        self.config = json.loads(Path(__file__).with_name("queue.json").read_text())
        self.config["candidates"] = [self.config["candidates"][0]]
        self.item = self.config["candidates"][0]
        self.item["workflow_sha256"] = q.digest(b"reviewed workflow\n")
        self.api = FakeAPI(self.item)
        self.state = {"version": 1, "candidates": {}}

    def run_tick(self, apply=True, verifier=lambda *_: {"gate": "verified"}):
        return q.process(self.api, self.config, self.state, None, apply, verifier)

    def run_record(self, conclusion="success", status="completed", event="push"):
        return {"id": 123, "run_attempt": 1, "html_url": "https://github.com/run/123",
                "head_sha": self.item["sha"], "head_branch": self.item["branch"],
                "path": ".github/workflows/" + self.item["workflow"],
                "status": status, "conclusion": conclusion, "event": event}

    def test_dry_run_does_not_write_or_dispatch(self):
        self.assertIn("would dispatch", self.run_tick(False)[0])
        self.assertEqual(self.api.events, [])
        self.assertEqual(self.state["candidates"], {})

    def test_claim_precedes_dispatch_and_prevents_second_dispatch(self):
        self.run_tick()
        self.assertEqual([event[0] for event in self.api.events], ["state", "dispatch", "state"])
        first_record = next(iter(self.api.events[0][1]["candidates"].values()))
        self.assertEqual(first_record["status"], "dispatch_pending")
        self.run_tick()
        self.assertEqual(sum(event[0] == "dispatch" for event in self.api.events), 1)

    def test_push_run_is_adopted_and_never_dispatched_again(self):
        self.api.existing = [self.run_record()]
        calls = []
        self.run_tick(verifier=lambda *_: calls.append("verify") or {"gate": "verified"})
        self.run_tick(verifier=lambda *_: self.fail("Receipt should not be reverified"))
        self.assertEqual(calls, ["verify"])
        self.assertFalse(any(event[0] == "dispatch" for event in self.api.events))
        self.assertEqual(next(iter(self.state["candidates"].values()))["status"], "ready_for_publication")

    def test_active_push_waits(self):
        self.api.existing = [self.run_record(None, "in_progress")]
        self.assertIn("existing run active", self.run_tick()[0])
        self.assertEqual(self.api.events, [])

    def test_failure_or_cancel_never_retries(self):
        for conclusion in ("failure", "cancelled", "timed_out"):
            self.api.existing = [self.run_record(conclusion)]
            self.run_tick()
            self.assertFalse(any(event[0] == "dispatch" for event in self.api.events))
            self.assertEqual(next(iter(self.state["candidates"].values()))["status"], "blocked_failed_run")

    def test_unconfirmed_dispatch_is_not_repeated(self):
        self.api.dispatch_error = True
        self.run_tick()
        self.run_tick()
        self.assertEqual(sum(event[0] == "dispatch" for event in self.api.events), 1)
        self.assertEqual(next(iter(self.state["candidates"].values()))["status"], "dispatch_unconfirmed")

    def test_busy_legacy_workflow_or_wrong_commit_blocks_dispatch(self):
        self.api.active = [{"id": 999}]
        self.assertIn("repository busy", self.run_tick()[0])
        self.api.active = []
        self.api.head_sha = "0" * 40
        self.assertIn("awaiting exact", self.run_tick()[0])
        self.assertEqual(self.api.events, [])

    def test_acceptance_failure_is_durable(self):
        self.api.existing = [self.run_record()]
        def reject(*_):
            raise ValueError("bad timing")
        self.run_tick(verifier=reject)
        self.run_tick(verifier=lambda *_: self.fail("Failed acceptance must await review"))
        self.assertEqual(next(iter(self.state["candidates"].values()))["status"], "blocked_acceptance")

    def test_second_candidate_only_starts_after_first_is_verified(self):
        second = {**self.item, "id": "second-candidate", "sha": "b" * 40}
        self.config["candidates"].append(second)
        first_run = self.run_record()
        self.api.head = lambda branch: self.item["sha"]  # Second branch not published yet.
        self.api.runs = lambda item: [first_run] if item["id"] == self.item["id"] else []
        self.run_tick()
        self.assertFalse(any(event[0] == "dispatch" for event in self.api.events))
        self.api.head = lambda branch: self.item["sha"] if branch == self.item["branch"] else second["sha"]
        second["branch"] = "test-second"
        self.run_tick()
        self.assertEqual([event[1] for event in self.api.events if event[0] == "dispatch"], [second["sha"]])

    def test_api_layer_blocks_mutations_in_dry_run(self):
        with self.assertRaisesRegex(ValueError, "Dry run forbids"):
            q.GitHub("unused").request("POST", "/repos/MiSTer-LLAPI/jtcores/actions/workflows/x/dispatches", {})


class SeedPolicyTests(unittest.TestCase):
    def setUp(self):
        self.config = json.loads(Path(__file__).with_name("queue.json").read_text())

    def test_default_and_explicit_original_window_remain_valid_for_every_candidate(self):
        for item in self.config["candidates"]:
            with self.subTest(candidate=item["id"]):
                original = {key: value for key, value in item.items() if key != "reviewed_seeds"}
                self.assertEqual(q.reviewed_seeds(original), [1, 2, 3])
                original["reviewed_seeds"] = [1, 2, 3]
                self.assertEqual(q.reviewed_seeds(original), [1, 2, 3])

    def test_continuation_window_is_only_for_explicit_cps1(self):
        for item in self.config["candidates"]:
            with self.subTest(candidate=item["id"]):
                item["reviewed_seeds"] = [4, 5, 6]
                if item["id"] == "cps1-multiplayer-llapi12":
                    self.assertEqual(q.reviewed_seeds(item), [4, 5, 6])
                else:
                    with self.assertRaises(ValueError):
                        q.reviewed_seeds(item)

    def test_malformed_or_other_seed_plans_fail_config_validation(self):
        cps1 = next(item for item in self.config["candidates"]
                    if item["id"] == "cps1-multiplayer-llapi12")
        bad = (None, "4,5,6", (1, 2, 3), [], [True, 2, 3], [4, 5, True],
               [4.0, 5, 6], [1, 2], [4, 5, 5], [3, 2, 1], [1, 2, 3, 4, 5, 6], [7, 8, 9])
        for value in bad:
            with self.subTest(policy=value):
                cps1["reviewed_seeds"] = value
                with self.assertRaises(ValueError):
                    q.validate_config(self.config)

    def test_explicit_cps1_window_passes_config_validation(self):
        cps1 = next(item for item in self.config["candidates"]
                    if item["id"] == "cps1-multiplayer-llapi12")
        cps1["reviewed_seeds"] = [4, 5, 6]
        q.validate_config(self.config)


class ArtifactTests(unittest.TestCase):
    def setUp(self):
        original = b"<misterrom><rbf>oldcore</rbf><setname>game</setname></misterrom>\n"
        self.manifest = (q.digest(original) + "  mra/Game.mra\n").encode()
        self.item = {"mra_manifest_sha256": q.digest(self.manifest), "mra_count": 1,
                     "packaged_rbf": "newcore", "source_rbf": "oldcore", "sha": "a" * 40}
        self.package = {"_Arcade/cores/newcore.rbf": b"\x01" * 1_000_001,
                        "_Arcade/Game.mra": original.replace(b"oldcore", b"newcore")}
        self.reports = {"timing-acceptance.json": q.canonical(
            {"accepted": True, "worst_slack_ns": {name: 0.1 for name in q.CATEGORIES}}),
            "accepted-seed.txt": b"2\n"}
        self.rehash()

    def rehash(self):
        self.package["SHA256SUMS"] = "".join(q.digest(data) + "  " + name + "\n"
            for name, data in self.package.items() if name != "SHA256SUMS").encode()

    def validate(self):
        return q.validate_payloads(self.item, self.package, self.reports, self.manifest)

    def test_all_five_categories_and_exact_mra_bytes_pass(self):
        self.assertEqual(self.validate()["mra_count"], 1)

    def test_negative_nan_and_missing_timing_each_fail(self):
        for bad in (-0.001, float("nan"), "0.1"):
            values = {name: 0.1 for name in q.CATEGORIES}
            values["hold"] = bad
            self.reports["timing-acceptance.json"] = q.canonical({"accepted": True, "worst_slack_ns": values})
            with self.assertRaises(ValueError):
                self.validate()
        values.pop("hold")
        self.reports["timing-acceptance.json"] = q.canonical({"accepted": True, "worst_slack_ns": values})
        with self.assertRaises(ValueError):
            self.validate()

    def test_mra_rom_change_fails_even_with_new_package_checksums(self):
        self.package["_Arcade/Game.mra"] = self.package["_Arcade/Game.mra"].replace(b">game<", b">other<")
        self.rehash()
        with self.assertRaisesRegex(ValueError, "MRA changed beyond"):
            self.validate()

    def test_corrupted_binary_and_unlisted_file_fail(self):
        self.package["_Arcade/cores/newcore.rbf"] += b"corrupt"
        with self.assertRaisesRegex(ValueError, "checksum mismatch"):
            self.validate()
        self.rehash()
        self.package["_Arcade/unlisted.mra"] = b"unlisted"
        with self.assertRaisesRegex(ValueError, "cover every"):
            self.validate()

    def test_unreviewed_seed_fails(self):
        self.reports["accepted-seed.txt"] = b"5\n"
        with self.assertRaisesRegex(ValueError, "Unreviewed"):
            self.validate()

    def test_cps1_artifact_must_match_its_explicit_seed_window(self):
        self.item.update(id="cps1-multiplayer-llapi12", reviewed_seeds=[4, 5, 6])
        for seed in (4, 5, 6):
            self.reports["accepted-seed.txt"] = f"{seed}\n".encode()
            self.assertEqual(self.validate()["accepted_seed"], seed)
        for seed in (1, 2, 3, 7):
            self.reports["accepted-seed.txt"] = f"{seed}\n".encode()
            with self.assertRaisesRegex(ValueError, "Unreviewed"):
                self.validate()

    def test_extended_seed_window_keeps_negative_timing_blocked(self):
        self.item.update(id="cps1-multiplayer-llapi12", reviewed_seeds=[4, 5, 6])
        self.reports["accepted-seed.txt"] = b"5\n"
        values = {name: 0.1 for name in q.CATEGORIES}
        values["setup"] = -0.001
        self.reports["timing-acceptance.json"] = q.canonical({"accepted": True, "worst_slack_ns": values})
        with self.assertRaisesRegex(ValueError, "Negative"):
            self.validate()

    def test_zip_traversal_fails_without_extracting(self):
        data = io.BytesIO()
        with zipfile.ZipFile(data, "w") as archive:
            archive.writestr("../outside", b"no")
        with self.assertRaisesRegex(ValueError, "Unsafe"):
            q.unpack(data.getvalue())

    def test_cross_host_artifact_redirect_drops_token(self):
        request = urllib.request.Request("https://api.github.com/artifact", headers={"Authorization": "Bearer unused"})
        redirect = q.SafeRedirect().redirect_request(request, None, 302, "", {}, "https://storage.example/artifact.zip")
        self.assertIsNone(redirect.get_header("Authorization"))

    def test_success_without_required_job_steps_is_rejected(self):
        item = {**self.item, "workflow": "build.yml", "required_steps": ["Simulation", "Timing", "Menu"]}
        run = {"id": 1, "head_sha": item["sha"], "conclusion": "success",
               "path": ".github/workflows/build.yml"}
        api = SimpleNamespace(pages=lambda *_: [{"steps": [{"name": "Timing", "conclusion": "success"}]}])
        with self.assertRaisesRegex(ValueError, "Required simulation/menu/timing"):
            q.verify_run(api, item, run)

    def test_expired_successful_artifact_is_rejected(self):
        item = {**self.item, "workflow": "build.yml", "required_steps": ["Gates"],
                "candidate_artifact": "candidate", "reports_artifact": "reports"}
        run = {"id": 1, "head_sha": item["sha"], "conclusion": "success",
               "path": ".github/workflows/build.yml"}
        def pages(path, field):
            if field == "jobs":
                return [{"steps": [{"name": "Gates", "conclusion": "success"}]}]
            return [{"id": 1, "name": "candidate", "expired": True}]
        with self.assertRaisesRegex(ValueError, "expired candidate"):
            q.verify_run(SimpleNamespace(pages=pages), item, run)


if __name__ == "__main__":
    unittest.main(verbosity=2)
