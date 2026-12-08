"""Check fitted reports and bind a successful build to its exact input files.

build_quartus.ps1 uses --begin, --inputs, a fitted-report check, and --finalize.
Only --finalize can write verified=true, after the assembler has made a new SOF.
No Quartus stage is run by this script.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "build/verified_build.json"
FIT_REPORTS = ("simple_tracker.fit.rpt", "simple_tracker.fit.summary",
               "simple_tracker.sta.rpt", "simple_tracker.sta.summary")


def utc_now():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_manifest(value):
    MANIFEST.parent.mkdir(exist_ok=True)
    temporary = MANIFEST.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(MANIFEST)


def read_manifest():
    if not MANIFEST.exists():
        return {}
    return json.loads(MANIFEST.read_text(encoding="utf-8"))


def source_hashes():
    """Collect current project inputs without hard-coding individual RTL names."""
    files = {ROOT / "config.json"}
    for suffix in ("*.qpf", "*.qsf", "*.sdc"):
        files.update(ROOT.glob(suffix))
    source_extensions = {
        "rtl": {".v", ".vh", ".sv", ".svh"},
        "vendor": {".v", ".vh", ".sv", ".svh"},
        "firmware": {".s", ".c", ".h", ".ld", ".bin", ".hex", ".mif"},
        "scripts": {".py", ".ps1"},
    }
    for directory, extensions in source_extensions.items():
        files.update(path for path in (ROOT / directory).rglob("*")
                     if path.is_file() and path.suffix.lower() in extensions)
    return {path.relative_to(ROOT).as_posix(): sha256(path)
            for path in sorted(files, key=lambda item: item.relative_to(ROOT).as_posix())}


def tree_hash(hashes):
    return hashlib.sha256(json.dumps(hashes, sort_keys=True, separators=(",", ":"))
                          .encode("utf-8")).hexdigest()


def check_sources(state):
    current = source_hashes()
    if current != state.get("source_sha256"):
        previous = state.get("source_sha256", {})
        changed = sorted(name for name in set(previous) | set(current)
                         if previous.get(name) != current.get(name))
        raise SystemExit("Build inputs changed after compilation started: " + ", ".join(changed))
    return current


def report_hashes(names):
    return {"output_files/" + name: sha256(ROOT / "output_files" / name) for name in names}


def require_fresh(paths, started_ns):
    for path in paths:
        if not path.exists() or path.stat().st_size == 0:
            raise SystemExit(f"Missing or empty build output: {path.relative_to(ROOT)}")
        if path.stat().st_mtime_ns < started_ns:
            raise SystemExit(f"Build output predates this build: {path.relative_to(ROOT)}")


def check_fitted():
    report = (ROOT / "output_files/simple_tracker.fit.rpt").read_text(encoding="utf-8", errors="replace")
    summary = (ROOT / "output_files/simple_tracker.fit.summary").read_text(encoding="utf-8", errors="replace")
    timing = (ROOT / "output_files/simple_tracker.sta.summary").read_text(encoding="utf-8", errors="replace")
    timing_full = (ROOT / "output_files/simple_tracker.sta.rpt").read_text(encoding="utf-8", errors="replace")
    if "Fitter Status : Successful" not in summary:
        raise SystemExit("Fitter was not successful")
    cores, memories = {}, {}
    total_m4k = None
    for line in report.splitlines():
        cells = [cell.strip() for cell in line.split(";")]
        if len(cells) < 8:
            continue
        if cells[1] == "|de2_top":
            total_m4k = int(cells[6])
        if cells[1] == "|picorv32:u_cpu|":
            lane = re.search(r"cpu_lane:lane\[(\d)\]\.u_lane\|picorv32:u_cpu$", cells[-3])
            if lane:
                cores[int(lane[1])] = int(cells[2].split()[0])
        if cells[1] == "|altsyncram:u_ram|":
            lane = re.search(r"cpu_lane:lane\[(\d)\]\.u_lane\|altsyncram:u_ram$", cells[-3])
            if lane:
                memories[int(lane[1])] = int(cells[5])
    if set(cores) != {0, 1, 2} or min(cores.values()) <= 0:
        raise SystemExit(f"Three separate fitted CPU instances not found: {cores}")
    if memories != {0: 16384, 1: 16384, 2: 16384}:
        raise SystemExit(f"Independent 2 KiB lane memories not found: {memories}")
    slacks = [float(value) for value in re.findall(r"^Slack\s*:\s*(-?[\d.]+)", timing, re.M)]
    if len(slacks) < 6 or min(slacks) < 0:
        raise SystemExit(f"Timing did not pass all reported corners/checks: {slacks}")
    for name in ("Unconstrained Clocks", "Unconstrained Input Ports", "Unconstrained Output Ports"):
        match = re.search(r";\s*" + name + r"\s*;\s*(\d+)\s*;\s*(\d+)\s*;", timing_full)
        if not match or match.groups() != ("0", "0"):
            raise SystemExit(f"Unexpected unconstrained paths: {name}")
    print("PASS fitted design: 3 independent CPUs, 3 x 2 KiB RAM, nonnegative timing slack")
    print(f"M4K blocks: {total_m4k}/105; minimum reported slack: {min(slacks):.3f} ns")
    return {"fitter": "PASS", "timing": "PASS", "cpu_logic_cells": cores,
            "lane_memory_bits": memories, "total_m4k": total_m4k,
            "minimum_reported_slack_ns": min(slacks)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--begin", action="store_true", help="Invalidate any previous verified build")
    action.add_argument("--inputs", action="store_true", help="Freeze generated inputs before Quartus starts")
    action.add_argument("--finalize", action="store_true", help="Verify the new SOF and finalize its manifest")
    action.add_argument("--fail", metavar="REASON", help="Record a failed build without retaining PASS status")
    args = parser.parse_args()

    if args.begin:
        write_manifest({"schema_version": 2, "status": "BUILDING", "verified": False,
                        "build_id": uuid.uuid4().hex, "started_at_utc": utc_now(),
                        "started_at_unix_ns": time.time_ns()})
        print("Previous verification invalidated; new build started")
        return

    state = read_manifest()
    if args.fail is not None:
        state.update(status="FAILED", verified=False, failed_at_utc=utc_now(), error=args.fail)
        write_manifest(state)
        return

    if args.inputs:
        if state.get("status") != "BUILDING" or state.get("verified") is not False:
            raise SystemExit("Use --begin before recording build inputs")
        hashes = source_hashes()
        state.update(status="INPUTS_READY", inputs_recorded_at_utc=utc_now(),
                     source_sha256=hashes, source_tree_sha256=tree_hash(hashes),
                     config=json.loads((ROOT / "config.json").read_text(encoding="utf-8")))
        write_manifest(state)
        print(f"Recorded {len(hashes)} input files; SHA256 {state['source_tree_sha256']}")
        return

    if args.finalize:
        if state.get("status") != "FIT_CHECKED" or state.get("verified") is not False:
            raise SystemExit("Finalize requires the fitted check from this build; run scripts/build_quartus.ps1")
        check_sources(state)
        if report_hashes(FIT_REPORTS) != state.get("fit_report_sha256"):
            raise SystemExit("Fitted reports changed after their validation")
        sof = ROOT / "output_files/simple_tracker.sof"
        assembler = ROOT / "output_files/simple_tracker.asm.rpt"
        require_fresh((sof, assembler), state["started_at_unix_ns"])
        assembler_text = assembler.read_text(encoding="utf-8", errors="replace")
        if not re.search(r";\s*Assembler Status\s*;\s*Successful\b", assembler_text):
            raise SystemExit("Assembler report does not show a successful SOF generation")
        state.update(status="VERIFIED", verified=True, assembler="PASS", verified_at_utc=utc_now(),
                     sof={"path": sof.relative_to(ROOT).as_posix(), "sha256": sha256(sof),
                          "size_bytes": sof.stat().st_size, "modified_at_unix_ns": sof.stat().st_mtime_ns},
                     report_sha256=report_hashes((*FIT_REPORTS, "simple_tracker.asm.rpt")))
        write_manifest(state)
        print(f"PASS finalized SOF: {sof.stat().st_size} bytes; SHA256 {state['sof']['sha256']}")
        print("Manifest: build/verified_build.json (verified=true; no board has been programmed)")
        return

    if state.get("status") == "INPUTS_READY" and state.get("verified") is False:
        check_sources(state)
        require_fresh(tuple(ROOT / "output_files" / name for name in FIT_REPORTS),
                      state["started_at_unix_ns"])
        result = check_fitted()
        state.update(result)
        state.update(status="FIT_CHECKED", verified=False, fitted_at_utc=utc_now(),
                     fit_report_sha256=report_hashes(FIT_REPORTS))
        write_manifest(state)
        print("Fitted reports passed; SOF is not verified until --finalize succeeds")
        return

    # A standalone report read is useful, but cannot certify which inputs produced it.
    check_fitted()
    hashes = source_hashes()
    print(f"Current input SHA256: {tree_hash(hashes)} ({len(hashes)} files)")
    print("Stored reports checked only; no new verified build was written. Use scripts/build_quartus.ps1.")


if __name__ == "__main__":
    main()
