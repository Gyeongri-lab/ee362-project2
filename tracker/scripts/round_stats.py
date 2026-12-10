"""Summarize round timing from a capture_log.py CSV.
Usage: python scripts/round_stats.py capture.csv [--clock-hz 50000000]
Prints median round period (ms), median CPU processing time (us), repeated frames.
"""
import argparse
import csv
import statistics


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("csv")
    parser.add_argument("--clock-hz", type=int, default=50_000_000)
    args = parser.parse_args()
    with open(args.csv, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if len(rows) < 2:
        raise SystemExit(f"Need at least 2 rounds, got {len(rows)}")
    ticks = [int(r["round_start_tick"]) for r in rows]
    # round_start_tick is a 32-bit cycle counter, so differences wrap at 2**32.
    periods = [((b - a) & 0xffffffff) * 1000 / args.clock_hz for a, b in zip(ticks, ticks[1:])]
    cpu = [float(r["processing_us"]) for r in rows]
    repeats = sum(r["sequence_repeat"] == "1" for r in rows)
    print(f"rounds: {len(rows)}")
    print(f"round period median: {statistics.median(periods):.1f} ms")
    print(f"CPU processing median: {statistics.median(cpu):.1f} us")
    print(f"repeated frames: {repeats} / {len(rows)}")


if __name__ == "__main__":
    main()
