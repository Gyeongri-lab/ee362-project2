/* C equivalent of firmware/main.S. The default Python-only build uses main.S.
 * Use tools/build_firmware.py --cc PATH to compile this C version instead.
 * The SAME program runs on all three PicoRV32 cores.
 * Units: camera pixels, servo pulse widths in microseconds.
 * No OS, interrupts, floating point, multiplication or division required.
 */
#include "config.h"
typedef unsigned int u32;
#define REG(offset) (*(volatile u32 *)(0x10000000u + (offset)))

static int clamp(int value)
{
    if (value < SERVO_MIN_US) return SERVO_MIN_US;
    if (value > SERVO_MAX_US) return SERVO_MAX_US;
    return value;
}

static int iabs(int v) { return v < 0 ? -v : v; }

int main(void)
{
    u32 last_sequence = 0;
    int seen = 0, miss = 0, idx = 0, filled = 0, level = 0, last_alert = 0;
    int flutter = 0, prev_size = 0, prev_change = 0;
    int ring[8][3]; /* {world x, world y, size}; asm keeps it at 0x1000 */
    for (;;) {
        u32 sequence = REG(0x00);
        if (sequence == last_sequence) continue;

        /* Hardware freezes this input until the round completes. */
        u32 flags = REG(0x04);
        int x = (int)REG(0x08);
        int y = (int)REG(0x0c);
        int pan = (int)REG(0x10);
        int tilt = (int)REG(0x14);
        int alert = last_alert;

        /* Multi-frame alert judgment. Communication error holds the output. */
        if (!(flags & 2u)) {
            if (flags & 4u) { /* judge off baseline; judgment restarts from zero when turned on */
                miss = seen = filled = level = flutter = 0;
                alert = (flags & 17u) ? 2 : 0;
                goto track;
            }
            if (flags & 16u && !(flags & 1u)) { /* camera says bird ID */
                miss = seen = filled = level = flutter = 0;
                alert = 3;
                goto track;
            }
            if (!(flags & 1u)) {
                if (seen < CONFIRM_FRAMES) seen = 0; /* confirmation needs consecutive frames */
                if (++miss >= MISS_LIMIT) { miss = MISS_LIMIT; seen = filled = level = flutter = 0; }
            } else {
                int wx = x - IMAGE_WIDTH / 2, wy = y - IMAGE_HEIGHT / 2;
                int size = (int)REG(0x28) + (int)REG(0x2c);
                miss = 0;
                if (seen < CONFIRM_FRAMES) seen++;
                if (flags & 8u) { /* servos move: add camera direction */
                    wx += PAN_DIRECTION * ((pan - SERVO_CENTER_US) * (1 << WORLD_SHIFT));
                    wy += TILT_DIRECTION * ((tilt - SERVO_CENTER_US) * (1 << WORLD_SHIFT));
                }
                int change = size - prev_size;
                if (filled >= 2) { /* flapping: size change flips sign */
                    flutter += iabs(change - prev_change) - (flutter >> 3);
                }
                prev_change = change; prev_size = size;
                if (filled == 8 && seen >= CONFIRM_FRAMES && level != 3 &&
                    (size - ring[idx][2] >= APPROACH_DELTA ||
                     iabs(wx - ring[idx][0]) + iabs(wy - ring[idx][1]) >= MOVE_DELTA))
                    level = 2;
                ring[idx][0] = wx; ring[idx][1] = wy; ring[idx][2] = size;
                idx = (idx + 1) & 7;
                if (filled < 8) filled++;
                if (seen >= CONFIRM_FRAMES) { /* bird with hysteresis */
                    if (level == 3) { if (flutter < FLUTTER_LIMIT / 2) level = 1; }
                    else if (filled == 8 && flutter >= FLUTTER_LIMIT) level = 3;
                    else if (level == 0) level = 1;
                }
            }
            alert = level;
        }
track:

        /* No target or communication error: keep the last accepted command. */
        if ((flags & 3u) == 1u) {
            if (x > IMAGE_WIDTH / 2 + DEAD_BAND)
                pan += PAN_DIRECTION * STEP_US;
            if (x < IMAGE_WIDTH / 2 - DEAD_BAND)
                pan -= PAN_DIRECTION * STEP_US;
            if (y > IMAGE_HEIGHT / 2 + DEAD_BAND)
                tilt += TILT_DIRECTION * STEP_US;
            if (y < IMAGE_HEIGHT / 2 - DEAD_BAND)
                tilt -= TILT_DIRECTION * STEP_US;
        }

        REG(0x18) = (u32)clamp(pan);
        REG(0x1c) = (u32)clamp(tilt);
        REG(0x24) = (u32)alert;
        last_alert = alert;
        REG(0x20) = sequence; /* Publish both outputs together, tagged by round. */
        last_sequence = sequence;
    }
}
