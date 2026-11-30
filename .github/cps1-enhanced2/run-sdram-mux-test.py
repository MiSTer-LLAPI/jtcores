"""Check the pinned fourth patch against the actual pre-patch SDRAM controller.

References are restored and renamed in a temporary directory. The effective
Quartus source is never edited here. Only logs and functional evidence go into
the requested fresh report directory; no timing-acceptance names are reused.
"""
from pathlib import Path
from datetime import datetime, timezone
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
import time


SUPPORT = Path(__file__).resolve().parent
PATCH_SHA256 = "278e6e55b9414345372f8bbc068cfc43a0b5f0e18d34111309f18bffe4b87b30"
BASELINE_SHA256 = "c7a15f1a539b89cb391c961b086cbeeba8ee907176d48fc279ba05b330b6a0ce"
CANDIDATE_SHA256 = "b0d0ce2b2d4946fd6c7e8b8061d1ea3570fe5075649db72ee37c0205182fa1f2"
CHANGED_PATH = "modules/jtframe/hdl/sdram/jtframe_sdram64.v"
MODULES = ["jtframe_sdram64", "jtframe_sdram64_bank", "jtframe_sdram64_init",
           "jtframe_sdram64_latch", "jtframe_sdram64_rfsh"]
CASES = ("mux", "differential", "refresh", "rw", "prog")


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def checked_files(root, hashes):
    for name, expected in hashes.items():
        require(sha256(root / name) == expected, "Pinned bytes differ: " + name)


def references(source, temporary, provenance):
    """Reverse only the fourth patch in a temporary copy, then pin every byte."""
    restored = temporary / "original"
    for name in provenance["baseline_sha256"]:
        destination = restored / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source / name, destination)
    patch = SUPPORT / provenance["patch"]["file"]
    for flags in (["--reverse", "--check"], ["--reverse"]):
        subprocess.run(["git", "apply", *flags, str(patch)], cwd=restored, check=True)
    checked_files(restored, provenance["baseline_sha256"])
    reference = temporary / "reference"
    reference.mkdir()
    for module in MODULES:
        text = (restored / "modules/jtframe/hdl/sdram" / (module + ".v")).read_text()
        for name in sorted(MODULES, key=len, reverse=True):
            text = re.sub(r"\b" + name + r"\b", name + "_baseline", text)
        (reference / (module + "_baseline.v")).write_text(text)
    return reference


def run_case(case, source, temporary, reference, reports, iverilog, vvp):
    frame = source / "modules/jtframe"
    job = temporary / case
    job.mkdir()
    rtl = [frame / "hdl/sdram" / (module + ".v") for module in MODULES]
    flags = ["-g2012"]
    if case in ("mux", "differential"):
        top, name = {
            "mux": ("mux_outputs_tb", "sdram64-mux-outputs-tb.sv"),
            "differential": ("controller_differential_tb", "sdram64-controller-differential-tb.sv"),
        }[case]
        files = [SUPPORT / name, *rtl, *sorted(reference.glob("*.v"))]
        if case == "differential":
            flags += ["-DVERILATOR"]
        expected = {
            "mux": [
                "PASS exhaustive actual binary 19-bit mux: 278528 control/source-bit/position cases",
                "PASS all program-bank values under all controls: 512 cases",
                "PASS actual registered command/address/bank/DQM: 65536 cases",
                "COVER command bitmap=ffff address-high bitmap=f DQM bitmap=f",
                "PASS documented four-state counterexample (not four-state equivalence)",
            ],
            "differential": [
                "COVER known selectors=99998 valid transactions=13557 ACTIVE=7377 READ=1908 WRITE=4272 REFRESH=923",
                "PASS whole controller differential: 100000 cycles, reset/normal/program/refresh, all outputs",
            ],
        }[case]
    else:
        top = "test"
        relative = {"refresh": "sdram64_rfsh_prog", "rw": "sdram_bank64/rw_test",
                    "prog": "sdram_bank64/prog_test"}[case]
        original = frame / "ver/sdram" / relative / "test.v"
        text = original.read_text()
        if case in ("rw", "prog"):
            needle = "jtframe_sdram64 #(\n"
            require(text.count(needle) == 1, "Unexpected upstream controller instance")
            # Exact adaptation reviewed in the prototype: CPS1 programming burst.
            text = text.replace(needle, needle + "    .PROG_LEN(32),\n", 1)
        bench = job / "test.v"
        bench.write_text(text)
        files = [bench, *rtl]
        flags += ["-DSIMULATION", "-I" + str(frame / "ver/inc")]
        if case in ("rw", "prog"):
            flags += ["-DMISTER", "-DJTFRAME_SDRAM_ADQM", "-DPERIOD=10.416",
                      "-DSDRAM_SHIFT=0", "-Ptest.BA1_LEN=32"]
            if case == "rw":
                flags += ["-Ptest.BA0_AUTOPRECH=1"]
            files += [frame / "hdl/ver/mt48lc16m16a2.v"]
            if case == "prog":
                files += [frame / "hdl/sdram/jtframe_dwnld.v"]
            for bank in range(4):
                block = bytes((i * 37 + bank * 53) & 255 for i in range(65536))
                with (job / f"sdram_bank{bank}.bin").open("wb") as output:
                    for _ in range(128):
                        output.write(block)
        expected = ["PASS" if case == "refresh" else "PASSED"]
    command = [iverilog, *flags, "-s", top, "-o", str(job / "simulation.vvp"),
               *map(str, files)]
    record = {"case": case, "status": "FAILED", "compile_command": command,
              "input_sha256": {str(path): sha256(path) for path in files},
              "expected_success_text": expected}
    started = time.monotonic()
    print("START SDRAM mux " + case, flush=True)
    try:
        with (reports / f"{case}-compile.log").open("w") as output:
            compiled = subprocess.run(command, cwd=job, stdout=output,
                                      stderr=subprocess.STDOUT, timeout=60)
        record["compile_exit"] = compiled.returncode
        require(compiled.returncode == 0, "Compilation failed: " + case)
        run_command = [vvp, "-N", str(job / "simulation.vvp")]
        record["run_command"] = run_command
        with (reports / f"{case}-run.log").open("w") as output:
            result = subprocess.run(run_command, cwd=job, stdout=output,
                                    stderr=subprocess.STDOUT, timeout=300)
        text = (reports / f"{case}-run.log").read_text()
        record["run_exit"] = result.returncode
        record["success_text_found"] = all(marker in text for marker in expected)
        errors = [line for line in text.splitlines() if re.search(
            r"\b(?:FAIL|ERROR|FATAL|Assertion failed|violation|mismatch)\b", line, re.I)]
        record["error_lines"] = errors[:30]
        require(result.returncode == 0 and record["success_text_found"] and not errors,
                "Functional check failed: " + case)
        record["status"] = "PASS"
    except Exception as error:
        record["error"] = str(error)
        raise
    finally:
        record["elapsed_seconds"] = round(time.monotonic() - started, 3)
        record["log_sha256"] = {p.name: sha256(p) for p in
                                sorted(reports.glob(case + "-*.log"))}
        (reports / (case + "-result.json")).write_text(json.dumps(record, indent=2) + "\n")
    print("PASS SDRAM mux " + case, flush=True)
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("reports", type=Path)
    args = parser.parse_args()
    source, reports = args.source.resolve(), args.reports.resolve()
    require(not reports.exists(), "Functional report directory must be fresh")
    reports.mkdir(parents=True)
    summary = {"status": "FAILED", "started_at_utc": datetime.now(timezone.utc).isoformat(),
               "physical_timing_improvement_demonstrated": False,
               "general_four_state_equivalence": False, "cases": []}
    try:
        manifest = SUPPORT / "SDRAM-MUX-PROVENANCE.json"
        provenance = json.loads(manifest.read_text())
        require(provenance["version"] == 1, "Unexpected provenance version")
        require(provenance["changed_path"] == CHANGED_PATH, "Unexpected changed RTL path")
        require(provenance["patch"] == {"file": "sdram64-priority-mux.patch",
                                       "sha256": PATCH_SHA256}, "Unexpected fourth patch")
        require(provenance["baseline_sha256"][CHANGED_PATH] == BASELINE_SHA256 and
                provenance["candidate_sha256"][CHANGED_PATH] == CANDIDATE_SHA256,
                "Unexpected before/after controller hashes")
        paths = {"modules/jtframe/hdl/sdram/" + module + ".v" for module in MODULES}
        require(set(provenance["baseline_sha256"]) == paths ==
                set(provenance["candidate_sha256"]), "Incomplete controller/helper hashes")
        for name in paths - {CHANGED_PATH}:
            require(provenance["baseline_sha256"][name] == provenance["candidate_sha256"][name],
                    "Helper module must remain unchanged: " + name)
        require(sha256(SUPPORT / provenance["patch"]["file"]) == PATCH_SHA256,
                "Fourth patch bytes differ")
        checked_files(SUPPORT, provenance["test_sha256"])
        checked_files(source, provenance["candidate_sha256"])
        checked_files(source, provenance["upstream_test_inputs_sha256"])
        iverilog, vvp = shutil.which("iverilog"), shutil.which("vvp")
        require(iverilog and vvp, "iverilog and vvp are required")
        summary.update({"provenance_sha256": sha256(manifest), "patch_sha256": PATCH_SHA256,
                        "baseline_sha256": provenance["baseline_sha256"],
                        "candidate_sha256": provenance["candidate_sha256"],
                        "upstream_test_inputs_sha256": provenance["upstream_test_inputs_sha256"],
                        "test_sha256": provenance["test_sha256"],
                        "reference_method": "Reverse only fourth patch in temporary copy, verify baseline hashes, rename module identifiers"})
        with tempfile.TemporaryDirectory(prefix="cps1-sdram-mux-") as name:
            temporary = Path(name)
            reference = references(source, temporary, provenance)
            summary["reference_sha256"] = {p.name: sha256(p) for p in sorted(reference.glob("*.v"))}
            for case in CASES:
                summary["cases"].append(run_case(case, source, temporary, reference,
                                                 reports, iverilog, vvp))
        checked_files(source, provenance["candidate_sha256"])
        summary["effective_source_unchanged_by_tests"] = True
        summary["status"] = "PASS"
        print("PASS all five SDRAM mux functional checks; physical timing still requires Quartus", flush=True)
    except Exception as error:
        summary["error"] = str(error)
        raise
    finally:
        summary["finished_at_utc"] = datetime.now(timezone.utc).isoformat()
        (reports / "equivalence.json").write_text(json.dumps(summary, indent=2) + "\n")


if __name__ == "__main__":
    main()
