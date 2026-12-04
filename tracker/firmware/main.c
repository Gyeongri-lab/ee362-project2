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

int main(void)
{
    u32 last_sequence = 0;
    for (;;) {
        u32 sequence = REG(0x00);
        if (sequence == last_sequence) continue;

        /* Hardware freezes this input until the round completes. */
        u32 flags = REG(0x04);
        int x = (int)REG(0x08);
        int y = (int)REG(0x0c);
        int pan = (int)REG(0x10);
        int tilt = (int)REG(0x14);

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
        REG(0x20) = sequence; /* Publish both outputs together, tagged by round. */
        last_sequence = sequence;
    }
}
