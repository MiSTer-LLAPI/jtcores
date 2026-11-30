"""Accept an RBF only after all reported worst-case slack values are >= 0."""
from pathlib import Path
import json
import math
import re

reports = list(Path('cores/biocom/mister').rglob('jtbiocom.sta.rpt'))
if len(reports) != 1:
    raise SystemExit(f'Expected one timing report, found {len(reports)}')
report = reports[0].read_text(errors='replace')
values = [(kind.strip(), float(value)) for kind, value in re.findall(
    r'Worst-case ([A-Za-z ]+?) slack is\s+(\S+)', report)]
required = {'setup', 'hold', 'recovery', 'removal', 'minimum pulse width'}
if any(not math.isfinite(value) for _, value in values):
    raise SystemExit('Non-finite timing slack: no test RBF will be packaged.')
found = {kind for kind, _ in values}
if not required.issubset(found):
    raise SystemExit(f'Missing timing categories: {required - found}')
worst = {kind: min(value for key, value in values if key == kind) for kind in sorted(required)}
result = {'report': str(reports[0]), 'worst_slack_ns': worst,
          'accepted': all(value >= 0 for _, value in values)}
Path('pilot-reports/timing-acceptance.json').write_text(json.dumps(result, indent=2)+'\n')
print(json.dumps(result, indent=2))
if not result['accepted']:
    raise SystemExit('Timing failed: no test RBF will be packaged.')
