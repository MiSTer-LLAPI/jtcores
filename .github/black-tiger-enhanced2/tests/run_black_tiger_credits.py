"""Reuse reviewed credits/HPS cases against the real, selected Black Tiger source."""
from pathlib import Path
import argparse
from datetime import datetime, timezone
import hashlib
import json
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('source', type=Path)
parser.add_argument('output', type=Path)
args = parser.parse_args()
source = args.source.resolve()
output = args.output.resolve()
output.mkdir(parents=True, exist_ok=True)
support = Path(__file__).resolve().parent
frame = source / 'modules/jtframe'
hdl = frame / 'target/mister/hdl'
inputs = [frame / 'hdl/jtframe_board.v', hdl / 'sys/hps_io.sv',
          hdl / 'jtframe_llapi_arcade.sv', hdl / 'jtframe_llapi_protocol.sv']
hashes = {str(path): hashlib.sha256(path.read_bytes()).hexdigest() for path in inputs}
with TemporaryDirectory(prefix='black-tiger-credits-') as directory:
    scratch = Path(directory)
    tests = scratch / 'testes'
    files = scratch / 'fontes'
    (tests / 'referencia').mkdir(parents=True)
    files.mkdir()
    for name in ('creditos_pausa.py', 'creditos_select_tb.sv', 'referencia/status-select.hex'):
        shutil.copyfile(support / Path(name).name, tests / name)
    for path in inputs:
        shutil.copyfile(path, files / path.name)
    result = subprocess.run([sys.executable, tests / 'creditos_pausa.py'],
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    (output / 'credits-hps.log').write_text(result.stdout)
    print(result.stdout, end='')
    assert result.returncode == 0, 'Credits/HPS regressions failed; see credits-hps.log'
unchanged = all(hashlib.sha256(Path(path).read_bytes()).hexdigest() == value
                for path, value in hashes.items())
assert unchanged, 'Source changed during credits/HPS tests'
record = {'status': 'PASS', 'checked_at_utc': datetime.now(timezone.utc).isoformat(),
          'scope': '1024 credits/OSD combinations and four 128-bit HPS status frames; '
                   'Off/On/Off/On, pause/OSD visibility, forced Immediate Repoll on both ports. '
                   'This is simulation, not physical hardware validation.',
          'inputs_unchanged': unchanged, 'input_sha256': hashes,
          'log_sha256': hashlib.sha256((output / 'credits-hps.log').read_bytes()).hexdigest()}
(output / 'summary.json').write_text(json.dumps(record, indent=2) + '\n')
