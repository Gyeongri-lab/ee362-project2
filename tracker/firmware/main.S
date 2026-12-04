# This is the default executable firmware. Constants @...@ come from config.json.
# The same small program runs on each of the three PicoRV32 cores.
# main.c is a C equivalent for reading or optional compilation with --cc.
# s0 = MMIO base, s1 = last processed round, t0 = current round
# a0 = next pan pulse width (us), a1 = next tilt pulse width (us)
# Alert state: s2 seen frames (saturates at CONFIRM), s3 consecutive misses,
# s4 ring byte offset, s5 ring entries filled (max 8), s6 judged level,
# s7 ring base (8 x {wx, wy, size} at 0x1000), s8 last published alert, a2 alert out
_start:
    lui s0, 0x10000
    li s1, 0
    li s2, 0
    li s3, 0
    li s4, 0
    li s5, 0
    li s6, 0
    li s7, 0x1000
    li s8, 0
poll:
    lw t0, 0(s0)
    beq t0, s1, poll
    lw a0, 16(s0)
    lw a1, 20(s0)

# ---- Multi-frame alert judgment. Uses a0/a1 before tracking changes them. ----
    lw t3, 4(s0)
    mv a2, s8
    andi t1, t3, 2
    bne t1, zero, track
    andi t1, t3, 1
    bne t1, zero, present

# Lost target: hold the level until MISS_LIMIT consecutive misses, then reset.
    addi s3, s3, 1
    li t2, @MISS_LIMIT@
    blt s3, t2, select
    mv s3, t2
    li s2, 0
    li s5, 0
    li s6, 0
    j select

present:
    li s3, 0
    li t2, @CONFIRM_FRAMES@
    bge s2, t2, world
    addi s2, s2, 1
# World position = pixel offset + servo offset, so a target that the camera
# follows keeps the same coordinate. Servo term only when servos really move.
# shortcut: power-of-two pixel/us scale (WORLD_SHIFT), measure on the board and
# upgrade to shift-add scaling if the measured ratio is far from a power of two.
world:
    lw t1, 8(s0)
    addi t1, t1, -@X_CENTER@
    lw t5, 12(s0)
    addi t5, t5, -@Y_CENTER@
    andi t2, t3, 8
    beq t2, zero, size
    li t4, @SERVO_CENTER_US@
    sub t4, a0, t4
    slli t4, t4, @WORLD_SHIFT@
    @PAN_COMBINE@ t1, t1, t4
    li t4, @SERVO_CENTER_US@
    sub t4, a1, t4
    slli t4, t4, @WORLD_SHIFT@
    @TILT_COMBINE@ t5, t5, t4
size:
    lw t6, 40(s0)
    lw t4, 44(s0)
    add t6, t6, t4

# Compare with the entry 8 detections ago (the slot about to be overwritten).
    add a3, s7, s4
    li t2, 8
    blt s5, t2, store
    lw a6, 8(a3)
    sub a6, t6, a6
    li t2, @APPROACH_DELTA@
    bge a6, t2, threat
    lw a4, 0(a3)
    sub a4, t1, a4
    bge a4, zero, abs_y
    sub a4, zero, a4
abs_y:
    lw a5, 4(a3)
    sub a5, t5, a5
    bge a5, zero, move_sum
    sub a5, zero, a5
move_sum:
    add a4, a4, a5
    li t2, @MOVE_DELTA@
    blt a4, t2, store
threat:
    li t2, @CONFIRM_FRAMES@
    blt s2, t2, store
    li s6, 2
store:
    sw t1, 0(a3)
    sw t5, 4(a3)
    sw t6, 8(a3)
    addi s4, s4, 12
    li t2, 96
    blt s4, t2, count
    li s4, 0
count:
    li t2, 8
    bge s5, t2, confirm
    addi s5, s5, 1
confirm:
    li t2, @CONFIRM_FRAMES@
    blt s2, t2, select
    bne s6, zero, select
    li s6, 1

# Judge off (SW3) is the baseline: alert 2 on any detection, else 0.
select:
    mv a2, s6
    andi t2, t3, 4
    beq t2, zero, track
    li a2, 0
    andi t2, t3, 1
    beq t2, zero, track
    li a2, 2

# ---- Tracking, unchanged from the teammate's version. ----
track:
    lw t1, 4(s0)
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

# Write all outputs, then publish their round number as the commit marker.
publish:
    sw a0, 24(s0)
    sw a1, 28(s0)
    sw a2, 36(s0)
    sw t0, 32(s0)
    mv s8, a2
    mv s1, t0
    j poll
