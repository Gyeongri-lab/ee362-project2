// Both widths are latched only at the start of a 20 ms PWM frame.
// Inputs are pulse widths in us, NOT measured mechanical angles.
module servo_pwm #(
    parameter CLOCK_HZ = 50000000,
    parameter PERIOD_US = 20000,
    parameter CENTER_US = 1500
)(
    input clk, input resetn, input enable,
    input [15:0] pan_us, input [15:0] tilt_us,
    output pan_pwm, output tilt_pwm
);
    localparam TICKS_PER_US = CLOCK_HZ / 1000000;
    localparam PERIOD = TICKS_PER_US * PERIOD_US;
    reg [31:0] counter, active_pan, active_tilt;
    reg was_enabled;
    always @(posedge clk) begin
        if (!resetn || !enable) begin
            counter <= 0; was_enabled <= 0;
            active_pan <= CENTER_US*TICKS_PER_US;
            active_tilt <= CENTER_US*TICKS_PER_US;
        end else if (!was_enabled) begin
            was_enabled <= 1; counter <= 0;
            active_pan <= pan_us*TICKS_PER_US;
            active_tilt <= tilt_us*TICKS_PER_US;
        end else if (counter == PERIOD-1) begin
            counter <= 0;
            active_pan <= pan_us*TICKS_PER_US;
            active_tilt <= tilt_us*TICKS_PER_US;
        end else counter <= counter+1;
    end
    assign pan_pwm = enable && was_enabled && counter < active_pan;
    assign tilt_pwm = enable && was_enabled && counter < active_tilt;
endmodule
