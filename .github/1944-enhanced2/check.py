"""Verify the reviewed 1944 source, existing launcher, generated menu and package."""
from pathlib import Path
import argparse
import hashlib
import json
import math
import re
import subprocess
import xml.etree.ElementTree as ET

SUPPORT = Path(__file__).resolve().parent
BASE = "b222692d4c0c9a26a6cb3c99c6820b1ed4a5d565"
DRIVER = "51390e287fc34d035badbf614921108e6931ed3f407cb5162eacad9f3edea99d"
MAPPER = "90d86d4fb9a81f4a60cb2167e91f5c95e2c5754780a2537bb936b5bdf97ca363"
SNAC = "c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1"
STEM = "jt1944_llapi050"  # Preserve the established public filename.


def digest(data):
    return hashlib.sha256(data).hexdigest()


def apply(root):
    assert subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip() == BASE
    provenance = json.loads((SUPPORT / "PROVENANCE.json").read_text())
    for name, expected in provenance["before"].items():
        path = root / name
        assert (digest(path.read_bytes()) if path.exists() else None) == expected, name
    for patch, field, hashes in (
        ("approved-2.0.patch", "approved_patch_sha256", "approved"),
        ("enhanced-2.1.patch", "enhanced_2_1_patch_sha256", "candidate"),
    ):
        path = SUPPORT / patch
        assert digest(path.read_bytes()) == provenance[field], patch
        subprocess.run(["git", "-C", str(root), "apply", "--check", str(path)], check=True)
        subprocess.run(["git", "-C", str(root), "apply", "--whitespace=nowarn", str(path)], check=True)
        for name, expected in provenance[hashes].items():
            assert digest((root / name).read_bytes()) == expected, name
    source(root)


def source(root):
    assert subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip() == BASE
    for line in (SUPPORT / "SOURCE-SHA256SUMS").read_text().splitlines():
        expected, name = line.split("  ", 1)
        assert digest((root / name).read_bytes()) == expected, name
    hdl = root / "modules/jtframe/target/mister/hdl"
    for name, expected in (("jtframe_llapi_protocol.sv", DRIVER), ("jtframe_llapi_arcade.sv", MAPPER),
                           ("jtframe_snac_turbo.sv", SNAC)):
        assert digest((hdl / name).read_bytes()) == expected, name
    definitions = (root / "cores/1944/cfg/macros.def").read_text()
    for entry in ("JTFRAME_BUTTONS=2", "JTCPS_TURBO_DEFAULT_ON", "JTFRAME_ENHANCED_FIXED_OPTIONS",
                  "CORE_OSD=OD,Turbo,On,Off;O7,1P_hold_for_slow,Off,On;", "JTFRAME_HEADER=44"):
        assert entry in definitions, entry
    assert "JTFRAME_LLAPI_EXTRA_ACTIONS" not in definitions
    assert "native_hold" not in (hdl / "jtframe_serial_arcade.sv").read_text()
    print("1944 source hashes, unchanged LLAPI1.2/mapper, accepted SNAC helper and original game options verified")


def mra():
    data = (SUPPORT / "mra/1944.mra").read_bytes()
    expected, name = (SUPPORT / "MRA-SHA256SUMS").read_text().strip().split("  ", 1)
    assert name == "mra/1944.mra" and digest(data) == expected
    original = (SUPPORT / "1944-LLAPI-Test.mra").read_bytes()
    assert digest(original) == "bc5578a0f426508b57e7702fdc9e1c194c0cf68363f2a2d7d78172b27790387a"
    old = ET.fromstring(original)
    transformed = original.replace(("<name>" + old.findtext("name") + "</name>").encode(), b"<name>1944</name>")
    transformed = transformed.replace(b"<rbf>jt1944_llapi_snac</rbf>", ("<rbf>" + STEM + "</rbf>").encode())
    assert transformed == data, "Published launcher differs beyond historical title/RBF rename"
    root = ET.fromstring(data)
    assert root.findtext("name") == "1944" and root.findtext("setname") == "1944"
    assert root.findtext("rbf") == STEM and root.findtext("players") == "2"
    buttons = root.find("buttons").attrib
    assert buttons["count"] == "2" and buttons["names"].startswith("Shot,Bomb,")
    rom = root.find("rom[@index='0']")
    assert rom.attrib["zip"] == "1944.zip|qsound.zip"
    assert rom.attrib["asm_md5"] == "57e1779f1b7ff9b65d631df05d5cebf0"
    assert len(bytes.fromhex(rom.findtext("part"))) == 44
    nvram = root.find("nvram")
    assert nvram is not None and nvram.attrib == {"index": "2", "size": "128"}
    assert b"jtbeta.zip" not in data
    print("Published 1944 launcher preserved byte-for-byte: 44-byte CPS2 header, Shot/Bomb, 2P, ROM/NVRAM and notices")
    return data


def menu(directory):
    data = bytes.fromhex((directory / "cfgstr.hex").read_text()).rstrip(b"\0")
    assert len(data) < 2048 and b"\0" not in data
    entries = data.replace(b"_", b" ").split(b";")
    for required in (
        b"-,Enhanced Core: 2.1", b"HCP3-,LLAPI Driver: 1.2", b"HCP3-,Immediate Repoll: On",
        b"OC,Show credits on pause,Off,On", b"OD,Turbo,On,Off", b"O7,1P hold for slow,Off,On",
        b"P2,Autofire", b"D7P2O8,P1 Autofire,Off,Hold", b"D7P2ON,P2 Autofire,Off,Hold",
        b"D8P2OPQ,P1 Speed,Normal,Slow,Fast", b"D9P2ORS,P2 Speed,Normal,Slow,Fast",
        b"P2-,LLAPI: BTN4 or BTN3 for Shot", b"P2-,SNAC: hold action + Start x3",
        b"P2-,Slow: hold Start first", b"hCP3-,Slow: hold Start first",
        b"oTV,Serial port,LLAPI 2P,SATURN 1P,DB9 1P,DB15 2P,SNES 2P,PCE 1P,NES 2P",
    ):
        assert required in entries, required
    assert data.count(b"Immediate Repoll") == 1 and data.count(b"Show credits") == 1
    assert b"NES/PCE: manual only" not in data and b"LLAPI GP" not in data and b"1.2-test1" not in data
    credits = bytes((int(word, 16) & 0x7f) + 0x20 for word in (directory / "msg.hex").read_text().split())
    for label in (b"LLAPI Enhanced v1.2", b"LLAPI original: Kitrinx", b"UltimateMiSTer (RickDangerous)", b"Jotego", b"Loic, CPS2 RE"):
        assert label in credits, label
    print(f"Actual Enhanced2.1/LLAPI1.2 menu and original credits verified: {len(data)}/2048 bytes")


def slow_fixture(root, output):
    definitions = []
    for path, signal in (("cores/cps2/hdl/jtcps2_game.v", "skip_en"), ("cores/cps2/hdl/jtcps2_main.v", "skip_but")):
        matches = re.findall(r"assign\s+" + signal + r"\s*=\s*[^;]+;", (root / path).read_text())
        assert len(matches) == 1, path
        definitions.append(matches[0])
    output.mkdir(parents=True, exist_ok=True)
    (output / "slow-controls.vh").write_text("// Extracted from production CPS2 RTL.\n" + "\n".join(definitions) + "\n")


def package(root, dest):
    assert not dest.exists(), dest
    data = mra()
    rbf = (root / "release/mister/jt1944.rbf").read_bytes()
    assert len(rbf) > 1_000_000
    timing = json.loads((root / "pilot-reports/timing-acceptance.json").read_text())
    required = {"setup", "hold", "recovery", "removal", "minimum pulse width"}
    margins = timing["worst_slack_ns"]
    assert timing["accepted"] is True and set(margins) == required
    assert all(isinstance(value, (int, float)) and not isinstance(value, bool)
               and math.isfinite(value) and value >= 0 for value in margins.values())
    assert (root / "pilot-reports/accepted-seed.txt").read_text().strip() in {"1", "2", "3"}
    version = (root / "pilot-reports/quartus-version.txt").read_text()
    assert re.search(r"20\.1\.1.*Build 720.*Lite Edition", version)
    (dest / "_Arcade/cores").mkdir(parents=True)
    (dest / "_Arcade/1944.mra").write_bytes(data)
    (dest / "_Arcade/cores" / (STEM + ".rbf")).write_bytes(rbf)
    sums = "".join(digest(path.read_bytes()) + "  " + path.relative_to(dest).as_posix() + "\n"
                   for path in sorted(dest.rglob("*")) if path.is_file())
    (dest / "SHA256SUMS").write_text(sums)
    print(sums)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="mode", required=True)
    sub.add_parser("mra")
    for name in ("apply", "source", "menu"):
        sub.add_parser(name).add_argument("root", type=Path)
    for name in ("slow-fixture", "package"):
        command = sub.add_parser(name)
        command.add_argument("root", type=Path)
        command.add_argument("dest", type=Path)
    args = parser.parse_args()
    if args.mode == "apply": apply(args.root)
    elif args.mode == "source": source(args.root)
    elif args.mode == "mra": mra()
    elif args.mode == "menu": menu(args.root)
    elif args.mode == "slow-fixture": slow_fixture(args.root, args.dest)
    elif args.mode == "package": package(args.root, args.dest)
