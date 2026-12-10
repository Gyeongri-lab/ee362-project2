"""Compare judge on (SW3 down) vs off (SW3 up) from capture_log.py CSVs.
Usage: python scripts/judge_compare.py a.csv [b.csv ...] [--short 3]

A detection run is consecutive rounds with target_valid=1. For each SW3 state:
  runs            detection runs
  alerted runs    runs during which alert_level > 0 appeared
  short runs      runs shorter than --short rounds (blips)
  short alerted   blips that still raised an alert  (lower = fewer false alarms)
  onset median    ms from run start to first alert (runs that alerted)
Runs that start while an earlier alert is still held are left out.
"""
import argparse
import csv
import statistics


def runs_of(rows):
    """Split rows into detection runs. A run ends when target_valid drops to 0
    or judge_off changes, so each run belongs to one SW3 state."""
    run, prev = [], None
    for r in rows:
        if r["target_valid"] == "1" and (not run or run[0]["judge_off"] == r["judge_off"]):
            run.append(r)
        else:
            if run:
                yield run
            run = [r] if r["target_valid"] == "1" else []
        if len(run) == 1:
            # alert still held from an earlier run is not a new alert
            r["held"] = prev is not None and prev["alert_level"] != "0"
        prev = r
    if run:
        yield run


def summarize(runs, short, clock_hz):
    runs = [r for r in runs if not r[0]["held"]]
    alerted = [r for r in runs if any(x["alert_level"] != "0" for x in r)]
    blips = [r for r in runs if len(r) < short]
    blips_alerted = [r for r in blips if r in alerted]
    onsets = []
    for r in alerted:
        first = next(x for x in r if x["alert_level"] != "0")
        dt = (int(first["round_start_tick"]) - int(r[0]["round_start_tick"])) & 0xffffffff
        onsets.append(dt * 1000 / clock_hz)
    return len(runs), len(alerted), len(blips), len(blips_alerted), onsets


def main():
    p = argparse.ArgumentParser()
    p.add_argument("csv", nargs="+")
    p.add_argument("--short", type=int, default=3)
    p.add_argument("--clock-hz", type=int, default=50_000_000)
    a = p.parse_args()
    runs = []
    for path in a.csv:
        with open(path, newline="", encoding="utf-8") as f:
            runs += list(runs_of(list(csv.DictReader(f))))
    for state, name in (("0", "판단 켬 (SW3=0)"), ("1", "판단 끔 (SW3=1)")):
        n, al, sh, sha, on = summarize([r for r in runs if r[0]["judge_off"] == state], a.short, a.clock_hz)
        med = f"{statistics.median(on):.0f} ms" if on else "-"
        print(f"{name}: 탐지 {n}회, 경보 {al}회, {a.short}프레임 미만 짧은 탐지 {sh}회 중 경보 {sha}회, "
              f"경보까지 중앙값 {med}")


if __name__ == "__main__":
    main()
