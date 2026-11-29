#!/usr/bin/env python3
"""Validate and package only the eight official Altered Beast/Juuouki sets."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

SUPPORT = Path(__file__).resolve().parent
UPSTREAM = "8bc8172993b9b9488cb45ee8a913090fc4d9b143"
JTBIN = "a1486684eed33a6c54f20bb445c313aed4fa6d56"
SETS = {"altbeast", "altbeast2", "altbeast4", "altbeast5", "altbeast6",
        "altbeastj1", "altbeastj3", "altbeastj"}
RBF = "jtaltbeast_llapi21"
DEFINES = {"JTFRAME_BUTTONS": "5", "JTFRAME_LLAPI_EXTRA_ACTIONS": "",
           "JTFRAME_ENHANCED_CONTROLS": "", "JTFRAME_ENHANCED_FIXED_OPTIONS": "",
           "JTFRAME_LLAPI_HOLD_AUTOFIRE": "", "JTFRAME_LLAPI_AUTOFIRE_OPTIONS": "",
           "JTFRAME_SNAC_PCE_NES": ""}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_mras():
    manifest = {}
    for line in (SUPPORT / "MRA-ALTBEAST-SHA256SUMS").read_text().splitlines():
        digest, name = line.split("  ", 1)
        require(name not in manifest, f"Duplicate MRA in manifest: {name}")
        manifest[name] = digest
    paths = sorted((SUPPORT / "mras").rglob("*.mra"))
    require(len(paths) == len(SETS) == len(manifest), "Expected exactly eight official MRAs")
    found = set()
    for path in paths:
        name = path.relative_to(SUPPORT).as_posix()
        data = path.read_bytes()
        require(hashlib.sha256(data).hexdigest() == manifest.get(name), f"MRA checksum: {name}")
        root = ET.fromstring(data)
        game = root.findtext("setname")
        require(game in SETS and game not in found, f"Unexpected or duplicate set: {game}")
        found.add(game)
        require(root.findtext("rbf") == "jts16b", f"Wrong original RBF: {name}")
        require(root.findtext("players") == "2", f"Wrong player count: {name}")
        buttons = root.find("buttons")
        require(buttons is not None and buttons.get("count") == "3"
                and buttons.get("names").split(",")[:3] == ["Punch", "Kick", "Jump"],
                f"Altered Beast action map changed: {name}")
        require(root.find("rom[@index='0']") is not None, f"Missing ROM descriptor: {name}")
    require(found == SETS, "Incomplete Altered Beast set coverage")
    print("PASS: eight pinned official MRAs, two players, Punch/Kick/Jump, exact source checksums")
    return paths


def validate_menu(cfgstr, quartus):
    functions = runpy.run_path(str(SUPPORT / "verificar-autofire.py"))
    defines = functions["generated_definitions"](quartus)
    for key, value in DEFINES.items():
        require(key in defines and (not value or defines[key] == value),
                f"Generated configuration differs from simulated policy: {key}")
    require("JTFRAME_FLSTORY_AUTOFIRE" not in defines, "Unexpected cabinet-specific override")
    require("JTFRAME_LIGHTGUN" not in defines, "Altered Beast must not enable a lightgun profile")
    data = bytes.fromhex(cfgstr.read_text()).rstrip(b"\0")
    entries = data.split(b";")
    for entry in (b"P2,Autofire", b"D7P2O8,P1 Autofire,Off,Hold",
                  b"D7P2ON,P2 Autofire,Off,Hold", b"D8P2OPQ,P1 Speed,Normal,Slow,Fast",
                  b"D9P2ORS,P2 Speed,Normal,Slow,Fast", b"P2-,Target: Punch (B1)",
                  b"HCP3-,LLAPI Driver: 1.2", b"-,Enhanced Core: 2.1",
                  b"HCP3-,Immediate Repoll: On",
                  b"oTV,Serial port,LLAPI 2P,SATURN 1P,DB9 1P,DB15 2P,SNES 2P,PCE 1P,NES 2P",
                  b"OC,Show credits on pause,Off,On"):
        require(entries.count(entry) == 1, f"Missing or duplicate generated menu entry: {entry!r}")
    require(b"Sinden Lightgun" not in data, "Unexpected Sinden entry in Altered Beast")
    require(b"Golden Axe" not in data, "Wrong game policy in Altered Beast menu")
    print("PASS: generated Enhanced 2.1 / LLAPI 1.2 menu matches the simulated Altered Beast policy")


def simulate(source):
    hdl = source / "modules/jtframe/target/mister/hdl"
    flags = [f"-D{k}={v}" if v else f"-D{k}" for k, v in DEFINES.items()]
    rtl = [hdl / name for name in ("jtframe_serial_arcade.sv", "jtframe_llapi_arcade.sv",
                                   "jtframe_snac_turbo.sv", "jtframe_llapi_protocol.sv", "joydb15.v")]
    with tempfile.TemporaryDirectory() as directory:
        image = Path(directory) / "controls.vvp"
        for top, bench, extra in (("six_turbo_tb", "action_turbo_tb.sv", []),
                                  ("altbeast_autofire_tb", "altbeast-autofire-tb.sv", []),
                                  ("altbeast_autofire_tb", "altbeast-autofire-tb.sv", ["-DJTFRAME_LIGHTGUN"])):
            subprocess.run(["iverilog", "-g2012", *flags, *extra, "-s", top, "-o", image,
                            SUPPORT / bench, hdl / "jtframe_mister_status.v", *rtl], check=True)
            subprocess.run(["vvp", "-N", image], check=True)


def package(source, destination):
    mras = validate_mras()
    report = source / "pilot-reports/timing-acceptance.json"
    timing = json.loads(report.read_text())
    values = timing.get("worst_slack_ns", {})
    categories = {"setup", "hold", "recovery", "removal", "minimum pulse width"}
    require(timing.get("accepted") is True and categories <= values.keys()
            and all(float(value) >= 0 for value in values.values()), "Timing acceptance did not pass")
    seed = (source / "pilot-reports/accepted-seed.txt").read_text().strip()
    require(seed in {"1", "2", "3"}, "Unexpected or missing accepted placement seed")
    rbf = source / "release/mister/jts16b.rbf"
    require(rbf.is_file() and rbf.stat().st_size > 0, "Missing compiled System 16B RBF")
    require(not destination.exists(), "Refusing to mix a candidate with an existing install directory")
    cores = destination / "_Arcade/cores"
    cores.mkdir(parents=True)
    shutil.copyfile(rbf, cores / (RBF + ".rbf"))
    for path in mras:
        data = path.read_bytes()
        original = b"<rbf>jts16b</rbf>"
        require(data.count(original) == 1, f"Ambiguous RBF reference: {path}")
        target = destination / "_Arcade" / path.relative_to(SUPPORT / "mras")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data.replace(original, f"<rbf>{RBF}</rbf>".encode()))
    info = {"candidate": "Altered Beast Enhanced 2.1 / LLAPI 1.2",
            "upstream_source": UPSTREAM, "official_mra_source": JTBIN,
            "integration_commit": os.environ.get("GITHUB_SHA", "local-unpublished"),
            "accepted_seed": int(seed), "timing": timing,
            "sets": sorted(SETS), "hardware_validation": "pending"}
    (destination / "build-info.json").write_text(json.dumps(info, indent=2) + "\n")
    shutil.copyfile(SUPPORT / "SOURCES-altbeast.md", destination / "README.md")
    shutil.copyfile(SUPPORT / "MRA-ALTBEAST-SHA256SUMS", destination / "MRA-ALTBEAST-SHA256SUMS")
    shutil.copyfile(source / "LICENSE", destination / "LICENSE")
    files = sorted(path for path in destination.rglob("*") if path.is_file())
    (destination / "SHA256SUMS").write_text("".join(
        f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.relative_to(destination).as_posix()}\n"
        for path in files))
    print(f"PASS: packaged one candidate RBF and {len(mras)} official MRAs; hardware testing pending")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("mras")
    sim = commands.add_parser("simulate")
    sim.add_argument("source", type=Path)
    menu = commands.add_parser("menu")
    menu.add_argument("cfgstr", type=Path)
    menu.add_argument("quartus", type=Path)
    pack = commands.add_parser("package")
    pack.add_argument("source", type=Path)
    pack.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.command == "mras":
        validate_mras()
    elif args.command == "simulate":
        simulate(args.source.resolve())
    elif args.command == "menu":
        validate_menu(args.cfgstr, args.quartus)
    elif args.command == "package":
        package(args.source, args.destination)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
