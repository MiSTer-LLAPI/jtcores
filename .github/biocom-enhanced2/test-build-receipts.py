"""Synthetic control-flow test of build-biocom.sh; never invokes Quartus."""
from pathlib import Path
import json
import hashlib
import os
import subprocess
import sys
import tempfile

SUPPORT = Path(__file__).resolve().parent
BUILD = (SUPPORT / 'build-biocom.sh').read_text()
FAKE = '''#!{python}
from pathlib import Path
import os,sys
seed=int(sys.argv[sys.argv.index('--seed')+1])
case=os.environ['SYNTHETIC_SCENARIO']
with Path('calls.txt').open('a') as f:f.write(str(seed)+'\\n')
folder=Path('cores/biocom/mister/output_files');folder.mkdir(parents=True,exist_ok=True)
logs=Path('log/mister');logs.mkdir(parents=True,exist_ok=True)
if not(case=='missing_qsf' and seed==2):
 qsf_seed=1 if case=='wrong_qsf_seed' and seed==2 else seed
 (folder.parent/'jtbiocom.qsf').write_text('# SYNTHETIC actual seed='+str(seed)+'\\nset_global_assignment -name seed '+str(qsf_seed)+'\\n')
if not(case=='missing_logs' and seed==2):
 (logs/'jtbiocom.log').write_text('SYNTHETIC seed='+str(seed)+'\\n')
if seed==1 and case!='compile_error':
 (logs/'jtbiocom.timing.rpt').write_text('SYNTHETIC negative-slack diagnostic seed=1\\n')
if not(case=='missing_sta' and seed==2):
 values={{name:'0.25' for name in ('setup','hold','recovery','removal','minimum pulse width')}}
 if seed==1 and case!='compile_error':values['setup']='-0.125'
 if case=='nonfinite' and seed==2:values['setup']='NaN'
 raw='SYNTHETIC seed='+str(seed)+'\\n'+''.join('Worst-case '+name+' slack is '+value+' ns\\n' for name,value in values.items())
 (folder/'jtbiocom.sta.rpt').write_text(raw)
if case=='compile_error':
 print('Synthetic compiler error');sys.exit(2)
if seed==1:
 print('FAIL');sys.exit(1)
Path('release/mister').mkdir(parents=True,exist_ok=True)
Path('release/mister/jtbiocom.rbf').write_bytes(b'SYNTHETIC ONLY')
'''

results=[]
for case in ('retry_accept','missing_sta','nonfinite','compile_error','missing_logs','missing_qsf','wrong_qsf_seed'):
    with tempfile.TemporaryDirectory(prefix='biocom-build-fixture-') as temporary:
        root=Path(temporary)
        for name in ('modules/jtframe/bin','modules/jtframe/src/jtframe','tools','tests/llapi','pilot-reports','log/mister'):
            (root/name).mkdir(parents=True,exist_ok=True)
        (root/'tests/llapi/check-biocom-timing.py').write_bytes((SUPPORT/'check-biocom-timing.py').read_bytes())
        fake=root/'modules/jtframe/bin/jtcore';fake.write_text(FAKE.format(python=sys.executable));fake.chmod(0o755)
        go=root/'tools/go';go.write_text('#!/bin/sh\nexit 0\n');go.chmod(0o755)
        for name in ('jtbiocom.log','jtbiocom.timing.rpt'):
            (root/'log/mister'/name).write_text('SYNTHETIC STALE SEED 0\n')
            (root/'pilot-reports'/name).write_text('SYNTHETIC STALE SEED 0\n')
        (root/'pilot-reports/accepted-seed.txt').write_text('3\n')
        (root/'pilot-reports/jtbiocom.sta.rpt').write_text('SYNTHETIC STALE SEED 0\n')
        (root/'pilot-reports/jtbiocom.qsf').write_text('SYNTHETIC STALE SEED 0\n')
        (root/'cores/biocom/mister').mkdir(parents=True)
        (root/'cores/biocom/mister/jtbiocom.qsf').write_text('SYNTHETIC STALE SEED 0\n')
        script=BUILD.replace('cd /jtcores\n',f'cd "{root}"\n')
        script=script.replace('git config --global --add safe.directory /jtcores',': # No global Git mutation in synthetic test')
        script=script.replace('export JTROOT=/jtcores',f'export JTROOT="{root}"')
        script=script.replace('/tmp/llapi-tools',str(root/'tools')).replace('/tmp/llapi-support',str(root/'support'))
        environment=os.environ.copy();environment['SYNTHETIC_SCENARIO']=case
        process=subprocess.run(['bash','-c',script],cwd=root,env=environment,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        calls=(root/'calls.txt').read_text().splitlines()
        reports=root/'pilot-reports';accepted=reports/'accepted-seed.txt'
        if case=='retry_accept':
            assert process.returncode==0,process.stdout
            assert calls==['1','2'] and accepted.read_text()=='2\n'
            assert (reports/'jtbiocom.sta.rpt').read_bytes()==(reports/'seed-2/seed-2.sta.rpt').read_bytes()
            assert 'seed=2' in (reports/'jtbiocom.sta.rpt').read_text()
            assert (reports/'jtbiocom.log').read_bytes()==(reports/'seed-2/jtbiocom.log').read_bytes()==b'SYNTHETIC seed=2\n'
            assert (reports/'jtbiocom.qsf').read_bytes()==(reports/'seed-2/jtbiocom.qsf').read_bytes()==(root/'cores/biocom/mister/jtbiocom.qsf').read_bytes()
            assert (reports/'jtbiocom.qsf').read_bytes()==b'# SYNTHETIC actual seed=2\nset_global_assignment -name seed 2\n'
            assert not (reports/'seed-2/jtbiocom.timing.rpt').exists(), 'jtcore does not create a negative-slack diagnostic for a passing seed'
            assert (reports/'seed-1/jtbiocom.timing.rpt').read_bytes()==b'SYNTHETIC negative-slack diagnostic seed=1\n'
            assert len(list(reports.rglob('timing-acceptance.json')))==1
            assert len(list(reports.rglob('accepted-seed.txt')))==1
            assert (reports/'seed-1/timing-seed-1.json').exists()
        else:
            assert process.returncode!=0 and not accepted.exists(),process.stdout
            assert calls==(['1'] if case=='compile_error' else ['1','2'])
            assert not (reports/'jtbiocom.log').exists(), 'A failed seed left a canonical/stale final log'
            assert not (reports/'jtbiocom.sta.rpt').exists(), 'A failed seed left a canonical/stale STA'
            assert not (reports/'jtbiocom.qsf').exists(), 'A failed seed left a canonical/stale QSF'
            if case=='missing_qsf':
                assert not (reports/'seed-2/jtbiocom.qsf').exists(), 'A previous attempt supplied the missing QSF'
        assert not (reports/'jtbiocom.timing.rpt').exists(), 'A failed seed diagnostic became a canonical/stale final report'
        results.append({'case':case,'pass':True,'attempted_seeds':calls,'accepted_seed':2 if case=='retry_accept' else None})
        print('PASS synthetic build receipt:',case)

summary = {
    'synthetic_only':True,'quartus_invoked':False,
    'jtcore_diagnostic_contract':'jtbiocom.timing.rpt exists only for negative slack, not for the accepted seed',
    'qsf_contract':'accepted actual project, per-seed and canonical QSF are byte identical, nonempty and name only the accepted seed',
    'build_script_sha256':hashlib.sha256(BUILD.encode()).hexdigest(),
    'timing_parser_sha256':hashlib.sha256((SUPPORT/'check-biocom-timing.py').read_bytes()).hexdigest(),
    'results':results}
print(json.dumps(summary,indent=2))
