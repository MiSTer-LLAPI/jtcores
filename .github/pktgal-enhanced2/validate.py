"""Run Pocket Gal source/menu/controller checks without Quartus or game ROMs."""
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
                        help='also verify the actual Quartus menu/QSF after a build')
    parser.add_argument('--post-build', action='store_true',
                        help='repeat generated-definition checks; pre-build already ran wire/protocol suites')
    args = parser.parse_args()
    root, output = args.source.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    check.source(root)
    check.mras()
    env = dict(os.environ, JTROOT=str(root), JTFRAME=str(root / 'modules/jtframe'),
               MODULES=str(root / 'modules'), CORES=str(root / 'cores'),
               JTBIN=str(root / 'release'))
    binary = output / 'jtframe'
    run(['go', 'build', '-buildvcs=false', '-o', binary, '.'],
        cwd=root / 'modules/jtframe/src/jtframe', env=env)
    hdl = root / 'modules/jtframe/target/mister/hdl'
    spec = importlib.util.spec_from_file_location('autofire_check', SUPPORT / 'verificar-autofire.py')
    checker = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(checker)
    sources = [hdl / name for name in ('jtframe_serial_arcade.sv', 'jtframe_llapi_arcade.sv',
                                      'jtframe_llapi_protocol.sv', 'jtframe_snac_turbo.sv', 'joydb15.v')]

    variants = [('actual', [])]
    if not args.post_build:
        variants.append(('lightgun-crt-interface', ['-d', 'JTFRAME_LIGHTGUN,JTFRAME_CRT480I']))
    for label, extra in variants:
        generated = output / label
        generated.mkdir(exist_ok=True)
        for command in ([binary, 'cfgstr', 'pktgal', '-t', 'mister', '--nodbg', *extra],
                        [binary, 'msg', 'pktgal']):
            run(command, cwd=generated, env=env)
        qsf = generated / 'jtpktgal.qsf'
        with qsf.open('w') as handle:
            run([binary, 'cfgstr', 'pktgal', '-t', 'mister', '--nodbg', *extra, '-o', 'quartus'],
                cwd=generated, env=env, stdout=handle)
        check.menu(generated, crt=bool(extra))
        run([sys.executable, SUPPORT / 'verificar-autofire.py', generated / 'cfgstr.hex',
             qsf, hdl / 'jtframe_mister.sv', '--tb', SUPPORT / 'pktgal-controls-tb.sv',
             '--top', 'controls_pktgal_tb'])
        if label == 'actual':
            definitions = checker.generated_definitions(qsf)
            flags = [f'-D{key}={value}' if value else f'-D{key}'
                     for key, value in definitions.items()]
            for bench, top, files in (
                ('manual-map', 'pocketgal_controls_tb', [SUPPORT / 'controls_tb.sv', hdl / 'jtframe_llapi_arcade.sv']),
                ('snac-saved', 'snac_turbo_tb', [SUPPORT / 'snac_turbo_tb.sv', *sources]),
                ('snac-wires', 'snac_wires_tb', [SUPPORT / 'snac_wires_tb.sv', *sources]),
            ):
                image = generated / (bench + '.vvp')
                run(['iverilog', '-g2012', *flags, '-s', top, '-o', image, *files])
                run(['vvp', '-N', image])

    if args.generated_project:
        project = args.generated_project.resolve()
        check.menu(project)
        run([sys.executable, SUPPORT / 'verificar-autofire.py', project / 'cfgstr.hex',
             project / 'jtpktgal.qsf', hdl / 'jtframe_mister.sv',
             '--tb', SUPPORT / 'pktgal-controls-tb.sv', '--top', 'controls_pktgal_tb'])

    if not args.post_build:
        run([sys.executable, SUPPORT / 'test-build-receipts.py'])
        run([sys.executable, SUPPORT / 'test-timing.py'])
        run(['bash', SUPPORT / 'simulate.sh', root])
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
    print('PASS: Pocket Gal source/MRAs, generated menu, two-player controls and required regressions; hardware pending', flush=True)


if __name__ == '__main__':
    main()
