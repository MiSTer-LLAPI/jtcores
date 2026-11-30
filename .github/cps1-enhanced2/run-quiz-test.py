"""Exercise both four-answer quizzes through the real CPS1 CPU input path."""
from pathlib import Path
import argparse
import importlib.util
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("source", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--qsf", type=Path)
args = parser.parse_args()
support = Path(__file__).resolve().parent
root = args.source.resolve()
hdl = root / "modules/jtframe/target/mister/hdl"
common = root / "modules/jtframe/hdl"
if args.qsf:
    spec = importlib.util.spec_from_file_location("menu_check", support / "verificar-autofire.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    defines = module.generated_definitions(args.qsf)
    assert defines.get("JTFRAME_BUTTONS") == "6" and "CPS1" in defines
else:
    defines = {name: "1" for name in (
        "CPS1", "JTFRAME_LLAPI_EXTRA_ACTIONS", "JTFRAME_ENHANCED_CONTROLS",
        "JTFRAME_LLAPI_HOLD_AUTOFIRE", "JTFRAME_CPS1_MULTIPLAYER_AUTOFIRE")}
    defines["JTFRAME_SNAC_TURBO_MASK"] = "63"
    # Reviewed CPS1 configuration; the post-build invocation reads the real QSF.
    defines["JTFRAME_MCLK"] = "96000000"
    defines["JTFRAME_NOMULTIWAY"] = "1"
    defines["JTFRAME_BUTTONS"] = "6"
flags = [f"-D{k}={v}" if v else f"-D{k}" for k, v in defines.items()]
libraries = sorted({p.parent for p in common.rglob("*.v")})
sources = [support / "cps1-quiz-controls-tb.sv", root / "cores/cps1/hdl/jtcps1_main.v",
           common / "keyboard/jtframe_joysticks.v", common / "keyboard/jtframe_beta_lock.v"]
sources += [hdl / name for name in (
    "jtframe_serial_arcade.sv", "jtframe_llapi_arcade.sv", "jtframe_snac_turbo.sv",
    "jtframe_llapi_protocol.sv", "joydb15.v")]
args.output.parent.mkdir(parents=True, exist_ok=True)
subprocess.run(["iverilog", "-g2012", *flags,
                *[arg for directory in libraries for arg in ("-y", str(directory))],
                "-s", "cps1_quiz_controls_tb", "-o", str(args.output), *map(str, sources)], check=True)
subprocess.run(["vvp", "-N", str(args.output)], check=True)
