#!/usr/bin/env python3
"""Run Bionic Commando input regressions against prepared source and real QSF macros.

This runner never prepares or modifies the source. The CPU-input case compiles
the unchanged game input decode, with only the fx68k 68000 replaced by a bus reader;
it does not execute game ROMs or test physical hardware.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
HDL = "modules/jtframe/target/mister/hdl/"
COMMON = [HDL + name for name in (
    "jtframe_serial_arcade.sv", "jtframe_llapi_arcade.sv",
    "jtframe_llapi_protocol.sv", "jtframe_snac_turbo.sv", "joydb15.v")]
CASES = {
    "controls": ("biocom-controls-tb.sv", "controls_biocom_tb",
                 COMMON + [HDL + "jtframe_mister_status.v"], "PASS: Bionic Commando LLAPI"),
    "snac-saved": ("snac_turbo_tb.sv", "snac_turbo_tb", COMMON,
                   "PASS: Bionic Commando Shoot/Arm SNAC"),
    "snac-wires": ("snac_wires_tb.sv", "snac_wires_tb", COMMON,
                   "PASS end-to-end digital USER-pin simulations"),
    "cpu-inputs": ("biocom-cpu-inputs-tb.sv", "biocom_cpu_inputs_tb", COMMON + [
        "cores/biocom/hdl/jtbiocom_main.v",
        "modules/jtframe/hdl/keyboard/jtframe_joysticks.v",
        "modules/jtframe/hdl/keyboard/jtframe_multiway.v",
        "modules/jtframe/hdl/keyboard/jtframe_beta_lock.v",
        "modules/jtframe/hdl/jtframe_edge.v",
        "modules/jtframe/hdl/ram/jtframe_dual_ram16.v",
        "modules/jtframe/hdl/ram/jtframe_dual_ram.v",
        "modules/jtframe/hdl/cpu/jtframe_68kdtack_cen.v",
        "modules/jtframe/hdl/cpu/jtframe_68kdma.v",
        "modules/jtframe/hdl/clocking/jtframe_freqinfo.v",
        "modules/jtframe/hdl/jtframe_bcd_cnt.v"], "PASS Bionic Commando:"),
}
ASSIGNMENT = re.compile(r'set_global_assignment\s+-name\s+VERILOG_MACRO\s+"(\w+)=(.*)"')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def generated_definitions(path):
    definitions = {}
    for line in path.read_text().splitlines():
        if "VERILOG_MACRO" not in line or line.lstrip().startswith("#"):
            continue
        match = ASSIGNMENT.fullmatch(line.strip())
        if not match:
            raise ValueError(f"unrecognised Quartus macro assignment: {line}")
        key, value = match.groups()
        if key in definitions and definitions[key] != value:
            raise ValueError(f"conflicting Quartus definitions for {key}")
        definitions[key] = value
    required = {"CORENAME", "JTFRAME_BUTTONS", "JTFRAME_LLAPI",
                "JTFRAME_ENHANCED_CONTROLS", "JTFRAME_LLAPI_HOLD_AUTOFIRE",
                "JTFRAME_ENHANCED_FIXED_OPTIONS", "JTFRAME_CLK24", "JTFRAME_MCLK"}
    if not required <= definitions.keys() or definitions["JTFRAME_BUTTONS"] != "2":
        raise ValueError("expected real Bionic Commando Enhanced definitions and two game actions")
    if definitions["CORENAME"] != "JTBIOCOM" or {"JOIN_JOYSTICKS", "JTFRAME_CRT480I", "NOMAIN"} & definitions.keys():
        raise ValueError("expected the reviewed Bionic Commando interface, which has no JOIN_JOYSTICKS, CRT480I or NOMAIN declaration")
    return definitions


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--quartus-definitions", type=Path, required=True)
    parser.add_argument("--cases", nargs="+", choices=CASES, default=list(CASES))
    parser.add_argument("--iverilog", default="iverilog")
    parser.add_argument("--vvp", default="vvp")
    args = parser.parse_args()
    source = args.source.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if not shutil.which(args.iverilog) or not shutil.which(args.vvp):
        raise SystemExit("iverilog and vvp are required")
    selected = list(dict.fromkeys(args.cases))
    qsf = args.quartus_definitions.resolve()
    definitions = generated_definitions(qsf)
    flags = [f"-D{key}={value}" if value else f"-D{key}"
             for key, value in definitions.items()]
    paths = {source / name for key in selected for name in CASES[key][2]}
    paths |= {HERE / CASES[key][0] for key in selected}
    paths |= {qsf, Path(__file__).resolve()}
    before = {str(path): sha(path) for path in sorted(paths)}
    results = []
    for key in selected:
        bench, top, sources, marker = CASES[key]
        image = output / (key + ".vvp")
        command = [args.iverilog, "-g2012", "-s", top, *flags, "-o", str(image),
                   str(HERE / bench), *(str(source / name) for name in sources)]
        compiled = subprocess.run(command, capture_output=True, text=True, timeout=90)
        log = compiled.stdout + compiled.stderr
        returncode = compiled.returncode
        if returncode == 0:
            run = subprocess.run([args.vvp, "-N", str(image)],
                                 capture_output=True, text=True, timeout=90)
            log += run.stdout + run.stderr
            returncode = run.returncode
            if returncode == 0 and marker not in run.stdout:
                returncode = 1
                log += "ERROR: expected success marker not observed\n"
        logfile = output / (key + ".log")
        logfile.write_text(log)
        results.append({"case": key, "exit_code": returncode,
                        "command": command, "log": str(logfile),
                        "log_sha256": sha(logfile)})
        print(log, end="", flush=True)
    unchanged = before == {str(path): sha(path) for path in sorted(paths)}
    passed = unchanged and all(item["exit_code"] == 0 for item in results)
    summary = {"checked_at_utc": datetime.now(timezone.utc).isoformat(),
               "status": "PASS" if passed else "FAIL", "source": str(source),
               "scope": "functional simulation; no Quartus or physical hardware result",
               "cpu_fixture": "real Bionic Commando input decode; fx68k 68000 bus reader test double; no ROM execution",
               "all_current_cases_selected": selected == list(CASES),
               "quartus_definitions": definitions,
               "inputs_unchanged": unchanged, "input_sha256": before, "cases": results}
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
