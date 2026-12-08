"""Build the default RV32I assembly with Python only, or C with --cc PATH.
Run from any directory: python scripts/build_firmware.py [--cc PATH]
The default encoder supports only the instructions used in firmware/main.S.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
from assemble_rv32i import assemble

ROOT = Path(__file__).resolve().parents[1]
RAM_BYTES = 2048  # per-lane RAM; must match cpu_lane.v numwords_a x 4
RING_BASE = 0x700  # main.S history ring (8 x 12 B); code must end below it


def generate_config():
    cfg = json.loads((ROOT / "config.json").read_text(encoding="utf-8"))
    assert all(type(v) is int for v in cfg.values())
    assert cfg["CLOCK_HZ"] % 1_000_000 == 0, "Use an integer MHz clock"
    assert cfg["CLOCK_HZ"] // cfg["UART_BAUD"] >= 8
    assert cfg["UART_BAUD"] in (9600, 115200), "Match the SEN0305 UART setting"
    assert cfg["CLOCK_HZ"] // cfg["DIAGNOSTIC_BAUD"] >= 8
    assert 1 <= cfg["TARGET_ID"] <= 65535
    assert cfg["IMAGE_WIDTH"] == 320 and cfg["IMAGE_HEIGHT"] == 240, "SEN0305 v1 uses 320x240 coordinates"
    assert all(cfg["CLOCK_HZ"] // 1000 * cfg[k] < 2**32
               for k in ("BOOT_MS", "POLL_MS", "REPLY_TIMEOUT_MS", "CPU_TIMEOUT_MS")), "Timer exceeds 32 bits"
    assert 0 < cfg["SERVO_MIN_US"] <= cfg["SERVO_CENTER_US"] <= cfg["SERVO_MAX_US"]
    assert cfg["SERVO_MAX_US"] < cfg["SERVO_PERIOD_US"] <= 65535
    assert 0 < cfg["STEP_US"] <= cfg["SERVO_MAX_US"] - cfg["SERVO_MIN_US"]
    assert cfg["PAN_DIRECTION"] in (-1, 1) and cfg["TILT_DIRECTION"] in (-1, 1)
    assert all(cfg[k] > 0 for k in ("BOOT_MS", "POLL_MS", "REPLY_TIMEOUT_MS", "CPU_TIMEOUT_MS"))
    assert cfg["CONFIRM_FRAMES"] >= 1 and cfg["MISS_LIMIT"] >= 1 and 0 <= cfg["WORLD_SHIFT"] <= 8
    assert 1 <= cfg["BIRD_ID"] <= 65535 and cfg["BIRD_ID"] != cfg["TARGET_ID"] and cfg["HUSKY_ALGORITHM"] in (1, 2)
    assert 0 < cfg["FLUTTER_LIMIT"] < 2048
    assert 0 < cfg["APPROACH_DELTA"] < 2048 and 0 < cfg["MOVE_DELTA"] < 2048
    assert 0 < cfg["DEAD_BAND"] < min(cfg["IMAGE_WIDTH"], cfg["IMAGE_HEIGHT"]) // 2
    (ROOT / "firmware/config.h").write_text(
        "/* Generated from config.json by scripts/build_firmware.py. */\n" +
        "\n".join(f"#define {k} ({v})" for k, v in cfg.items()) + "\n", encoding="ascii")
    (ROOT / "rtl/config.vh").write_text(
        "// Generated from config.json by scripts/build_firmware.py.\n" +
        "\n".join(f"`define CFG_{k} ({v})" for k, v in cfg.items()) + "\n", encoding="ascii")


def write_images(image, loaded):
    assert len(image) == RAM_BYTES
    words = struct.unpack(f"<{RAM_BYTES // 4}I", image)
    (ROOT / "firmware/firmware.bin").write_bytes(image)
    (ROOT / "firmware/firmware.hex").write_text(
        "".join(f"{word:08x}\n" for word in words), encoding="ascii")
    (ROOT / "firmware/firmware.mif").write_text(
        f"WIDTH=32;\nDEPTH={RAM_BYTES // 4};\nADDRESS_RADIX=HEX;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n" +
        "".join(f"{i:03X} : {word:08X};\n" for i, word in enumerate(words)) +
        "END;\n", encoding="ascii")
    print(f"RV32I firmware: {loaded} bytes of {RAM_BYTES}; HEX and MIF generated")


def make_images(elf_path):
    raw = elf_path.read_bytes()
    assert raw[:7] == b"\x7fELF\x01\x01\x01", "Expected little-endian ELF32"
    assert struct.unpack_from("<H", raw, 18)[0] == 243, "Expected RISC-V ELF"
    phoff = struct.unpack_from("<I", raw, 28)[0]
    phsize, phnum = struct.unpack_from("<HH", raw, 42)
    image = bytearray(RAM_BYTES)
    loaded = 0
    for i in range(phnum):
        kind, offset, vaddr, paddr, size, memsize, flags, align = struct.unpack_from(
            "<8I", raw, phoff + i * phsize)
        if kind != 1 or memsize == 0:
            continue
        assert 0 <= paddr <= paddr + memsize <= len(image), "ELF exceeds local RAM"
        assert size <= memsize
        image[paddr:paddr + size] = raw[offset:offset + size]
        loaded = max(loaded, paddr + memsize)
    assert loaded > 0
    write_images(image, loaded)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cc", help="Path to zig.exe, clang.exe, or a RISC-V GCC")
    args = parser.parse_args()
    os.chdir(ROOT)
    generate_config()
    if not args.cc:
        config = json.loads((ROOT / "config.json").read_text(encoding="utf-8"))
        words, listing = assemble((ROOT / "firmware/main.S").read_text(encoding="utf-8"), config)
        image = b"".join(struct.pack("<I", word) for word in words)
        assert len(image) <= RING_BASE, "main.S code overlaps the history ring"
        write_images(image.ljust(RAM_BYTES, b"\0"), len(image))
        (ROOT / "firmware/firmware.lst").write_text(listing, encoding="ascii")
        print("Source: firmware/main.S (Python-only build)")
        return
    compiler = args.cc
    flags = ["-march=rv32i", "-mabi=ilp32", "-O0", "-g", "-ffreestanding", "-fno-builtin",
             "-fno-stack-protector", "-fno-pic", "-msmall-data-limit=0", "-nostdlib",
             "-Wl,-T,firmware/link.ld", "-Wl,--no-relax", "-Wl,--build-id=none",
             "-o", "firmware/firmware.elf", "firmware/start.S", "firmware/main.c"]
    name = Path(compiler).name.lower()
    if name.startswith("zig"):
        command = [compiler, "cc", "-target", "riscv32-freestanding", "-mcpu=generic_rv32"] + flags
    elif name.startswith("clang"):
        command = [compiler, "--target=riscv32-unknown-elf", "-fuse-ld=lld"] + flags
    else:
        command = [compiler] + flags
    env = dict(os.environ)
    env["ZIG_GLOBAL_CACHE_DIR"] = str(ROOT / ".tools/zig-cache-global")
    env["ZIG_LOCAL_CACHE_DIR"] = str(ROOT / ".tools/zig-cache-local")
    subprocess.run(command, env=env, check=True)
    make_images(ROOT / "firmware/firmware.elf")


if __name__ == "__main__":
    main()
