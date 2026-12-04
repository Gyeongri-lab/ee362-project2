"""Decode DE2 tracker diagnostics to CSV, from a binary file or a serial port.

Examples:
  python scripts/capture_log.py --input build/diagnostic_capture.bin --output build/diagnostic.csv
  python scripts/capture_log.py --port COM5 --output capture.csv --raw capture.bin

File decoding uses only Python's standard library. Live serial capture additionally
requires pyserial. Connect the configured diagnostic TX and common GND to a
compatible USB UART receiver; this is separate from the camera UART and USB-Blaster.
"""
import argparse
import csv
import json
from pathlib import Path
import struct
import sys
import time


MAGIC = b"\xa5\x5a"
PAYLOAD_BYTES = 64
FLAG_NAMES = (
    "target_valid", "comm_error", "mode_tmr", "fault_injected", "mismatch",
    "vote_error", "round_ok", "pwm_enabled",
)
COLUMNS = [
    "sequence", "sensor_frame", "sequence_gap", "sequence_repeat", "sequence_reset",
    "flags_hex", *FLAG_NAMES, "done_mask", "trap_mask", "x", "y",
    "previous_pan_us", "previous_tilt_us",
    "core0_pan_us", "core0_tilt_us", "core0_faulted_pan_us", "core0_faulted_tilt_us",
    "core1_pan_us", "core1_tilt_us", "core2_pan_us", "core2_tilt_us",
    "final_pan_us", "final_tilt_us", "processing_cycles", "processing_us",
    "result_sequence0", "result_sequence1", "result_sequence2",
    "core0_result_valid", "core1_result_valid", "core2_result_valid",
    "round_start_tick", "round_end_tick", "tick_elapsed_cycles", "alert_level", "judge_off", "other_seen",
    "reserved_hex",
]


class FrameParser:
    """Incremental parser that resynchronizes after line noise and damaged frames."""

    def __init__(self):
        self.buffer = bytearray()
        self.frames = 0
        self.bad_checksums = 0
        self.bad_headers = 0
        self.discarded_bytes = 0

    def feed(self, chunk):
        self.buffer.extend(chunk)
        payloads = []
        while True:
            start = self.buffer.find(MAGIC)
            if start < 0:
                keep = 1 if self.buffer and self.buffer[-1] == MAGIC[0] else 0
                discard = len(self.buffer) - keep
                self.discarded_bytes += discard
                if discard:
                    del self.buffer[:discard]
                break
            if start:
                self.discarded_bytes += start
                del self.buffer[:start]
            if len(self.buffer) < 4:
                break
            version, length = self.buffer[2:4]
            if version != 1 or length != PAYLOAD_BYTES:
                self.bad_headers += 1
                self.discarded_bytes += 1
                del self.buffer[0]
                continue
            packet_size = length + 5
            if len(self.buffer) < packet_size:
                break
            packet = self.buffer[:packet_size]
            if (sum(packet[:-1]) & 0xff) != packet[-1]:
                self.bad_checksums += 1
                self.discarded_bytes += 1
                del self.buffer[0]
                continue
            payloads.append(bytes(packet[4:-1]))
            self.frames += 1
            del self.buffer[:packet_size]
        return payloads

    def statistics(self):
        return {
            "frames": self.frames, "bad_checksums": self.bad_checksums,
            "bad_headers": self.bad_headers, "discarded_bytes": self.discarded_bytes,
            "trailing_bytes": len(self.buffer),
        }


def decode_payload(payload, previous_sequence=None, clock_hz=50_000_000):
    """Version 1, 64-byte little-endian controller snapshot. See README schema."""
    if len(payload) != PAYLOAD_BYTES:
        raise ValueError(f"Expected {PAYLOAD_BYTES} payload bytes, got {len(payload)}")
    u16 = lambda offset: struct.unpack_from("<H", payload, offset)[0]
    u32 = lambda offset: struct.unpack_from("<I", payload, offset)[0]
    sequence = u32(0)
    flags = payload[6]
    done_mask, trap_mask = payload[7] & 7, (payload[7] >> 3) & 7
    gap, repeated, restarted = "", 0, 0
    if previous_sequence is not None:
        # Hardware reserves zero and wraps 0xffffffff directly to one.
        distance = (sequence - previous_sequence) % 0xffffffff
        if sequence == 0 or previous_sequence == 0:
            restarted = 1
        elif distance == 0:
            gap, repeated = 0, 1
        elif distance < 0x80000000:
            gap = distance - 1
        else:
            restarted = 1
    row = {
        "sequence": sequence, "sensor_frame": u16(4), "sequence_gap": gap,
        "sequence_repeat": repeated, "sequence_reset": restarted,
        "flags_hex": f"0x{flags:02x}", "done_mask": done_mask, "trap_mask": trap_mask,
        "x": u16(8), "y": u16(10),
        "previous_pan_us": u16(12), "previous_tilt_us": u16(14),
        "processing_cycles": u32(36), "processing_us": u32(36) * 1_000_000 / clock_hz,
        "round_start_tick": u32(52), "round_end_tick": u32(56),
        "tick_elapsed_cycles": (u32(56) - u32(52)) & 0xffffffff,
        "alert_level": payload[60], "judge_off": (payload[61] >> 2) & 1,
        "other_seen": (payload[61] >> 4) & 1,
        "reserved_hex": payload[62:64].hex(),
    }
    row.update({name: (flags >> bit) & 1 for bit, name in enumerate(FLAG_NAMES)})
    for name, offset in (("core0",16), ("core0_faulted",20), ("core1",24),
                         ("core2",28), ("final",32)):
        row[f"{name}_pan_us"] = u16(offset)
        row[f"{name}_tilt_us"] = u16(offset+2)
    for lane in range(3):
        result_sequence = u32(40+4*lane)
        row[f"result_sequence{lane}"] = result_sequence
        row[f"core{lane}_result_valid"] = int(bool(done_mask & (1 << lane)) and
                                                 result_sequence == sequence)
    return row


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--input", type=Path, help="Captured binary UART stream")
    source.add_argument("--port", help="Serial port, e.g. COM5")
    parser.add_argument("--output", type=Path, help="CSV path (default: stdout)")
    parser.add_argument("--raw", type=Path, help="Also save received bytes, including damaged packets")
    parser.add_argument("--baud", type=int, default=115200, help="Diagnostic UART baud rate")
    parser.add_argument("--clock-hz", type=int, default=50_000_000, help="Board clock for processing_us")
    parser.add_argument("--limit", type=int, default=0, help="Stop after N valid packets; zero is unlimited")
    parser.add_argument("--duration", type=float, default=0, help="Live capture duration in seconds; zero is unlimited")
    args = parser.parse_args(argv)
    if args.clock_hz <= 0 or args.baud <= 0 or args.limit < 0 or args.duration < 0:
        parser.error("clock-hz and baud must be positive; limit and duration cannot be negative")
    if args.input:
        input_path = args.input.resolve()
        for output in (args.output, args.raw):
            if output is not None and output.resolve() == input_path:
                parser.error("An output file cannot overwrite the binary input")
    if args.output and args.raw and args.output.resolve() == args.raw.resolve():
        parser.error("CSV output and raw output need different paths")
    serial_module = None
    if args.port:
        try:
            import serial as serial_module
        except ImportError:
            parser.error("Live capture requires pyserial: python -m pip install pyserial. File decoding needs no extra package.")
    frame_parser = FrameParser()
    previous_sequence = None
    rows = 0
    csv_handle = raw_handle = stream = None
    interrupted = False
    try:
        # Open the input first so an invalid port/path does not truncate a CSV.
        stream = (args.input.open("rb") if args.input else
                  serial_module.Serial(args.port, args.baud, timeout=0.2))
        csv_handle = args.output.open("w", newline="", encoding="utf-8") if args.output else sys.stdout
        raw_handle = args.raw.open("wb") if args.raw else None
        writer = csv.DictWriter(csv_handle, fieldnames=COLUMNS, lineterminator="\n")
        writer.writeheader()
        started = time.monotonic()
        while True:
            if args.port and args.duration and time.monotonic() - started >= args.duration:
                break
            chunk = stream.read(4096 if args.input else max(1, min(stream.in_waiting, 4096)))
            if not chunk:
                if args.input:
                    break
                continue
            if raw_handle:
                raw_handle.write(chunk)
            for payload in frame_parser.feed(chunk):
                row = decode_payload(payload, previous_sequence, args.clock_hz)
                writer.writerow(row)
                previous_sequence = row["sequence"]
                rows += 1
                if args.limit and rows >= args.limit:
                    break
            csv_handle.flush()
            if args.limit and rows >= args.limit:
                break
    except KeyboardInterrupt:
        interrupted = True
    except (OSError, ValueError) as error:
        parser.exit(1, f"Capture failed: {error}\n")
    finally:
        for handle in (stream, raw_handle):
            if handle is not None:
                handle.close()
        if csv_handle is not None and csv_handle is not sys.stdout:
            csv_handle.close()
    statistics = frame_parser.statistics()
    statistics.update(csv_rows=rows, interrupted=interrupted)
    print(json.dumps(statistics, ensure_ascii=False), file=sys.stderr)
    if not rows:
        parser.exit(1, "No valid diagnostic packets decoded. Check diagnostic TX, GND, baud, and camera/controller activity.\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
