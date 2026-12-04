"""Run meaningful firmware/UART/TMR and PWM integration checks with Icarus 12+."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--iverilog", help="Path to iverilog.exe")
    args = parser.parse_args()
    os.chdir(ROOT)
    # Never test changed RTL/config against a stale processor image.
    subprocess.run([sys.executable, str(ROOT / "scripts/build_firmware.py")], check=True)
    local = ROOT / ".tools/iverilog/bin/iverilog.exe"
    compiler = args.iverilog or (str(local) if local.exists() else shutil.which("iverilog"))
    if not compiler:
        raise SystemExit("Icarus Verilog is required; pass --iverilog PATH")
    out = ROOT / "build"
    out.mkdir(exist_ok=True)
    # Old Windows Icarus cannot reliably use Korean installation/source paths.
    # Build in a managed temporary directory, then copy results back.
    with tempfile.TemporaryDirectory(prefix="p2_sim_") as temporary:
        work = Path(temporary).resolve()
        assert work.parent == Path(tempfile.gettempdir()).resolve()
        if not str(work).isascii():
            raise SystemExit("Icarus needs an ASCII temporary directory on this Windows installation")
        for directory in ("rtl", "sim", "vendor", "firmware"):
            shutil.copytree(ROOT / directory, work / directory)
        (work / "build").mkdir()
        if os.name == "nt":
            installation = Path(compiler).resolve().parent.parent
            for directory in ("bin", "lib"):
                shutil.copytree(installation / directory, work / "iverilog" / directory)
            compiler = str(work / "iverilog/bin/iverilog.exe")
            runner = work / "iverilog/bin/vvp.exe"
            prefix = [compiler, "-B", str(work / "iverilog/lib/ivl")]
        else:
            runner = Path(compiler).with_name("vvp")
            prefix = [str(compiler)]
        env = dict(os.environ)
        env["PATH"] = str(Path(compiler).parent) + os.pathsep + env.get("PATH", "")
        # Keep portable source arguments for Icarus' Windows command builder.
        sources = ["vendor/picorv32.v"] + [p.relative_to(work).as_posix() for p in sorted((work/"rtl").glob("*.v"))]
        for top in ("tb_pwm", "tb_uart", "tb_huskylens", "tb_diagnostic", "tb_alert", "tb_tracker"):
            print(f"Running {top}", flush=True)
            command = prefix + ["-g2005", "-DSIMULATION", "-I", "rtl", "-s", top,
                                "-o", f"build/{top}.vvp", f"sim/{top}.v"] + sources
            # This Windows Icarus build access-violates (0xc0000005) with a
            # NUL stdin handle, including NUL inherited from a desktop runner.
            # input="" makes subprocess create a real stdin pipe and close it
            # with EOF. Capturing stdout/stderr separately preserves build logs.
            compiled = subprocess.run(command, cwd=work, env=env, input="", capture_output=True,
                                      text=True, encoding="utf-8", errors="replace", timeout=120)
            (out / f"{top}_compile.log").write_text(compiled.stdout + compiled.stderr, encoding="utf-8")
            if compiled.returncode:
                print(compiled.stdout + compiled.stderr, end="")
                raise SystemExit(f"{top} compilation failed (exit {compiled.returncode})")
            result = subprocess.run([str(runner), f"build/{top}.vvp"], cwd=work, input="", text=True,
                                    encoding="utf-8", errors="replace", capture_output=True, timeout=120, env=env)
            (out / f"{top}.log").write_text(result.stdout + result.stderr, encoding="utf-8")
            shutil.copy2(work / f"build/{top}.vvp", out / f"{top}.vvp")
            print(result.stdout, end="")
            print(result.stderr, end="")
            if result.returncode or "PASS " not in result.stdout:
                raise SystemExit(f"{top} failed (exit {result.returncode})")
            if top == "tb_diagnostic":
                capture = work / "build/diagnostic_capture.bin"
                if not capture.exists():
                    raise SystemExit("Diagnostic test did not produce its UART capture")
                shutil.copy2(capture, out / capture.name)
        subprocess.run([sys.executable, str(ROOT / "scripts/capture_log.py"),
                        "--input", str(out / "diagnostic_capture.bin"),
                        "--output", str(out / "diagnostic_capture.csv")], check=True)
    print("PASS all simulations")


if __name__ == "__main__":
    main()
