"""Verify Ajax's pinned effective source, preserved launcher and accepted build."""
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
BASE = '660989b25f735814224dc3535db931041861f568'
BASE_REPOSITORY = 'jotego/jtcores'
STEM = 'jtajax_llapi10'
KINDS = {'setup', 'hold', 'recovery', 'removal', 'minimum pulse width'}
DRIVER = 'e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a'
SNAC = 'c1076b6c67f87148c58de666a49c2188bf28a78bfabf89d4f01d8ba56d9bada1'
PUBLIC_MRA = '39da0bd47560015e8064f7feaee83f953d0f8ea8a8abec88c9a89b59c4fb192b'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def provenance():
    return json.loads((SUPPORT / 'PROVENANCE.json').read_text())


def apply(root):
    assert subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD'], text=True).strip() == BASE
    record = provenance()
    assert record['base_upstream'] == BASE
    assert record['base_repository'] == BASE_REPOSITORY
    for name, expected in record['before'].items():
        path = root / name
        assert (digest(path.read_bytes()) if path.exists() else None) == expected, name
    assert [patch['result'] for patch in record['patches']] == ['accepted', 'candidate']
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
    assert digest((hdl / 'jtframe_llapi_protocol.sv').read_bytes()) == DRIVER
    assert digest((hdl / 'jtframe_snac_turbo.sv').read_bytes()) == SNAC
    definitions = (root / 'cores/ajax/cfg/macros.def').read_text()
    for entry in ('CORENAME=JTAJAX', 'JTFRAME_BUTTONS=3', 'JTFRAME_STEREO', 'JTFRAME_PXLCLK=6',
                  'JTFRAME_JOY_DURL', 'JTFRAME_VERTICAL', 'JTFRAME_HEADER=8',
                  'JTFRAME_CREDITS_PAGES=4', 'JTFRAME_ENHANCED_FIXED_OPTIONS',
                  'JTFRAME_LLAPI_HOLD_AUTOFIRE', 'JTFRAME_CREDITS_DEFAULT_OFF'):
        assert entry in definitions, entry
    assert 'JOIN_JOYSTICKS' not in definitions
    assert 'JTFRAME_CLK24' not in definitions
    assert 'JTFRAME_LLAPI_ROTARY_ACTIONS' not in definitions
    status = (hdl / 'jtframe_mister_status.v').read_text()
    assert 'crt_on' not in status and 'JTFRAME_CRT480I' not in status
    assert 'native_hold' not in (hdl / 'jtframe_serial_arcade.sv').read_text()
    print('Ajax pinned 660989 source hashes, accepted LLAPI1.2/SNAC and original three-action single game joystick interface verified')


def mras(dest=None):
    manifest = dict(row.split('  ', 1)[::-1]
                    for row in (SUPPORT / 'MRA-SHA256SUMS').read_text().splitlines())
    paths = sorted((SUPPORT / 'mras').rglob('*.mra'))
    assert len(paths) == len(manifest) == 1
    path = paths[0]
    relative = path.relative_to(SUPPORT / 'mras')
    assert relative.as_posix() == 'Ajax.mra'
    raw = path.read_bytes()
    assert digest(raw) == manifest['Ajax.mra']
    # The reviewed source launcher is byte identical to the pinned official
    # MRA. Packaging may change only its RBF tag to the existing public name.
    assert digest(raw) == '3bd79f9abb7d9cdd26bc62bbac79b5b138d25f3a7c6809a1344c95804485942d'
    root = ET.fromstring(raw)
    assert root.findtext('setname') == 'ajax'
    assert root.findtext('name') == 'Ajax'
    assert root.findtext('rbf') == 'jtajax' and root.findtext('players') == '2'
    assert root.find('buttons').attrib == {
        'count': '3', 'names': 'Machine Gun,Missile,Super Weapon,Start,Coin,Core credits',
        'default': 'A,B,X,Start,Select,-'}
    # Preserve Ajax's original eight-byte header and its bank/rotation metadata.
    parts = list(root.find('rom[@index="0"]'))
    assert parts[0].tag == 'part' and parts[0].attrib == {}
    assert (parts[0].text or '').split() == ['00'] * 8
    assert [part.attrib for part in parts[1:3]] == [
        {'name': '770_m01.n11', 'crc': '4a64e53a'},
        {'name': '770_l02.n12', 'crc': 'ad7d592b'}]
    assert (root.find('rom[@index="1"]/part').text or '').strip() == '21 80'
    switches = root.find('switches')
    assert switches.get('default') == 'ff,5a,ff'
    upright = [dip for dip in switches.findall('dip') if dip.get('name') == 'Upright Controls']
    assert len(upright) == 1 and upright[0].get('bits') == '17' and upright[0].get('ids') == 'Dual,Single'
    assert b'jtbeta.zip' not in raw
    assert raw.count(b'<rbf>jtajax</rbf>') == 1
    packaged = raw.replace(b'<rbf>jtajax</rbf>', f'<rbf>{STEM}</rbf>'.encode())
    assert digest(packaged) == PUBLIC_MRA and len(packaged) == 6644
    public = provenance()['public_distribution']['mras']['Ajax.mra']
    assert public['sha256'] == PUBLIC_MRA and public['setname'] == 'ajax' and public['bytes'] == 6644
    if dest is not None:
        target = dest / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(packaged)
    print('Ajax: one official MRA, original eight-byte ROM header/DIPs, three actions and exact public launcher bytes verified')


def menu(directory, lightgun=False):
    raw = bytes.fromhex((directory / 'cfgstr.hex').read_text())
    assert len(raw) == 2048
    data = raw.rstrip(b'\0')
    assert data and b'\0' not in data and len(data) < 2048
    entries = data.split(b';')
    for entry in (
        b'-,Enhanced Core: 2.1', b'HCP3-,LLAPI Driver: 1.2', b'HCP3-,Immediate Repoll: On',
        b'OC,Show credits on pause,Off,On', b'D7P2O8,P1 Autofire,Off,Hold',
        b'D7P2ON,P2 Autofire,Off,Hold', b'D8P2OPQ,P1 Speed,Normal,Slow,Fast',
        b'D9P2ORS,P2 Speed,Normal,Slow,Fast', b'P2-,LLAPI: BTN4 for Machine Gun',
        b'P2-,SNAC: hold action + Start x3', b'P3,CONTROLLER GUIDE',
        b'oTV,Serial port,LLAPI 2P,SATURN 1P,DB9 1P,DB15 2P,SNES 2P,PCE 1P,NES 2P',
    ):
        assert entry in entries, entry
    for prefix in (b'HCP3-,P1: ', b'HCP3-,P2: '):
        assert any(entry.startswith(prefix) for entry in entries), prefix
    if lightgun:
        assert b'H6OV,Sinden Lightgun,Off,On' in entries
    assert data.count(b'Immediate Repoll') == data.count(b'Show credits') == 1
    for forbidden in (b'Immediate Repoll,On', b'DB15 OSD Combo', b'LLAPI Driver: 0.5.0',
                      b'LLAPI Driver: 1.0', b'P3 Autofire', b'P4 Autofire', b'1P hold for slow',
                      b'CRT deflicker', b'BTN4 or BTN3 for Attack'):
        assert forbidden not in data, forbidden
    credits = bytes((int(word, 16) & 0x7f) + 0x20 for word in (directory / 'msg.hex').read_text().split())
    assert len(credits) == 4096, 'Ajax must retain all four original credit pages'
    for text in (b'LLAPI Enhanced v1.2', b'LLAPI original: Kitrinx', b'UltimateMiSTer.com', b'JOTEGO', b'Vitor Duarte'):
        assert text in credits, text
    print('Ajax actual Enhanced2.1/LLAPI1.2 menu:', len(data), '/ 2048 bytes')


def accepted_reports(root):
    reports = root / 'pilot-reports'
    timing = json.loads((reports / 'timing-acceptance.json').read_text())
    values = timing['worst_slack_ns']
    assert timing['accepted'] is True and set(values) == KINDS
    assert all(isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and v >= 0
               for v in values.values())
    seed = (reports / 'accepted-seed.txt').read_text().strip()
    assert seed in {'1', '2', '3'}
    attempt = reports / ('seed-' + seed)
    for name, per_seed in [('jtajax.sta.rpt', f'seed-{seed}.sta.rpt'),
                           ('jtajax.log', 'jtajax.log'), ('jtajax.qsf', 'jtajax.qsf'),
                           ('timing-acceptance.json', f'timing-seed-{seed}.json')]:
        data = (reports / name).read_bytes()
        assert data and data == (attempt / per_seed).read_bytes(), name
    qsf = (reports / 'jtajax.qsf').read_bytes()
    assert qsf == (root / 'cores/ajax/mister/jtajax.qsf').read_bytes()
    assert re.findall(r'(?im)^\s*set_global_assignment\s+-name\s+seed\s+(\d+)\s*$', qsf.decode()) == [seed]
    assert not (reports / 'jtajax.timing.rpt').exists()
    assert re.search(r'20\.1\.1.*Build 720.*Lite Edition', (reports / 'quartus-version.txt').read_text())
    return timing, int(seed), digest(qsf)


def package(root, dest):
    assert not dest.exists(), dest
    source(root)
    timing, seed, qsf_sha = accepted_reports(root)
    binary = root / 'release/mister/jtajax.rbf'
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
            'base_repository': BASE_REPOSITORY, 'accepted_seed': seed,
            'timing': timing, 'hardware_validation': 'pending', 'public_rbf': STEM,
            'mra_count': 1, 'source_manifest_sha256': digest((SUPPORT / 'SOURCE-SHA256SUMS').read_bytes()),
            'quartus_qsf_sha256': qsf_sha}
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
        if command == 'menu': child.add_argument('--lightgun', action='store_true')
    child = sub.add_parser('package')
    child.add_argument('root', type=Path)
    child.add_argument('dest', type=Path)
    args = parser.parse_args()
    if args.mode == 'apply': apply(args.root)
    elif args.mode == 'source': source(args.root)
    elif args.mode == 'mras': mras()
    elif args.mode == 'menu': menu(args.root, args.lightgun)
    else: package(args.root, args.dest)
