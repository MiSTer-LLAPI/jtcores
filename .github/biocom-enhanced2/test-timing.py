"""Targeted fail-closed regression for the five-category TimeQuest receipt."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile

CHECKER=Path(__file__).with_name('check-biocom-timing.py').resolve()
KINDS=('setup','hold','recovery','removal','minimum pulse width')
BASE=''.join(f'Worst-case {kind} slack is 0.25 ns\n' for kind in KINDS)
CASES=[('positive',BASE,True),
       ('minimum',BASE+'Worst-case setup slack is 0.125 ns\n',True),
       ('missing',BASE.replace('Worst-case hold slack is 0.25 ns\n',''),False),
       ('negative',BASE+'Worst-case setup slack is -0.001 ns\n',False)]
CASES += [(token, BASE+f'Worst-case setup slack is {token} ns\n',False)
          for token in ('NaN','Inf','-Inf','1e999','invalid')]
for name,text,accepted in CASES:
    with tempfile.TemporaryDirectory() as directory:
        root=Path(directory)
        folder=root/'cores/biocom/mister/output_files'
        folder.mkdir(parents=True)
        (root/'pilot-reports').mkdir()
        (folder/'jtbiocom.sta.rpt').write_text(text)
        process=subprocess.run([sys.executable,str(CHECKER)],cwd=root,capture_output=True,text=True)
        assert (process.returncode==0) is accepted, (name,process.stdout,process.stderr)
        receipt=root/'pilot-reports/timing-acceptance.json'
        if accepted:
            data=json.loads(receipt.read_text())
            assert data['accepted'] is True
            assert data['worst_slack_ns']['setup']==(0.125 if name=='minimum' else 0.25)
        elif receipt.exists():
            assert json.loads(receipt.read_text())['accepted'] is False
        print('PASS timing gate:',name)
