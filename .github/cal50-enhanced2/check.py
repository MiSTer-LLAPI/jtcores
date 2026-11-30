"""Verify Caliber 50 source, preserved MRAs, actual menu and accepted package."""
from pathlib import Path
import argparse
import hashlib
import json
import math
import os
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET

SUPPORT = Path(__file__).resolve().parent
BASE = 'ea0ef4e973a0010cc697090196251c4962846814'
STEM = 'jtcal50_llapi20'  # Preserve the existing public filename.
SETS = {'calibr50'}
KINDS = {'setup', 'hold', 'recovery', 'removal', 'minimum pulse width'}
DRIVER = 'e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a'
SNAC = 'c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def provenance():
    return json.loads((SUPPORT / 'PROVENANCE.json').read_text())


def apply(root):
    assert subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD'], text=True).strip() == BASE
    record = provenance()
    assert record['base_upstream'] == BASE
    for name, expected in record['before'].items():
        path = root / name
        assert (digest(path.read_bytes()) if path.exists() else None) == expected, name
    for patch in record['patches']:
        path = SUPPORT / patch['file']
        assert digest(path.read_bytes()) == patch['sha256'], patch['file']
        subprocess.run(['git', '-C', str(root), 'apply', '--check', str(path)], check=True)
        subprocess.run(['git', '-C', str(root), 'apply', '--whitespace=nowarn', str(path)], check=True)
        for name, expected in record[patch['result']].items():
            assert digest((root / name).read_bytes()) == expected, (patch['result'], name)
    source(root)


def source(root):
    assert subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD'], text=True).strip() == BASE
    for line in (SUPPORT / 'SOURCE-SHA256SUMS').read_text().splitlines():
        expected, name = line.split('  ', 1)
        assert digest((root / name).read_bytes()) == expected, name
    hdl = root / 'modules/jtframe/target/mister/hdl'
    for name, expected in (('jtframe_llapi_protocol.sv', DRIVER),
                           ('jtframe_snac_turbo.sv', SNAC)):
        assert digest((hdl / name).read_bytes()) == expected, name
    mapper = 'modules/jtframe/target/mister/hdl/jtframe_llapi_arcade.sv'
    record = provenance()
    assert digest((root / mapper).read_bytes()) == record['accepted'][mapper] == record['candidate'][mapper]
    definitions = (root / 'cores/cal50/cfg/macros.def').read_text()
    for entry in ('JTFRAME_BUTTONS=4', 'JTFRAME_HEADER=16', 'JTFRAME_ENHANCED_FIXED_OPTIONS',
                  'JTFRAME_LLAPI_HOLD_AUTOFIRE', 'JTFRAME_CREDITS_DEFAULT_OFF', 'JTFRAME_LLAPI_ROTARY_ACTIONS'):
        assert entry in definitions, entry
    assert 'native_hold' not in (hdl / 'jtframe_serial_arcade.sv').read_text()
    assert 'JTFRAME_CRT480I' in (hdl / 'jtframe_mister_status.v').read_text()
    print('Caliber 50 source hashes, accepted LLAPI1.2/SNAC, unchanged mapper and CRT480I interface verified')


def mras(dest=None):
    manifest = dict(row.split('  ', 1)[::-1]
                    for row in (SUPPORT / 'MRA-SHA256SUMS').read_text().splitlines())
    published = provenance()['public_distribution']['mras']
    seen = set()
    for path in sorted((SUPPORT / 'mras').rglob('*.mra')):
        relative = path.relative_to(SUPPORT / 'mras')
        raw = path.read_bytes()
        assert digest(raw) == manifest[relative.as_posix()], relative
        root = ET.fromstring(raw)
        setname = root.findtext('setname')
        assert setname in SETS and setname not in seen
        seen.add(setname)
        assert root.findtext('rbf') == 'jtcal50' and root.findtext('players') == '2'
        assert len(bytes.fromhex(root.find('rom[@index="0"]').findtext('part'))) == 16
        assert root.find('buttons').attrib == {
            'count': '4', 'names': 'Shoot,Grenade,Turn Right,Turn Left,Start,Coin,Core credits,Test,Service',
            'default': 'Y,B,R,L,Start,Select,L2,R2,L3'
        }
        assert b'jtbeta.zip' not in raw and raw.count(b'<rbf>jtcal50</rbf>') == 1
        packaged = raw.replace(b'<rbf>jtcal50</rbf>', f'<rbf>{STEM}</rbf>'.encode())
        assert packaged.replace(f'<rbf>{STEM}</rbf>'.encode(), b'<rbf>jtcal50</rbf>') == raw
        assert digest(packaged) == published[relative.as_posix()]['sha256'], relative
        assert len(packaged) == published[relative.as_posix()]['bytes'], relative
        assert setname == published[relative.as_posix()]['setname'], relative
        if dest is not None:
            target = dest / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(packaged)
    assert seen == SETS and len(manifest) == len(published) == len(seen)
    print('Caliber 50: one official MRA, 16-byte header, rotary controls and exact public launcher bytes verified')


def menu(directory, crt=False):
    raw = bytes.fromhex((directory / 'cfgstr.hex').read_text())
    assert len(raw) == 2048
    data = raw.rstrip(b'\0')
    assert data and b'\0' not in data and len(data) < 2048
    entries = data.split(b';')
    for text in (
        b'-,Enhanced Core: 2.1', b'HCP3-,LLAPI Driver: 1.2', b'HCP3-,Immediate Repoll: On',
        b'OC,Show credits on pause,Off,On', b'D7P2O8,P1 Autofire,Off,Hold',
        b'D7P2ON,P2 Autofire,Off,Hold', b'D8P2OPQ,P1 Speed,Normal,Slow,Fast',
        b'D9P2ORS,P2 Speed,Normal,Slow,Fast',
        b'P2-,SNAC: hold action + Start x3', b'P3,CONTROLLER GUIDE',
        b'oTV,Serial port,LLAPI 2P,SATURN 1P,DB9 1P,DB15 2P,SNES 2P,PCE 1P,NES 2P',
    ):
        assert text in entries, text
    assert any(entry.startswith(b'P2-,LLAPI: ') and b'BTN4' in entry and b'Shoot' in entry for entry in entries)
    for prefix in (b'HCP3-,P1: ', b'HCDEP3-,P2: '):
        assert any(entry.startswith(prefix) for entry in entries), prefix
    if crt:
        for prefix in (b'HFP1O[65:64],CRT deflicker', b'HFP1O[69:67],CRT height'):
            assert any(entry.startswith(prefix) for entry in entries), prefix
    assert data.count(b'Immediate Repoll') == 1 and data.count(b'Show credits') == 1
    for forbidden in (b'Immediate Repoll,On', b'DB15 OSD Combo', b'LLAPI Driver: 1.0',
                      b'P3 Autofire', b'P4 Autofire', b'1P hold for slow'):
        assert forbidden not in data, forbidden
    credits = bytes((int(word, 16) & 0x7f) + 0x20
                    for word in (directory / 'msg.hex').read_text().split())
    for text in (b'LLAPI Enhanced v1.2', b'LLAPI original: Kitrinx', b'UltimateMiSTer.com',
                 b'JOTEGO'):
        assert text in credits, text
    print('Caliber 50 actual Enhanced2.1/LLAPI1.2 menu:', len(data), '/ 2048 bytes')


def accepted_reports(root):
    reports = root / 'pilot-reports'
    timing = json.loads((reports / 'timing-acceptance.json').read_text())
    values = timing['worst_slack_ns']
    assert timing['accepted'] is True and set(values) == KINDS
    assert all(isinstance(value, (int, float)) and not isinstance(value, bool)
               and math.isfinite(value) and value >= 0 for value in values.values())
    seed = (reports / 'accepted-seed.txt').read_text().strip()
    assert seed in {'1', '2', '3'}
    attempt = reports / ('seed-' + seed)
    sta = (reports / 'jtcal50.sta.rpt').read_bytes()
    log = (reports / 'jtcal50.log').read_bytes()
    assert sta and sta == (attempt / f'seed-{seed}.sta.rpt').read_bytes()
    assert log and log == (attempt / 'jtcal50.log').read_bytes()
    assert (reports / 'timing-acceptance.json').read_bytes() == (attempt / f'timing-seed-{seed}.json').read_bytes()
    assert not (reports / 'jtcal50.timing.rpt').exists()
    assert re.search(r'20\.1\.1.*Build 720.*Lite Edition',
                     (reports / 'quartus-version.txt').read_text())
    return timing, int(seed)


def package(root, dest):
    assert not dest.exists(), dest
    source(root)
    timing, seed = accepted_reports(root)
    binary = root / 'release/mister/jtcal50.rbf'
    assert binary.stat().st_size > 1_000_000
    integration = os.environ.get('GITHUB_SHA') or subprocess.check_output(
        ['git', '-C', str(SUPPORT), 'rev-parse', 'HEAD'], text=True).strip()
    assert re.fullmatch(r'[0-9a-f]{40}', integration)
    arcade = dest / '_Arcade'
    output = arcade / 'cores' / (STEM + '.rbf')
    output.parent.mkdir(parents=True)
    shutil.copyfile(binary, output)
    mras(arcade)
    info = {'integration_commit': integration, 'upstream_commit': BASE,
            'accepted_seed': seed, 'timing': timing, 'hardware_validation': 'pending',
            'public_rbf': STEM, 'mra_count': 1, 'source_manifest_sha256':
            digest((SUPPORT / 'SOURCE-SHA256SUMS').read_bytes())}
    (dest / 'build-info.json').write_text(json.dumps(info, indent=2) + '\n')
    sums = ''.join(digest(path.read_bytes()) + '  ' + path.relative_to(dest).as_posix() + '\n'
                   for path in sorted(dest.rglob('*')) if path.is_file())
    assert len(sums.splitlines()) == 3
    (dest / 'SHA256SUMS').write_text(sums)
    print(sums)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='mode', required=True)
    sub.add_parser('mras')
    for command in ('apply', 'source', 'menu'):
        child = sub.add_parser(command)
        child.add_argument('root', type=Path)
        if command == 'menu':
            child.add_argument('--crt', action='store_true')
    child = sub.add_parser('package')
    child.add_argument('root', type=Path)
    child.add_argument('dest', type=Path)
    args = parser.parse_args()
    if args.mode == 'apply': apply(args.root)
    elif args.mode == 'source': source(args.root)
    elif args.mode == 'mras': mras()
    elif args.mode == 'menu': menu(args.root, args.crt)
    else: package(args.root, args.dest)
