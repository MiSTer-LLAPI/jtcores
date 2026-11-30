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
# Decode no game ROMs. Keep strict JTFRAME and the separate five-category gate.
jtframe mra --nodbg --skipROM --skipPocket --skipMRA pktgal
test -s cores/pktgal/hdl/jtpktgal_header.v
unset JTFRAME_EASY_STA JTFRAME_NOSTA
rm -f release/mister/jtpktgal.rbf pilot-reports/accepted-seed.txt \
    pilot-reports/timing-acceptance.json pilot-reports/jtpktgal.sta.rpt \
    pilot-reports/jtpktgal.log pilot-reports/jtpktgal.timing.rpt
success=0
for seed in 1 2 3; do
    attempt="pilot-reports/seed-$seed"
    mkdir -p "$attempt"
    rm -f pilot-reports/timing-acceptance.json
    # A missing report must never be replaced by a previous seed's STA.
    python3 - "$attempt" <<'PYCLEAN'
from pathlib import Path
import sys
for old in Path(sys.argv[1]).iterdir():
    if old.is_file():
        old.unlink()
for old in Path('log/mister').glob('jtpktgal*'):
    if old.is_file():
        old.unlink()
for report in Path('cores/pktgal/mister').rglob('jtpktgal.sta.rpt'):
    report.unlink()
PYCLEAN
    printf "Starting pktgal Quartus seed %s at %s\n" "$seed" "$(date -u +%FT%TZ)"
    compiled=0
    if jtcore pktgal -mister --nodbg --nolinter --clean --seed "$seed" > "pilot-reports/seed-$seed.log" 2>&1; then
        compiled=1
    fi
    cp -f log/mister/jtpktgal* "$attempt/" 2>/dev/null || true
    timing=0
    if python3 tests/llapi/check-pktgal-timing.py > "$attempt/timing-check.log" 2>&1; then
        timing=1
    fi
    cat "$attempt/timing-check.log"
    python3 - "$attempt" "$seed" <<'PYCOPY'
from pathlib import Path
import shutil,sys
attempt=Path(sys.argv[1])
seed=sys.argv[2]
reports=list(Path('cores/pktgal/mister').rglob('jtpktgal.sta.rpt'))
if len(reports)==1:
    shutil.copyfile(reports[0], attempt/f'seed-{seed}.sta.rpt')
receipt=Path('pilot-reports/timing-acceptance.json')
if receipt.exists():
    shutil.copyfile(receipt, attempt/f'timing-seed-{seed}.json')
PYCOPY
    if test "$compiled" = 1 && test "$timing" = 1; then
        # jtcore emits timing.rpt only for negative slack. The original STA
        # and compile log are the canonical evidence for the accepted attempt.
        test -s "$attempt/jtpktgal.log"
        cp "$attempt/seed-$seed.sta.rpt" pilot-reports/jtpktgal.sta.rpt
        cp "$attempt/jtpktgal.log" pilot-reports/jtpktgal.log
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
