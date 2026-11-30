#!/usr/bin/env python3
"""Inspect reviewed commits, verify completed artifacts, and dispatch one build.

Default is read-only. --apply enables a durable dispatch claim and one dispatch.
This controller never publishes binaries or retries a failed commit automatically.
"""
import argparse
import base64
import hashlib
import io
import json
import math
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from datetime import datetime, timezone

REPOSITORY = "MiSTer-LLAPI/jtcores"
CATEGORIES = {"setup", "hold", "recovery", "removal", "minimum pulse width"}
ACTIVE = {"queued", "in_progress", "waiting", "pending", "requested"}
MAX_ARCHIVE = 256 * 1024 * 1024
MAX_EXPANDED = 512 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def stamp():
    return datetime.now(timezone.utc).isoformat()


def canonical(value):
    return (json.dumps(value, indent=2, sort_keys=True) + "\n").encode()


def reviewed_seeds(item):
    seeds = item.get("reviewed_seeds", [1, 2, 3])
    require(type(seeds) is list and all(type(seed) is int for seed in seeds),
            "Placement seed policy must be a list of exact integers")
    require(seeds == [1, 2, 3]
            or (item.get("id") == "cps1-multiplayer-llapi12" and seeds == [4, 5, 6]),
            "Unreviewed placement seed policy")
    return seeds


class APIError(RuntimeError):
    def __init__(self, method, path, status):
        super().__init__(f"GitHub {method} {path.split('?')[0]} returned HTTP {status}")
        self.status = status


class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, newurl):
        require(urllib.parse.urlsplit(newurl).scheme == "https", "Non-HTTPS artifact redirect")
        result = super().redirect_request(request, fp, code, msg, headers, newurl)
        if urllib.parse.urlsplit(request.full_url).netloc != urllib.parse.urlsplit(newurl).netloc:
            result.remove_header("Authorization")
        return result


class GitHub:
    def __init__(self, token, apply=False):
        self.token = token
        self.apply = apply
        self.prefix = f"/repos/{REPOSITORY}"
        self.opener = urllib.request.build_opener(SafeRedirect())

    def request(self, method, path, body=None, binary=False):
        require(path == self.prefix or path.startswith(self.prefix + "/"), "Request outside the configured repository")
        require(method == "GET" or self.apply, "Dry run forbids API writes")
        headers = {"Accept": "application/vnd.github+json", "User-Agent": "llapi-reviewed-queue",
                   "X-GitHub-Api-Version": "2022-11-28"}
        if self.token:
            headers["Authorization"] = "Bearer " + self.token
        payload = None if body is None else canonical(body)
        if payload is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request("https://api.github.com" + path, data=payload,
                                         headers=headers, method=method)
        try:
            with self.opener.open(request, timeout=90) as response:
                data = response.read(MAX_ARCHIVE + 1 if binary else 16 * 1024 * 1024 + 1)
        except urllib.error.HTTPError as error:
            raise APIError(method, path, error.code) from None
        except urllib.error.URLError:
            raise RuntimeError(f"GitHub {method} {path.split('?')[0]} transport failure") from None
        require(len(data) <= (MAX_ARCHIVE if binary else 16 * 1024 * 1024), "Response too large")
        return data if binary else (json.loads(data) if data else None)

    def get(self, path, params=None):
        query = "?" + urllib.parse.urlencode(params) if params else ""
        return self.request("GET", self.prefix + path + query)

    def pages(self, path, field, params=None):
        values = []
        for page in range(1, 21):
            result = self.get(path, {**(params or {}), "per_page": 100, "page": page})
            values.extend(result[field])
            if len(values) >= result["total_count"]:
                return values
            require(len(result[field]) == 100, "Incomplete GitHub pagination; refusing to dispatch")
        raise ValueError("GitHub pagination limit reached; manual review required")

    def content(self, path, ref):
        obj = self.get("/contents/" + urllib.parse.quote(path, safe="/"), {"ref": ref})
        require(obj.get("type") == "file" and obj.get("encoding") == "base64", "Expected a source file")
        return base64.b64decode(obj["content"]), obj["sha"]

    def head(self, branch):
        return self.get("/git/ref/heads/" + urllib.parse.quote(branch, safe=""))["object"]["sha"]

    def runs(self, item):
        runs = self.pages("/actions/workflows/" + item["workflow"] + "/runs", "workflow_runs",
                          {"branch": item["branch"], "head_sha": item["sha"]})
        return sorted((run for run in runs if run["head_sha"] == item["sha"]
                       and run["head_branch"] == item["branch"]),
                      key=lambda run: (run["id"], run.get("run_attempt", 1)), reverse=True)

    def busy(self, controller):
        runs = {}
        for status in sorted(ACTIVE):
            for run in self.pages("/actions/runs", "workflow_runs", {"status": status}):
                if run["path"].split("@", 1)[0] != ".github/workflows/" + controller:
                    runs[run["id"]] = run
        return list(runs.values())

    def write_state(self, config, state, blob_sha):
        branch = config["state_branch"]
        try:
            self.head(branch)
        except APIError as error:
            if error.status != 404:
                raise
            self.request("POST", self.prefix + "/git/refs",
                         {"ref": "refs/heads/" + branch, "sha": self.head(config["default_branch"])})
        body = {"message": "Record LLAPI queue decision", "branch": branch,
                "content": base64.b64encode(canonical(state)).decode()}
        if blob_sha:
            body["sha"] = blob_sha
        result = self.request("PUT", self.prefix + "/contents/" + config["state_path"], body)
        return result["content"]["sha"]

    def dispatch(self, item):
        return self.request("POST", self.prefix + "/actions/workflows/" + item["workflow"] + "/dispatches",
                            {"ref": item["branch"]})


def load_state(api, config):
    try:
        data, blob_sha = api.content(config["state_path"], config["state_branch"])
        state = json.loads(data)
        require(state.get("version") == 1 and isinstance(state.get("candidates"), dict), "Invalid queue state")
        return state, blob_sha
    except APIError as error:
        if error.status != 404:
            raise
        return {"version": 1, "candidates": {}}, None


def validate_config(config):
    require(config.get("version") == 1 and config.get("repository") == REPOSITORY, "Unexpected queue repository/version")
    require(config.get("default_branch") == "master", "Unexpected default branch")
    require(config.get("state_branch") == "llapi-queue-state", "Unexpected state branch")
    require(config.get("state_path") == ".github/llapi-queue/state.json", "Unexpected state path")
    require(config.get("controller_workflow") == "llapi-queue.yml", "Unexpected controller workflow")
    ids = set()
    for item in config["candidates"]:
        require(item["id"] not in ids, "Duplicate queue candidate")
        ids.add(item["id"])
        require(type(item["enabled"]) is bool, "enabled must be boolean")
        require(re.fullmatch(r"[0-9a-f]{40}", item["sha"]), "Candidate must pin a full commit SHA")
        reviewed_seeds(item)
        for key in ("workflow_sha256", "mra_manifest_sha256"):
            require(re.fullmatch(r"[0-9a-f]{64}", item[key]), "Invalid review digest: " + key)
        require(re.fullmatch(r"[a-z0-9-]+\.yml", item["workflow"]), "Invalid workflow filename")
        require(item["mra_count"] > 0 and item["required_steps"], "Missing acceptance gates")


def unpack(data):
    result = {}
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        require(sum(info.file_size for info in archive.infolist()) <= MAX_EXPANDED, "Expanded artifact too large")
        for info in archive.infolist():
            name = info.filename
            path = PurePosixPath(name)
            require(not path.is_absolute() and ".." not in path.parts and "\\" not in name,
                    "Unsafe artifact path")
            require(not stat.S_ISLNK(info.external_attr >> 16), "Artifact contains a symlink")
            if info.is_dir():
                continue
            require(name == path.as_posix() and name not in result, "Ambiguous artifact filename")
            require(info.file_size <= MAX_ARCHIVE, "Artifact member too large")
            result[name] = archive.read(info)
    return result


def sums(data):
    result = {}
    for line in data.decode("utf-8").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", line)
        require(match is not None, "Malformed SHA256SUMS")
        expected, name = match.groups()
        require(name not in result, "Duplicate checksum path")
        result[name] = expected
    return result


def one_file(files, basename):
    names = [name for name in files if PurePosixPath(name).name == basename]
    require(len(names) == 1, "Expected one " + basename)
    return files[names[0]]


def validate_payloads(item, package, reports, source_manifest):
    """Verify bytes independently of the package workflow's exit status."""
    require(digest(source_manifest) == item["mra_manifest_sha256"], "Source MRA manifest differs from review")
    original = {}
    for name, checksum in sums(source_manifest).items():
        basename = PurePosixPath(name).name
        require(basename not in original, "Ambiguous source MRA basename")
        original[basename] = checksum
    require(len(original) == item["mra_count"], "Unexpected source MRA count")
    timing = json.loads(one_file(reports, "timing-acceptance.json"))
    require(isinstance(timing, dict), "Timing acceptance must be an object")
    values = timing.get("worst_slack_ns", {})
    require(isinstance(values, dict) and timing.get("accepted") is True
            and CATEGORIES <= values.keys(), "Timing acceptance missing")
    require(all(type(value) in (int, float) and math.isfinite(value) and value >= 0
                for value in values.values()), "Negative, nonfinite or malformed timing slack")
    seed = one_file(reports, "accepted-seed.txt").decode().strip()
    require(seed in {str(value) for value in reviewed_seeds(item)}, "Unreviewed placement seed")
    require("SHA256SUMS" in package, "Package SHA256SUMS missing at archive root")
    checksums = sums(package["SHA256SUMS"])
    require(set(checksums) == set(package) - {"SHA256SUMS"}, "Checksum manifest does not cover every package file")
    for name, checksum in checksums.items():
        require(digest(package[name]) == checksum, "Package checksum mismatch: " + name)
    rbf_name = "_Arcade/cores/" + item["packaged_rbf"] + ".rbf"
    require([name for name in package if name.lower().endswith(".rbf")] == [rbf_name], "Unexpected RBF filename/count")
    require(len(package[rbf_name]) > 1_000_000, "Truncated or implausibly small RBF")
    mras = {PurePosixPath(name).name: data for name, data in package.items() if name.lower().endswith(".mra")}
    require(all(name.startswith("_Arcade/") for name in package if name.lower().endswith(".mra")),
            "MRA outside the installation directory")
    require(sum(name.lower().endswith(".mra") for name in package) == item["mra_count"]
            and set(mras) == set(original), "Package MRA set differs from review")
    replacement = f'<rbf>{item["packaged_rbf"]}</rbf>'.encode()
    source = f'<rbf>{item["source_rbf"]}</rbf>'.encode()
    for basename, data in mras.items():
        require(data.count(replacement) == 1, "MRA does not select the expected RBF: " + basename)
        require(digest(data.replace(replacement, source)) == original[basename],
                "MRA changed beyond its RBF reference: " + basename)
    if "build-info.json" in package:
        info = json.loads(package["build-info.json"])
        require(info.get("integration_commit") == item["sha"], "Package integration commit mismatch")
        require(info.get("accepted_seed") == int(seed) and info.get("timing") == timing,
                "Package/report timing provenance mismatch")
    return {"rbf_sha256": digest(package[rbf_name]), "mra_count": len(mras),
            "accepted_seed": int(seed), "worst_slack_ns": values,
            "hardware_validation": "pending", "publication": "not_performed"}


def verify_run(api, item, run):
    require(run["head_sha"] == item["sha"] and run["conclusion"] == "success", "Run did not pass the exact commit")
    require(run["path"].split("@", 1)[0] == ".github/workflows/" + item["workflow"], "Unexpected successful workflow")
    attempt = run.get("run_attempt", 1)
    jobs = api.pages(f'/actions/runs/{run["id"]}/attempts/{attempt}/jobs', "jobs")
    passed = {step["name"] for job in jobs for step in job.get("steps", []) if step.get("conclusion") == "success"}
    require(set(item["required_steps"]) <= passed, "Required simulation/menu/timing job steps did not pass")
    artifacts = api.pages(f'/actions/runs/{run["id"]}/artifacts', "artifacts")
    payloads, receipts = {}, {}
    for label in ("candidate", "reports"):
        found = [artifact for artifact in artifacts if artifact["name"] == item[label + "_artifact"]]
        require(len(found) == 1 and not found[0]["expired"], "Missing, ambiguous or expired " + label + " artifact")
        artifact = found[0]
        provenance = artifact.get("workflow_run") or {}
        require(provenance.get("head_sha", item["sha"]) == item["sha"], "Artifact commit mismatch")
        data = api.request("GET", api.prefix + f'/actions/artifacts/{artifact["id"]}/zip', binary=True)
        actual = digest(data)
        if artifact.get("digest"):
            require(artifact["digest"] == "sha256:" + actual, "GitHub artifact digest mismatch")
        payloads[label] = unpack(data)
        receipts[label] = {"artifact_id": artifact["id"], "archive_sha256": actual}
    manifest, _ = api.content(item["mra_manifest"], item["sha"])
    receipt = validate_payloads(item, payloads["candidate"], payloads["reports"], manifest)
    return {**receipt, "artifacts": receipts}


def process(api, config, state, blob_sha, apply=False, verifier=verify_run):
    """A single tick; at most one dispatch, fail closed on uncertainty."""
    notes = []
    def save(key, record):
        nonlocal blob_sha
        state["candidates"][key] = record
        if apply:
            blob_sha = api.write_state(config, state, blob_sha)

    for item in config["candidates"]:
        if not item["enabled"]:
            notes.append(item["id"] + ": disabled until its reviewed source is published")
            continue
        key = item["id"] + ":" + item["sha"]
        prior = state["candidates"].get(key, {})
        review_digest = digest(canonical(item))
        try:
            head = api.head(item["branch"])
        except APIError as error:
            if error.status != 404:
                raise
            head = None
        if head != item["sha"]:
            notes.append(item["id"] + ": awaiting exact reviewed branch head; no dispatch")
            break
        workflow_path = ".github/workflows/" + item["workflow"]
        source_workflow, _ = api.content(workflow_path, item["sha"])
        require(digest(source_workflow) == item["workflow_sha256"], "Candidate workflow differs from review")
        runs = api.runs(item)
        if any(run["status"] != "completed" for run in runs):
            notes.append(item["id"] + ": existing run active; waiting")
            break
        if runs:
            run = runs[0]
            base = {"sha": item["sha"], "review_sha256": review_digest,
                    "run_id": run["id"], "run_attempt": run.get("run_attempt", 1),
                    "run_url": run["html_url"]}
            same_run = all(prior.get(key) == value for key, value in base.items())
            if run["conclusion"] != "success":
                if not (same_run and prior.get("status") == "blocked_failed_run"):
                    save(key, {**base, "status": "blocked_failed_run", "conclusion": run["conclusion"], "at": stamp()})
                notes.append(item["id"] + ": previous exact run " + str(run["conclusion"]) + "; no automatic retry")
                break
            if same_run and prior.get("status") == "ready_for_publication":
                notes.append(item["id"] + ": verified ready_for_publication; hardware testing/publication still manual")
                continue
            if same_run and prior.get("status") == "blocked_acceptance":
                notes.append(item["id"] + ": acceptance previously failed; manual investigation required")
                break
            try:
                receipt = verifier(api, item, run)
            except (ValueError, zipfile.BadZipFile, KeyError) as error:
                save(key, {**base, "status": "blocked_acceptance", "reason": str(error), "at": stamp()})
                notes.append(item["id"] + ": artifact acceptance failed: " + str(error))
                break
            save(key, {**base, **receipt, "status": "ready_for_publication", "at": stamp()})
            notes.append(item["id"] + ": all gates passed; ready_for_publication (no release uploaded)")
            continue
        if prior:
            notes.append(item["id"] + ": durable prior decision without a visible run; manual reconciliation required")
            break
        busy = api.busy(config["controller_workflow"])
        if busy:
            notes.append(item["id"] + ": repository busy with run(s) " + ", ".join(str(run["id"]) for run in busy))
            break
        default_workflow, _ = api.content(workflow_path, config["default_branch"])
        require(digest(default_workflow) == item["workflow_sha256"], "Install the reviewed dispatch workflow on the default branch")
        workflow = api.get("/actions/workflows/" + item["workflow"])
        require(workflow["state"] == "active", "Workflow is disabled; a maintainer must re-enable Actions")
        if not apply:
            notes.append(item["id"] + ": would dispatch reviewed commit " + item["sha"])
            break
        # Claim durably before sending the non-idempotent dispatch request. A failed
        # request is NOT retried automatically because its result may be ambiguous.
        claim = {"sha": item["sha"], "review_sha256": review_digest,
                 "status": "dispatch_pending", "at": stamp()}
        save(key, claim)
        require(api.head(item["branch"]) == item["sha"], "Branch changed before dispatch; claim retained")
        if api.runs(item) or api.busy(config["controller_workflow"]):
            notes.append(item["id"] + ": a run appeared after claiming; no dispatch; reconcile next tick")
            break
        try:
            api.dispatch(item)
        except (APIError, RuntimeError) as error:
            save(key, {**claim, "status": "dispatch_unconfirmed", "reason": str(error)})
            notes.append(item["id"] + ": dispatch unconfirmed; no retry until manually reconciled")
            break
        save(key, {**claim, "status": "dispatch_requested"})
        notes.append(item["id"] + ": requested one build at " + item["sha"])
        break
    return notes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="persist queue decisions and permit one dispatch")
    parser.add_argument("--config", type=Path, default=Path(__file__).with_name("queue.json"))
    args = parser.parse_args()
    config = json.loads(args.config.read_text())
    validate_config(config)
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN", "")
    require(not args.apply or token, "--apply requires a repository token")
    if os.environ.get("GITHUB_ACTIONS") == "true":
        require(os.environ.get("GITHUB_REPOSITORY") == REPOSITORY, "Wrong Actions repository")
        require(os.environ.get("GITHUB_REF") == "refs/heads/" + config["default_branch"], "Controller must run on default branch")
        require(os.environ.get("GITHUB_EVENT_NAME") in {"schedule", "workflow_dispatch"}, "Unapproved controller event")
    api = GitHub(token, args.apply)
    require(api.get("")["default_branch"] == config["default_branch"], "Repository default branch changed")
    state, blob_sha = load_state(api, config)
    notes = process(api, config, state, blob_sha, args.apply)
    output = "# LLAPI queue — " + ("apply" if args.apply else "dry run") + "\n\n" + "\n".join("- " + note for note in notes) + "\n"
    print(output)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as summary:
            summary.write(output)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError, KeyError, OSError, zipfile.BadZipFile) as error:
        print("Queue stopped: " + str(error), file=sys.stderr)
        raise SystemExit(1)
