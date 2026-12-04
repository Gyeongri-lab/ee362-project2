`timescale 1ns/1ps
`include "config.vh"
// One actual PicoRV32 lane running firmware/firmware.hex. Rounds are fed
// directly through the frozen-input MMIO and the alert level is checked.
module tb_alert;
    localparam P=1, E=2, J=4, S=8; // target_valid, comm_error, judge_off, pwm_enable
    localparam C=`CFG_CONFIRM_FRAMES, M=`CFG_MISS_LIMIT;
    localparam CX=`CFG_IMAGE_WIDTH/2, CY=`CFG_IMAGE_HEIGHT/2, CENTER=`CFG_SERVO_CENTER_US;
    localparam G=`CFG_APPROACH_DELTA/8+1, D=`CFG_MOVE_DELTA/8+1;
    localparam PS=(D+(1<<`CFG_WORLD_SHIFT)-1)>>`CFG_WORLD_SHIFT, PD=PS<<`CFG_WORLD_SHIFT;
    localparam DIR=`CFG_PAN_DIRECTION;

    reg clk=0;
    always #10 clk=~clk;
    reg resetn=0;
    reg [31:0] seq=0, flags=0;
    reg [15:0] x=CX, y=CY, w=40, h=40, pan=CENTER, tilt=CENTER;
    wire [47:0] result;
    wire [31:0] result_sequence;
    wire trap;
    cpu_lane dut(.clk(clk),.resetn(resetn),.sequence(seq),.flags(flags),.x(x),.y(y),.w(w),.h(h),
                 .previous_pan(pan),.previous_tilt(tilt),.result(result),
                 .result_sequence(result_sequence),.trap(trap));

    integer checked=0, k, t;

    task round;
        input [3:0] f;
        input integer nx, npan, nw;
        input integer expect;
        begin
            @(negedge clk);
            flags=f; x=nx; pan=npan; w=nw; h=40; seq=seq+1;
            t=0;
            while(result_sequence!==seq && t<5000) begin @(posedge clk); t=t+1; end
            if(trap) $fatal(1,"PicoRV32 trapped at round %0d",seq);
            if(result_sequence!==seq) $fatal(1,"FAIL round %0d: no commit",seq);
            if(result[47:32]!==expect)
                $fatal(1,"FAIL round %0d flags=%b: expected alert %0d, got %0d",seq,f,expect,result[47:32]);
            checked=checked+1;
        end
    endtask

    task lose; // M lost frames: level held until the M-th, then 0.
        input integer held;
        begin
            for(k=1;k<=M;k=k+1) round(0,0,CENTER,40,k<M ? held : 0);
        end
    endtask

    initial begin
        repeat(5) @(posedge clk); resetn=1;

        // 1. Single-frame blip never raises an alert.
        round(P,CX+40,CENTER,40,C>1 ? 0 : 1);
        lose(C>1 ? 0 : 1);
        // 2. Steady target: confirmed after C frames, stays at 1.
        for(k=1;k<=C+10;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
        // 3. Link error holds the output.
        round(E,0,CENTER,40,1);
        // 4. Short loss is tolerated.
        for(k=1;k<M;k=k+1) round(0,0,CENTER,40,1);
        round(P,CX,CENTER,40,1);
        // 5. Approach: box grows G per frame against the frame 8 detections ago.
        for(k=1;k<=8;k=k+1) round(P,CX,CENTER,40+k*G,k*G>=`CFG_APPROACH_DELTA ? 2 : 1);
        for(k=1;k<=3;k=k+1) round(P,CX,CENTER,40+8*G,2);
        // 6. Losing the target for M frames clears the latched threat.
        lose(2);
        // 7. Crossing motion with a fixed camera.
        for(k=1;k<=C+8;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
        for(k=1;k<=8;k=k+1) round(P,CX+k*D,CENTER,40,k*D>=`CFG_MOVE_DELTA ? 2 : 1);
        lose(2);
        // 8. Camera follows a fixed target: pixels move, world position does not.
        for(k=1;k<=14;k=k+1)
            round(P|S,CX+DIR*36-DIR*k*PD,CENTER+k*PS,40,k<C ? 0 : 1);
        lose(1);
        // 9. Same pixel motion with servos off is real motion.
        for(k=1;k<=10;k=k+1)
            round(P,CX+DIR*36-DIR*k*PD,CENTER+k*PS,40,k<C ? 0 : (k<=8 ? 1 : 2));
        lose(2);
        // 10. Judge off baseline: any detection alerts at once, no hold.
        round(P|J,CX+40,CENTER,40,2);
        round(J,0,CENTER,40,0);
        round(E|J,0,CENTER,40,0);
        round(P|J,CX,CENTER,40,2);
        round(E|J,0,CENTER,40,2);
        round(J,0,CENTER,40,0);

        $display("PASS alert: %0d checked rounds on an actual RV32I core",checked);
        $finish;
    end
endmodule
