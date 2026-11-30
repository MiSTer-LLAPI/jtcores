"""Run Ajax source/menu/controller gates without Quartus or game ROMs."""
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
    parser.add_argument('--generated-project', type=Path,
                        help='verify the actual Quartus menu/QSF after a build')
    parser.add_argument('--post-build', action='store_true',
                        help='verify the actual generated definitions; pre-build already ran protocol/credits')
    args = parser.parse_args()
    if args.post_build and args.generated_project is None:
        parser.error('--post-build requires --generated-project')
    root, output = args.source.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    check.source(root)
    check.mras()
    hdl = root / 'modules/jtframe/target/mister/hdl'
    spec = importlib.util.spec_from_file_location('autofire_check', SUPPORT / 'verificar-autofire.py')
    checker = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(checker)

    def generated_checks(directory, label, lightgun=False):
        work = output / label
        work.mkdir(parents=True, exist_ok=True)
        qsf = directory / 'jtajax.qsf'
        check.menu(directory, lightgun=lightgun)
        run([sys.executable, SUPPORT / 'verificar-autofire.py', directory / 'cfgstr.hex',
             qsf, hdl / 'jtframe_mister.sv', '--static-only'])
        definitions = checker.generated_definitions(qsf)
        assert definitions['JTFRAME_BUTTONS'] == '3'
        assert definitions['JTFRAME_MCLK'] == '48000000'
        assert definitions['JTFRAME_HEADER'] == '8'
        assert definitions['JTFRAME_CREDITS_PAGES'] == '4'
        assert definitions['JTFRAME_JOY_DURL'] == '1'
        assert 'JTFRAME_CLK24' not in definitions
        assert 'JOIN_JOYSTICKS' not in definitions
        assert 'JTFRAME_LLAPI_ROTARY_ACTIONS' not in definitions
        assert 'JTFRAME_CRT480I' not in definitions
        assert ('JTFRAME_LIGHTGUN' in definitions) == lightgun
        flags = [f'-D{key}={value}' if value else f'-D{key}'
                 for key, value in definitions.items()]
        image = work / 'status-fields.vvp'
        run(['iverilog', '-g2012', *flags, '-s', 'status_fields_tb', '-o', image,
             SUPPORT / 'status-fields-tb.sv', hdl / 'jtframe_mister_status.v'])
        run(['vvp', '-N', image])
        run([sys.executable, SUPPORT / 'tests/run_ajax_regressions.py', root,
             '--output', work / 'controls', '--quartus-definitions', qsf])

    if args.post_build:
        generated_checks(args.generated_project.resolve(), 'quartus-actual')
        print('PASS: Ajax accepted source/MRA and actual Quartus-generated menu/status/controls; hardware pending', flush=True)
        return

    env = dict(os.environ, JTROOT=str(root), JTFRAME=str(root / 'modules/jtframe'),
               MODULES=str(root / 'modules'), CORES=str(root / 'cores'),
               JTBIN=str(root / 'release'))
    binary = output / 'jtframe'
    run(['go', 'build', '-buildvcs=false', '-o', binary, '.'],
        cwd=root / 'modules/jtframe/src/jtframe', env=env)
    for label, extra in [('actual', []), ('lightgun-interface', ['-d', 'JTFRAME_LIGHTGUN'])]:
        generated = output / label
        generated.mkdir(exist_ok=True)
        for command in ([binary, 'cfgstr', 'ajax', '-t', 'mister', '--nodbg', *extra],
                        [binary, 'msg', 'ajax']):
            run(command, cwd=generated, env=env)
        with (generated / 'jtajax.qsf').open('w') as handle:
            run([binary, 'cfgstr', 'ajax', '-t', 'mister', '--nodbg', *extra, '-o', 'quartus'],
                cwd=generated, env=env, stdout=handle)
        generated_checks(generated, label, lightgun=bool(extra))

    run([sys.executable, SUPPORT / 'test-build-receipts.py'])
    run([sys.executable, SUPPORT / 'test-timing.py'])
    for case in range(4):
        for early in (0, 1):
            image = output / f'command-{case}-{early}.vvp'
            run(['iverilog', '-g2012', '-DARCADE_DRIVER', '-s', 'commands_tb',
                 f'-Pcommands_tb.CASE={case}', f'-Pcommands_tb.EARLY={early}',
                 '-o', image, SUPPORT / 'llapi12-commands.sv', hdl / 'jtframe_llapi_protocol.sv'])
            run(['vvp', '-N', image])
    image = output / 'start-samples.vvp'
    run(['iverilog', '-g2012', '-s', 'start_samples_tb', '-o', image,
         SUPPORT / 'llapi12-start-samples.sv', hdl / 'jtframe_llapi_protocol.sv'])
    run(['vvp', '-N', image])
    run([sys.executable, SUPPORT / 'tests/run_ajax_credits.py', root, output / 'credits'])
    if args.generated_project:
        generated_checks(args.generated_project.resolve(), 'quartus-actual')
    print('PASS: Ajax source/MRA, real menu, SNAC/LLAPI controls and required regressions; hardware pending', flush=True)


if __name__ == '__main__':
    main()
