# This is the default executable firmware. Constants @...@ come from config.json.
# The same small program runs on each of the three PicoRV32 cores.
# main.c is a C equivalent for reading or optional compilation with --cc.
# s0 = MMIO base, s1 = last processed round, t0 = current round
# a0 = next pan pulse width (us), a1 = next tilt pulse width (us)
# Alert state: s2 seen frames (saturates at CONFIRM), s3 consecutive misses,
# s4 ring byte offset, s5 ring entries filled (max 8), s6 judged level,
# s7 ring base (8 x {wx, wy, size} at 0x700, top of the 2 KiB RAM), s8 last published alert, a2 alert out
# s9 flutter score, s10 previous size, s11 previous size change
# Levels: 0 none, 1 confirmed drone, 2 drone threat, 3 judged bird
_start:
    lui s0, 0x10000
    li s1, 0
    li s2, 0
    li s3, 0
    li s4, 0
    li s5, 0
    li s6, 0
    li s7, 0x700
    li s8, 0
    li s9, 0
    li s10, 0
    li s11, 0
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
# Judge off (SW3) is the baseline: alert 2 on any detection, else 0.
# Judgment state is cleared so it restarts from zero when turned back on.
    andi t1, t3, 4
    beq t1, zero, judge
    li s2, 0
    li s3, 0
    li s5, 0
    li s6, 0
    li s9, 0
    li a2, 0
    andi t1, t3, 17
    beq t1, zero, track
    li a2, 2
    j track
judge:
    andi t1, t3, 1
    bne t1, zero, present
    andi t1, t3, 16
    bne t1, zero, other

# Lost target: hold the level until MISS_LIMIT consecutive misses, then reset.
    addi s3, s3, 1
# Not yet confirmed: confirmation needs consecutive detections, so start over.
    li t2, @CONFIRM_FRAMES@
    bge s2, t2, miss_limit
    li s2, 0
miss_limit:
    li t2, @MISS_LIMIT@
    blt s3, t2, select
    mv s3, t2
    li s2, 0
    li s5, 0
    li s6, 0
    li s9, 0
    j select

# Camera classified the object as the bird ID: no drone track, show level 3 now.
other:
    li s3, 0
    li s2, 0
    li s5, 0
    li s6, 0
    li s9, 0
    li a2, 3
    j track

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

# Flutter: flapping wings change the box size back and forth, a drone's size
# changes smoothly. Score = moving sum of |change - previous change|
# (score += x - score/8, so a steady x gives 8x). Steady approach scores ~0.
    sub a7, t6, s10
    li t2, 2
    blt s5, t2, flutter_done
    sub t4, a7, s11
    bge t4, zero, flutter_add
    sub t4, zero, t4
flutter_add:
    srai t2, s9, 3
    sub s9, s9, t2
    add s9, s9, t4
flutter_done:
    mv s11, a7
    mv s10, t6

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
    li t2, 3
    beq s6, t2, store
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
# Bird (3) has hysteresis: enter at FLUTTER_LIMIT, leave below half of it,
# so a noisy still drone is not stuck as a bird and can still become a threat.
confirm:
    li t2, @CONFIRM_FRAMES@
    blt s2, t2, select
    li t2, 3
    bne s6, t2, flutter_enter
    li t2, @FLUTTER_RELEASE@
    bge s9, t2, select
    li s6, 1
    j select
flutter_enter:
    li t2, 8
    blt s5, t2, level1
    li t2, @FLUTTER_LIMIT@
    blt s9, t2, level1
    li s6, 3
    j select
level1:
    bne s6, zero, select
    li s6, 1

select:
    mv a2, s6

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
