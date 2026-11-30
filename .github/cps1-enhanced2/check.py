"""Validate 29 official MRAs and two preserved quiz corrections; package all 31."""
from pathlib import Path
import csv
import hashlib
import json
import math
import re
import shutil
import sys
import xml.etree.ElementTree as ET

SUPPORT = Path(__file__).resolve().parent
STEM = "jtcps1_llapi21"
UPSTREAM_MANIFEST_SHA256 = "7d8d89148c3979ec83faf42f097cfe1c8a745fd68d1509c75aed18fa863ab107"
NATIVE_HEADERS = {bytes.fromhex(h) for h in
                  ("ff1a01", "ff1801", "322601", "322308", "321f09", "322011")}
QUIZ_HEADERS = {"cworld2j": "ff1801", "qtono2j": "322601"}
QUIZ_PUBLIC_HASHES = {
    "cworld2j": "48e89e46337af8f354f1fe991fca90b5b7456f22acb5d7c0a7f527f9e91d965c",
    "qtono2j": "9ce9469b794d50160d84922e7756621f4d5ce9449feba5eba74884ec1521bb7a",
}
QUIZ_BUTTONS = (b'<buttons names="Button 1, Button 2, Button 3, Button 4,-,-,Start,Coin,Core credits,Test,Service" '
                b'default="A,B,X,Y,Start,Select,L2,R2,L3" count="4"/>')


def provenance():
    raw = (SUPPORT / "UPSTREAM-MRA-SHA256SUMS").read_bytes()
    assert hashlib.sha256(raw).hexdigest() == UPSTREAM_MANIFEST_SHA256
    original = {Path(name).name: digest for digest, name in
                (line.split("  ", 1) for line in raw.decode().splitlines())}
    info = json.loads((SUPPORT / "MRA-PROVENANCE.json").read_text())
    assert info["version"] == 1
    assert info["upstream"] == {
        "repository": "jotego/jtbin", "commit": "c6f78d2ed5bc839a67175dc82e50271b48354be5",
        "manifest": "UPSTREAM-MRA-SHA256SUMS", "manifest_sha256": UPSTREAM_MANIFEST_SHA256,
    }
    historical = info["historical_correction"]
    assert historical["repository"] == "MiSTer-LLAPI/LLAPI_folder_MiSTer"
    assert historical["source_commit"] == "139c850f7d171248b6c316c6b1319a00be07ef71"
    assert historical["distribution_run"] == 46129257689
    assert historical["published_bytes_checked_at_main"] == "709e849d4e6e53e76ea01efba930b3c00ba83095"
    assert historical["published_rbf"] == STEM
    assert set(info["corrections"]) == set(QUIZ_HEADERS)
    return original, info["corrections"]


def profiles():
    rows = list(csv.DictReader((SUPPORT / "mra-profiles.csv").open()))
    assert len(rows) == 31
    result = {row["mra"]: row for row in rows}
    assert len(result) == len(rows)
    return result


def mras(dest=None):
    expected = {}
    for line in (SUPPORT / "MRA-SHA256SUMS").read_text().splitlines():
        digest, name = line.split("  ", 1)
        expected[Path(name).name] = digest
    catalogue = profiles()
    original, corrections = provenance()
    assert set(expected) == set(catalogue) == set(original)
    seen = set()
    native_games, native_headers_seen = 0, set()
    for path in sorted((SUPPORT / "mra").glob("*.mra")):
        assert path.name in expected and path.name not in seen
        seen.add(path.name)
        raw = path.read_bytes()
        digest = hashlib.sha256(raw).hexdigest()
        assert digest == expected[path.name], path
        root = ET.fromstring(raw)
        row = catalogue[path.name]
        assert row["sha256"] == digest, path
        assert root.findtext("setname") == row["setname"], path
        assert root.findtext("rbf") == "jtcps1", path
        buttons = root.find("buttons").attrib
        assert int(buttons["count"]) == int(row["actions"]), path
        assert buttons["names"] == row["legend"], path
        assert row["legend"].split(",", 1)[0] not in ("", "-"), path
        header = bytes.fromhex(root.findtext("rom[@index='0']/part"))
        assert len(header) == 64, path
        control_header = bytes((header[16], header[34], header[39]))
        native = control_header in NATIVE_HEADERS
        assert native == (int(row["actions"]) >= 4), path
        if native:
            native_games += 1
            native_headers_seen.add(control_header)
        assert header[34] == int(row["header34"], 16), path
        assert header[39] == int(row["header39"], 16), path
        assert b"jtbeta.zip" not in raw, path
        if row["setname"] in corrections:
            correction = corrections[row["setname"]]
            assert correction["file"] == path.name
            assert control_header.hex() == correction["header16_34_39"] == QUIZ_HEADERS[row["setname"]]
            assert correction["historical_buttons"].encode() == QUIZ_BUTTONS
            assert raw.count(QUIZ_BUTTONS) == 1 and int(buttons["count"]) == 4
            restored = raw.replace(QUIZ_BUTTONS, correction["upstream_buttons"].encode(), 1)
            assert hashlib.sha256(restored).hexdigest() == original[path.name] == correction["upstream_sha256"]
            assert digest == correction["corrected_source_sha256"]
            published = raw.replace(b"<rbf>jtcps1</rbf>", f"<rbf>{STEM}</rbf>".encode())
            assert hashlib.sha256(published).hexdigest() == correction["published_sha256"] == QUIZ_PUBLIC_HASHES[row["setname"]]
        else:
            assert digest == original[path.name], path
        if dest is not None:
            target = dest / path.name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(raw.replace(b"<rbf>jtcps1</rbf>",
                                           f"<rbf>{STEM}</rbf>".encode()))
    assert seen == set(catalogue)
    assert native_games == 9 and native_headers_seen == NATIVE_HEADERS
    print("31 reviewed CPS1 MRAs verified: 29 upstream-exact, two historical four-answer corrections, nine native-Hold MRAs across six headers")


def menu(path):
    data = bytes.fromhex(path.read_text()).rstrip(b"\0")
    assert len(data) < 2048
    entries = data.split(b";")
    for required in (
        b"HDP2O[80],P3 Autofire,Off,Hold", b"HDP2O[82:81],P3 Speed,Normal,Slow,Fast",
        b"HEP2O[83],P4 Autofire,Off,Hold", b"HEP2O[85:84],P4 Speed,Normal,Slow,Fast",
        b"P2,Autofire", b"D7P2O8,P1 Autofire,Off,Hold",
        b"HFD7P2ON,P2 Autofire,Off,Hold", b"HFD9P2ORS,P2 Speed,Normal,Slow,Fast", b"P2-,Hold repeats the first action",
        b"P2-,LLAPI 1-3 actions: BTN4", b"P2-,LLAPI 4-6 actions: hold B1",
        b"P2-,P3/P4 USB: hold B1",
        b"HCP3-,HOLD 1-3 actions: BTN4", b"HCP3-,HOLD 4-6 actions: B1",
        b"P2-,SNAC: hold action + Start x3",
        b"OC,Show credits on pause,Off,On",
        b"HCP3-,Immediate Repoll: On", b"HCP3-,LLAPI Driver: 1.2",
        b"-,Enhanced Core: 2.1",
        b"oTV,Serial port,LLAPI 2P,SATURN 1P,DB9 1P,DB15 2P,SNES 2P,PCE 1P,NES 2P",
    ):
        assert required in entries, required
    print("CPS1 menu and LLAPI 1.2 settings verified")


def package(source, dest):
    assert not dest.exists(), dest
    reports = source / "pilot-reports"
    timing = json.loads((reports / "timing-acceptance.json").read_text())
    values = timing["worst_slack_ns"]
    assert timing["accepted"] is True and set(values) == {"setup", "hold", "recovery", "removal", "minimum pulse width"}
    assert all(type(value) in (int, float) and math.isfinite(value) and value >= 0 for value in values.values())
    assert (reports / "accepted-seed.txt").read_text().strip() in {"4", "5", "6"}
    assert re.search(r"20\.1\.1.*Build 720.*Lite Edition", (reports / "quartus-version.txt").read_text())
    assert (reports / "jtcps1.sta.rpt").stat().st_size > 0
    assert (reports / "jtcps1.log").stat().st_size > 0
    binary = source / "release/mister/jtcps1.rbf"
    assert binary.stat().st_size > 1_000_000
    core = dest / "_Arcade/cores" / (STEM + ".rbf")
    core.parent.mkdir(parents=True)
    shutil.copyfile(binary, core)
    mras(dest / "_Arcade")
    sums = "".join(hashlib.sha256(f.read_bytes()).hexdigest() + "  " +
                   f.relative_to(dest).as_posix() + "\n"
                   for f in sorted(dest.rglob("*")) if f.is_file())
    assert len(sums.splitlines()) == len(profiles()) + 1
    (dest / "SHA256SUMS").write_text(sums)
    print(sums)


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "mras":
        mras()
    elif len(sys.argv) == 3 and sys.argv[1] == "menu":
        menu(Path(sys.argv[2]))
    elif len(sys.argv) == 4 and sys.argv[1] == "package":
        package(Path(sys.argv[2]), Path(sys.argv[3]))
    else:
        raise SystemExit("mode: mras | menu <cfgstr.hex> | package <source> <dest>")
