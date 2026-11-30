#!/usr/bin/env bash
set -euo pipefail
# Run inside Jotego's public jtcore20 build container, with this repo at /jtcores.
cd /jtcores
# The container runs as root; trust only this mounted source checkout.
git config --global --add safe.directory /jtcores
export JTROOT=/jtcores
export JTFRAME=$JTROOT/modules/jtframe
export MODULES=$JTROOT/modules
export CORES=$JTROOT/cores
export JTBIN=$JTROOT/release
export RLS=$JTBIN
export MRA=$JTBIN/mra
export ROM=$JTROOT/rom
export POCKET=$JTFRAME/target/pocket
export JTUTIL=/tmp/llapi-support
export PATH=/tmp/llapi-tools:$JTFRAME/bin:/usr/local/go/bin:$PATH
mkdir -p /tmp/llapi-tools "$JTUTIL" "$JTBIN" pilot-reports
# Set only build variables; do not source scripts that override CODEX_HOME.
(cd "$JTFRAME/src/jtframe" && go build -o /tmp/llapi-tools/jtframe .)
# Use the preserved official Bionic Commando MRA; do not decode game ROMs.
# Strict JTFRAME and the separate five-category gate both remain enabled.
unset JTFRAME_EASY_STA JTFRAME_NOSTA
rm -f release/mister/jtbiocom.rbf pilot-reports/accepted-seed.txt \
    pilot-reports/timing-acceptance.json pilot-reports/jtbiocom.sta.rpt \
    pilot-reports/jtbiocom.log pilot-reports/jtbiocom.qsf pilot-reports/jtbiocom.timing.rpt
success=0
for seed in 1 2 3; do
    attempt="pilot-reports/seed-$seed"
    mkdir -p "$attempt"
    rm -f pilot-reports/timing-acceptance.json
    # A missing report/configuration must never be replaced by a previous seed.
    python3 - "$attempt" <<'PYCLEAN'
from pathlib import Path
import sys
for old in Path(sys.argv[1]).iterdir():
    if old.is_file():
        old.unlink()
for old in Path('log/mister').glob('jtbiocom*'):
    if old.is_file():
        old.unlink()
for report in Path('cores/biocom/mister').rglob('jtbiocom.sta.rpt'):
    report.unlink()
qsf=Path('cores/biocom/mister/jtbiocom.qsf')
if qsf.exists():
    qsf.unlink()
PYCLEAN
    printf "Starting biocom Quartus seed %s at %s\n" "$seed" "$(date -u +%FT%TZ)"
    compiled=0
    if jtcore biocom -mister --nodbg --nolinter --clean --seed "$seed" > "pilot-reports/seed-$seed.log" 2>&1; then
        compiled=1
    fi
    cp -f log/mister/jtbiocom* "$attempt/" 2>/dev/null || true
    timing=0
    if python3 tests/llapi/check-biocom-timing.py > "$attempt/timing-check.log" 2>&1; then
        timing=1
    fi
    cat "$attempt/timing-check.log"
    python3 - "$attempt" "$seed" <<'PYCOPY'
from pathlib import Path
import shutil,sys
attempt=Path(sys.argv[1])
seed=sys.argv[2]
reports=list(Path('cores/biocom/mister').rglob('jtbiocom.sta.rpt'))
if len(reports)==1:
    shutil.copyfile(reports[0], attempt/f'seed-{seed}.sta.rpt')
receipt=Path('pilot-reports/timing-acceptance.json')
if receipt.exists():
    shutil.copyfile(receipt, attempt/f'timing-seed-{seed}.json')
qsf=Path('cores/biocom/mister/jtbiocom.qsf')
if qsf.is_file():
    shutil.copyfile(qsf, attempt/'jtbiocom.qsf')
PYCOPY
    if test "$compiled" = 1 && test "$timing" = 1; then
        # jtcore emits timing.rpt only for negative slack. The original STA
        # and compile log are the canonical evidence for the accepted attempt.
        test -s "$attempt/jtbiocom.log"
        python3 - "$attempt" "$seed" <<'PYQSF'
from pathlib import Path
import re,sys
qsf=Path(sys.argv[1])/'jtbiocom.qsf'
raw=qsf.read_bytes()
assert raw, 'Missing/empty original Quartus QSF'
seeds=re.findall(r'(?im)^\s*set_global_assignment\s+-name\s+seed\s+(\d+)\s*$', raw.decode())
assert seeds==[sys.argv[2]], ('Original QSF seed does not match accepted attempt', seeds)
PYQSF
        cp "$attempt/seed-$seed.sta.rpt" pilot-reports/jtbiocom.sta.rpt
        cp "$attempt/jtbiocom.log" pilot-reports/jtbiocom.log
        cp "$attempt/jtbiocom.qsf" pilot-reports/jtbiocom.qsf
        printf '%s\n' "$seed" > pilot-reports/accepted-seed.txt
        printf "Seed %s accepted: compilation and all five timing categories passed at %s\n" "$seed" "$(date -u +%FT%TZ)"
        success=1
        break
    fi
    printf "Seed %s rejected at %s (compile=%s, five-category gate=%s)\n" "$seed" "$(date -u +%FT%TZ)" "$compiled" "$timing"
    # Retry only a complete, finite timing failure. Tool/source errors and
    # malformed/missing STA reports require review instead of a seed retry.
    if test "$compiled" != 1 && ! grep -q '^FAIL$' "pilot-reports/seed-$seed.log"; then
        tail -100 "pilot-reports/seed-$seed.log"
        exit 1
    fi
    python3 - <<'PYRETRY'
from pathlib import Path
import json,math
receipt=json.loads(Path('pilot-reports/timing-acceptance.json').read_text())
values=receipt['worst_slack_ns']
assert receipt['accepted'] is False
assert set(values)=={'setup','hold','recovery','removal','minimum pulse width'}
assert all(math.isfinite(value) for value in values.values())
assert any(value<0 for value in values.values())
PYRETRY
done
if test "$success" != 1; then
    echo 'No seed passed compilation and strict timing acceptance.'
    exit 1
fi
