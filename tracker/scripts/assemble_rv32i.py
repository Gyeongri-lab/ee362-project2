"""Small, strict encoder for the RV32I instructions used in firmware/main.S.
It intentionally rejects everything outside this example's instruction subset.
No third-party package or compiler is required for the default firmware.
"""
import re

ABI = ["zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2", "s0", "s1", "a0", "a1",
       "a2", "a3", "a4", "a5", "a6", "a7", "s2", "s3", "s4", "s5", "s6", "s7",
       "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6"]
REGS = {name: i for i, name in enumerate(ABI)} | {f"x{i}": i for i in range(32)}


def signed(value, bits):
    if not -(1 << (bits-1)) <= value < (1 << (bits-1)):
        raise ValueError(f"Immediate {value} does not fit {bits} signed bits")
    return value & ((1 << bits)-1)


def assemble(source, config):
    constants = dict(config)
    constants.update(X_LOW=config["IMAGE_WIDTH"]//2-config["DEAD_BAND"],
                     X_HIGH=config["IMAGE_WIDTH"]//2+config["DEAD_BAND"],
                     Y_LOW=config["IMAGE_HEIGHT"]//2-config["DEAD_BAND"],
                     Y_HIGH=config["IMAGE_HEIGHT"]//2+config["DEAD_BAND"],
                     PAN_STEP=config["PAN_DIRECTION"]*config["STEP_US"],
                     PAN_STEP_NEG=-config["PAN_DIRECTION"]*config["STEP_US"],
                     TILT_STEP=config["TILT_DIRECTION"]*config["STEP_US"],
                     TILT_STEP_NEG=-config["TILT_DIRECTION"]*config["STEP_US"],
                     FLUTTER_RELEASE=config["FLUTTER_LIMIT"]//2,
                     X_CENTER=config["IMAGE_WIDTH"]//2, Y_CENTER=config["IMAGE_HEIGHT"]//2,
                     PAN_COMBINE="add" if config["PAN_DIRECTION"] > 0 else "sub",
                     TILT_COMBINE="add" if config["TILT_DIRECTION"] > 0 else "sub")
    source = re.sub(r"@([A-Z_]+)@", lambda m: str(constants[m[1]]), source)
    labels, instructions = {}, []
    for line in source.splitlines():
        text = line.split("#", 1)[0].strip()
        if not text:
            continue
        if text.endswith(":"):
            label = text[:-1]
            if label in labels:
                raise ValueError(f"Duplicate label {label}")
            labels[label] = 4 * len(instructions)
            continue
        mnemonic, _, tail = text.partition(" ")
        args = [a.strip() for a in tail.split(",")]
        if mnemonic == "li":
            dest, value = args[0], int(args[1], 0)
            if -2048 <= value <= 2047:
                instructions.append(("addi", [dest, "zero", str(value)]))
            else:
                upper = (value + 0x800) >> 12
                instructions += [("lui", [dest, str(upper & 0xfffff)]),
                                 ("addi", [dest, dest, str(value-(upper<<12))])]
        elif mnemonic == "mv":
            instructions.append(("addi", [args[0], args[1], "0"]))
        elif mnemonic == "j":
            instructions.append(("jal", ["zero", args[0]]))
        else:
            instructions.append((mnemonic, args))

    words, listing = [], []
    for index, (mnemonic, a) in enumerate(instructions):
        pc = index * 4
        if mnemonic == "lui":
            imm = int(a[1], 0)
            if not 0 <= imm <= 0xfffff:
                raise ValueError("LUI immediate out of range")
            word = (imm << 12) | (REGS[a[0]] << 7) | 0x37
        elif mnemonic in ("addi", "andi"):
            f3 = 0 if mnemonic == "addi" else 7
            word = (signed(int(a[2], 0), 12) << 20) | (REGS[a[1]] << 15) | (f3 << 12) | (REGS[a[0]] << 7) | 0x13
        elif mnemonic in ("add", "sub"):
            f7 = 0x20 if mnemonic == "sub" else 0
            word = (f7 << 25) | (REGS[a[2]] << 20) | (REGS[a[1]] << 15) | (REGS[a[0]] << 7) | 0x33
        elif mnemonic in ("slli", "srai"):
            shamt = int(a[2], 0)
            if not 0 <= shamt <= 31:
                raise ValueError("Shift amount out of range")
            f3, f7 = (1, 0) if mnemonic == "slli" else (5, 0x20)
            word = (f7 << 25) | (shamt << 20) | (REGS[a[1]] << 15) | (f3 << 12) | (REGS[a[0]] << 7) | 0x13
        elif mnemonic in ("lw", "sw"):
            match = re.fullmatch(r"(-?(?:0x[0-9a-fA-F]+|\d+))\((\w+)\)", a[1])
            if not match:
                raise ValueError(f"Bad memory operand {a[1]}")
            imm, base = signed(int(match[1], 0), 12), REGS[match[2]]
            if mnemonic == "lw":
                word = (imm << 20) | (base << 15) | (2 << 12) | (REGS[a[0]] << 7) | 0x03
            else:
                word = ((imm >> 5) << 25) | (REGS[a[0]] << 20) | (base << 15) | (2 << 12) | ((imm & 31) << 7) | 0x23
        elif mnemonic in ("beq", "bne", "blt", "bge"):
            delta = labels[a[2]] - pc
            if delta % 2:
                raise ValueError("Unaligned branch")
            imm = signed(delta, 13)
            f3 = {"beq": 0, "bne": 1, "blt": 4, "bge": 5}[mnemonic]
            word = (((imm >> 12) & 1) << 31) | (((imm >> 5) & 63) << 25) | (REGS[a[1]] << 20) | (REGS[a[0]] << 15) | (f3 << 12) | (((imm >> 1) & 15) << 8) | (((imm >> 11) & 1) << 7) | 0x63
        elif mnemonic == "jal":
            delta = labels[a[1]] - pc
            if delta % 2:
                raise ValueError("Unaligned jump")
            imm = signed(delta, 21)
            word = (((imm >> 20) & 1) << 31) | (((imm >> 1) & 1023) << 21) | (((imm >> 11) & 1) << 20) | (((imm >> 12) & 255) << 12) | (REGS[a[0]] << 7) | 0x6f
        else:
            raise ValueError(f"Unsupported instruction {mnemonic}")
        words.append(word)
        listing.append(f"{pc:04x}: {word:08x}  {mnemonic} {', '.join(a)}")
    if not words or len(words) * 4 > 2048:
        raise ValueError("Invalid firmware size")
    return words, "\n".join(listing) + "\n"
