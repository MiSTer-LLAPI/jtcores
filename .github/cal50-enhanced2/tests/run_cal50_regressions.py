#!/usr/bin/env python3
"""Run focused Cal50 functional regressions against an effective source tree.

The caller owns preparation/patch application. This runner never edits that tree.
Default selection includes the integrated rotary/turbo test; partial selections
are available only for documenting the older 2.0 baseline.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
from datetime import datetime, timezone

HERE = Path(__file__).resolve().parent
HDL_REL = Path("modules/jtframe/target/mister/hdl")
DEFINES = ["JTFRAME_LLAPI", "JTFRAME_LLAPI_ROTARY_ACTIONS",
           "JTFRAME_LLAPI_HOLD_AUTOFIRE", "JTFRAME_ENHANCED_CONTROLS",
           "JTFRAME_UNIFIED_LLAPI"]
CASES = {
    "rotary": ("cal50_rotary_contract_tb", ["jtframe_serial_arcade.sv"]),
    "mapping": ("cal50_llapi_map_contract_tb", ["jtframe_llapi_arcade.sv"]),
    "integrated": ("cal50_serial_contract_tb", ["jtframe_serial_arcade.sv",
                   "jtframe_llapi_arcade.sv", "jtframe_llapi_protocol.sv",
                   "jtframe_snac_turbo.sv", "joydb15.v"]),
}
ASSIGNMENT = re.compile(r'set_global_assignment\s+-name\s+VERILOG_MACRO\s+"(\w+)=(.*)"')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def generated_definitions(path):
    # Same strict Quartus assignment syntax as the accepted Pocket Gal checker.
    defines = {}
    for line in path.read_text().splitlines():
        if "VERILOG_MACRO" not in line or line.lstrip().startswith("#"):
            continue
        match = ASSIGNMENT.fullmatch(line.strip())
        if not match:
            raise ValueError(f"unrecognised Quartus macro assignment: {line}")
        key, value = match.groups()
        if key in defines and defines[key] != value:
            raise ValueError(f"conflicting Quartus definitions for {key}")
        defines[key] = value
    required = {"CORENAME", "JTFRAME_BUTTONS", "JTFRAME_ENHANCED_CONTROLS",
                "JTFRAME_LLAPI_ROTARY_ACTIONS", "JTFRAME_LLAPI_HOLD_AUTOFIRE"}
    if not required <= defines.keys() or defines["JTFRAME_BUTTONS"] != "4":
        raise ValueError("expected real Cal50 Enhanced definitions and four game actions")
    return defines


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("source", type=Path)
    ap.add_argument("--output", type=Path, required=True)
    ap.add_argument("--iverilog", default="iverilog")
    ap.add_argument("--vvp", default="vvp")
    ap.add_argument("--quartus-definitions", type=Path)
    ap.add_argument("--cases", nargs="+", choices=CASES, default=list(CASES))
    args = ap.parse_args()
    source = args.source.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if not shutil.which(args.iverilog) or not shutil.which(args.vvp):
        raise SystemExit("iverilog and vvp are required; set --iverilog/--vvp or PATH")
    selected = list(dict.fromkeys(args.cases))
    paths = {source / HDL_REL / name for key in selected for name in CASES[key][1]}
    paths |= {HERE / (CASES[key][0] + ".sv") for key in selected}
    definitions = None
    flags = ["-D" + d for d in DEFINES]
    if args.quartus_definitions:
        qsf = args.quartus_definitions.resolve()
        definitions = generated_definitions(qsf)
        paths.add(qsf)
        flags = [f"-D{k}={v}" if v else f"-D{k}" for k, v in definitions.items()]
    before = {str(p): sha(p) for p in sorted(paths)}
    results = []
    for key in selected:
        top, names = CASES[key]
        command = [args.iverilog, "-g2012", "-s", top]
        command += flags
        command += ["-o", str(output / (key + ".vvp")), str(HERE / (top + ".sv"))]
        command += [str(source / HDL_REL / name) for name in names]
        compiled = subprocess.run(command, capture_output=True, text=True)
        log = compiled.stdout + compiled.stderr
        returncode = compiled.returncode
        if returncode == 0:
            run = subprocess.run([args.vvp, str(output / (key + ".vvp"))],
                                 capture_output=True, text=True, timeout=90)
            log += run.stdout + run.stderr
            returncode = run.returncode
            if returncode == 0 and "PASS Cal50" not in run.stdout:
                returncode = 1
                log += "ERROR: expected success marker not observed\n"
        logfile = output / (key + ".log")
        logfile.write_text(log)
        results.append({"case": key, "exit_code": returncode,
                        "command": command, "log": str(logfile), "log_sha256": sha(logfile)})
        print(log, end="")
    after = {str(p): sha(p) for p in sorted(paths)}
    unchanged = before == after
    passed = unchanged and all(item["exit_code"] == 0 for item in results)
    summary = {"checked_at_utc": datetime.now(timezone.utc).isoformat(),
               "status": "PASS" if passed else "FAIL", "source": str(source),
               "scope": "functional simulation; no Quartus or physical hardware result",
               "all_current_cases_selected": selected == list(CASES),
               "quartus_definitions": definitions,
               "inputs_unchanged": unchanged, "input_sha256": before,
               "cases": results}
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
