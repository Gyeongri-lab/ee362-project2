`timescale 1ns/1ps
module tb_pwm;
    reg clk=0;always #500 clk=~clk;
    reg resetn=0,enable=0;
    reg [15:0] pan_us=1500,tilt_us=1400;
    wire pan_pwm,tilt_pwm;
    servo_pwm #(.CLOCK_HZ(1000000)) dut(
        .clk(clk),.resetn(resetn),.enable(enable),.pan_us(pan_us),.tilt_us(tilt_us),
        .pan_pwm(pan_pwm),.tilt_pwm(tilt_pwm));
    time rising;
    initial begin
        repeat(3) @(negedge clk);resetn=1;enable=1;
        @(posedge pan_pwm);rising=$time;
        repeat(500) @(negedge clk);pan_us=1700;
        @(negedge pan_pwm);
        if($time-rising!=1500000) $fatal(1,"PWM changed width inside a frame");
        @(posedge pan_pwm);rising=$time;
        @(negedge pan_pwm);
        if($time-rising!=1700000) $fatal(1,"New PWM width not applied next frame");
        enable=0;repeat(2) @(negedge clk);
        if(pan_pwm || tilt_pwm) $fatal(1,"Disabled PWM not low");
        $display("PASS PWM: exact pulse width, frame-boundary update, output disable");$finish;
    end
    initial begin #100000000; $fatal(1,"PWM watchdog"); end
endmodule
