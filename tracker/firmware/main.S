# This is the default executable firmware. Constants @...@ come from config.json.
# The same small program runs on each of the three PicoRV32 cores.
# main.c is a C equivalent for reading or optional compilation with --cc.
# s0 = MMIO base, s1 = last processed round, t0 = current round
# a0 = next pan pulse width (us), a1 = next tilt pulse width (us)
_start:
    lui s0, 0x10000
    li s1, 0
poll:
    lw t0, 0(s0)
    beq t0, s1, poll
    lw t1, 4(s0)
    lw a0, 16(s0)
    lw a1, 20(s0)
    andi t1, t1, 3
    li t2, 1
    bne t1, t2, clamp_pan_min

# Move a small, fixed step only outside the center dead band.
    lw t1, 8(s0)
    li t2, @X_HIGH@
    bge t2, t1, pan_left
    addi a0, a0, @PAN_STEP@
pan_left:
    li t2, @X_LOW@
    bge t1, t2, tilt_down
    addi a0, a0, @PAN_STEP_NEG@
tilt_down:
    lw t1, 12(s0)
    li t2, @Y_HIGH@
    bge t2, t1, tilt_up
    addi a1, a1, @TILT_STEP@
tilt_up:
    li t2, @Y_LOW@
    bge t1, t2, clamp_pan_min
    addi a1, a1, @TILT_STEP_NEG@

# Clamp both commands. Lost target / link error enters here without moving.
clamp_pan_min:
    li t1, @SERVO_MIN_US@
    bge a0, t1, clamp_pan_max
    mv a0, t1
clamp_pan_max:
    li t1, @SERVO_MAX_US@
    bge t1, a0, clamp_tilt_min
    mv a0, t1
clamp_tilt_min:
    li t1, @SERVO_MIN_US@
    bge a1, t1, clamp_tilt_max
    mv a1, t1
clamp_tilt_max:
    li t1, @SERVO_MAX_US@
    bge t1, a1, publish
    mv a1, t1

# Write both commands, then publish their round number as the commit marker.
publish:
    sw a0, 24(s0)
    sw a1, 28(s0)
    sw t0, 32(s0)
    mv s1, t0
    j poll
