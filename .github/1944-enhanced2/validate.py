"""Run the reviewed 1944 checks before Quartus; no ROMs or FPGA build required."""
from pathlib import Path
import argparse
import importlib.util
import os
import subprocess
import sys

import check

SUPPORT = Path(__file__).resolve().parent


def run(command, **kwargs):
    print('+ ' + ' '.join(map(str, command)), flush=True)
    subprocess.run(list(map(str, command)), check=True, **kwargs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--protocol-regression', action='store_true',
                        help='also run the unchanged eight accepted LLAPI 1.2 command cases')
    args = parser.parse_args()
    root, output = args.source.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    check.source(root)
    check.mra()
    env = dict(os.environ, JTROOT=str(root), JTFRAME=str(root/'modules/jtframe'),
               MODULES=str(root/'modules'), CORES=str(root/'cores'), JTBIN=str(root/'release'))
    binary = output/'jtframe'
    run(['go', 'build', '-buildvcs=false', '-o', binary, '.'],
        cwd=root/'modules/jtframe/src/jtframe', env=env)
    for command in [['cfgstr','1944','-t','mister','--nodbg'], ['msg','1944']]:
        run([binary, *command], cwd=output, env=env)
    with (output/'jt1944.qsf').open('w') as qsf:
        run([binary,'cfgstr','1944','-t','mister','--nodbg','-o','quartus'],
            cwd=output, env=env, stdout=qsf)
    check.menu(output)
    check.slow_fixture(root, output)
    hdl=root/'modules/jtframe/target/mister/hdl'
    run([sys.executable, SUPPORT/'verificar-autofire.py', output/'cfgstr.hex',
         output/'jt1944.qsf', hdl/'jtframe_mister.sv', '--tb', SUPPORT/'1944-controls-tb.sv',
         '--top','controls_1944_tb'])
    spec=importlib.util.spec_from_file_location('autofire_check', SUPPORT/'verificar-autofire.py')
    checker=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(checker)
    defines=checker.generated_definitions(output/'jt1944.qsf')
    flags=[f'-D{key}={value}' if value else f'-D{key}' for key,value in defines.items()]
    sources=[hdl/name for name in ('jtframe_serial_arcade.sv','jtframe_llapi_arcade.sv',
             'jtframe_llapi_protocol.sv','jtframe_snac_turbo.sv','joydb15.v')]
    for name, top, extra_flags, files in (
        ('snac', 'snac_1944_tb', ['-I'+str(output)], [SUPPORT/'1944-snac-turbo-tb.sv', *sources]),
        ('sinden', 'controls_1944_tb', ['-DJTFRAME_LIGHTGUN'],
         [SUPPORT/'1944-controls-tb.sv', hdl/'jtframe_mister_status.v', *sources]),
        ('turbo', 'turbo_default_tb', ['-I'+str(root/'cores/cps1/hdl')], [SUPPORT/'turbo_default_tb.sv']),
    ):
        image=output/(name+'.vvp')
        run(['iverilog','-g2012',*flags,*extra_flags,'-s',top,'-o',image,*files])
        run(['vvp','-N',image])
    # The unchanged protocol retains its accepted eight command cases. Running
    # them in CI also checks that the reconstructed pinned source is complete.
    cases=[(case,early) for case in range(4) for early in (0,1)]
    for case,early in cases if args.protocol_regression else ():
        image=output/f'command-{case}-{early}.vvp'
        run(['iverilog','-g2012','-DARCADE_DRIVER','-s','commands_tb',
             f'-Pcommands_tb.CASE={case}',f'-Pcommands_tb.EARLY={early}',
             '-o',image,SUPPORT/'llapi12-commands.sv',
             hdl/'jtframe_llapi_protocol.sv'])
        run(['vvp','-N',image])
    if not args.protocol_regression:
        print('Unchanged protocol command cases retained for CI; source hash verified locally.', flush=True)
    print('PASS: 1944 source, MRA, generated menu and control gates; FPGA/hardware not tested', flush=True)


if __name__ == '__main__':
    main()
