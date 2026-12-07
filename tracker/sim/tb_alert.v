`timescale 1ns/1ps
`include "config.vh"
// One actual PicoRV32 lane running firmware/firmware.hex. Rounds are fed
// directly through the frozen-input MMIO and the alert level is checked.
module tb_alert;
    localparam P=1, E=2, J=4, S=8, B=16; // target, comm_error, judge_off, pwm, bird ID seen
    localparam C=`CFG_CONFIRM_FRAMES, M=`CFG_MISS_LIMIT;
    localparam CX=`CFG_IMAGE_WIDTH/2, CY=`CFG_IMAGE_HEIGHT/2, CENTER=`CFG_SERVO_CENTER_US;
    localparam G=`CFG_APPROACH_DELTA/8+1, D=`CFG_MOVE_DELTA/8+1;
    localparam PS=(D+(1<<`CFG_WORLD_SHIFT)-1)>>`CFG_WORLD_SHIFT, PD=PS<<`CFG_WORLD_SHIFT;
    localparam DIR=`CFG_PAN_DIRECTION, TDIR=`CFG_TILT_DIRECTION;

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

    reg score_hit=0, hit=0;
    integer n;
    integer checked=0, k, t, score, change, prev_change, size, prev_size;

    task round;
        input [4:0] f;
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

    task model; // firmware flutter score for one detection, counted from the last reset
        input integer sz;
        begin
            n=n+1; change=sz-prev_size;
            if(n>=3) score=score+(change>prev_change ? change-prev_change : prev_change-change)-(score>>>3);
            prev_change=change; prev_size=sz;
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
        lose(0);
        // 10b. Judge off clears a confirmed track: turning it back on
        //      starts confirmation from zero.
        for(k=1;k<=C;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
        round(P|J,CX,CENTER,40,2);
        for(k=1;k<=C;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
        lose(1);
        // 11. Camera classifies the object as the bird ID: level 3 at once,
        //     baseline still alerts; a drone afterwards starts confirmation again.
        for(k=1;k<=C;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
        round(B,0,CENTER,40,3);   // bird while a drone was confirmed (level 1)
        for(k=1;k<=C;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1); // confirmation restarts
        round(B|J,0,CENTER,40,2);
        lose(0);
        // 12. Flapping: box size alternates, so the drone-class object is judged a bird.
        score=0; prev_change=0; prev_size=0;
        for(k=1;k<=12;k=k+1) begin
            size=80+((k & 1) ? 8 : 0);
            change=size-prev_size;
            if(k>=3) score=score+(change>prev_change ? change-prev_change : prev_change-change)-(score>>>3);
            prev_change=change; prev_size=size;
            round(P,CX,CENTER,size-40,k<C ? 0 : ((k>=8 && score>=`CFG_FLUTTER_LIMIT) || (k>8 && score_hit) ? 3 : 1));
            if(k>=8 && score>=`CFG_FLUTTER_LIMIT) score_hit=1;
        end
        if(!score_hit) $fatal(1,"FAIL flutter test never reached FLUTTER_LIMIT; adjust the test pattern");
        lose(3);
        // 13. Same as 8 on the tilt axis: camera follows, world y stays fixed.
        for(k=1;k<=14;k=k+1) begin
            y=CY+TDIR*36-TDIR*k*PD; tilt=CENTER+k*PS;
            round(P|S,CX,CENTER,40,k<C ? 0 : 1);
        end
        y=CY; tilt=CENTER;
        lose(1);
        // 14. A latched threat (2) is overridden by flapping (3).
        score=0; n=0; hit=0;
        for(k=1;k<=C+8;k=k+1) begin model(80); round(P,CX,CENTER,40,k<C ? 0 : 1); end
        for(k=1;k<=8;k=k+1) begin
            model(80+k*G); round(P,CX,CENTER,40+k*G,k*G>=`CFG_APPROACH_DELTA ? 2 : 1);
        end
        for(k=1;k<=12;k=k+1) begin
            model(80+8*G+((k & 1) ? 8 : 0));
            if(score>=`CFG_FLUTTER_LIMIT) hit=1;
            round(P,CX,CENTER,40+8*G+((k & 1) ? 8 : 0),hit ? 3 : 2);
        end
        if(!hit) $fatal(1,"FAIL scene 14 never reached FLUTTER_LIMIT; adjust the test pattern");
        lose(3);
        // 15. Bird level is released once the flapping stops (score < LIMIT/2),
        //     after which a real approach still raises the threat.
        score=0; n=0; hit=0;
        for(k=1;k<=C+8;k=k+1) begin model(80); round(P,CX,CENTER,40,k<C ? 0 : 1); end
        for(k=1;k<=12;k=k+1) begin
            model(80+((k & 1) ? 8 : 0));
            if(score>=`CFG_FLUTTER_LIMIT) hit=1;
            round(P,CX,CENTER,40+((k & 1) ? 8 : 0),hit ? 3 : 1);
        end
        if(!hit) $fatal(1,"FAIL scene 15 never reached FLUTTER_LIMIT");
        for(k=1;k<=40;k=k+1) begin
            model(80);
            if(hit && score<`CFG_FLUTTER_LIMIT/2) hit=0;
            round(P,CX,CENTER,40,hit ? 3 : 1);
        end
        if(hit) $fatal(1,"FAIL scene 15 bird level never released");
        for(k=1;k<=8;k=k+1) begin
            model(80+k*G); round(P,CX,CENTER,40+k*G,k*G>=`CFG_APPROACH_DELTA ? 2 : 1);
        end
        lose(2);
        // 16. Intermittent detections never confirm; consecutive ones do.
        if(C>1) begin // with CONFIRM_FRAMES=1 every detection confirms at once
            for(k=1;k<=2*C;k=k+1) round((k & 1) ? P : 0,CX,CENTER,40,0);
            for(k=1;k<=C;k=k+1) round(P,CX,CENTER,40,k<C ? 0 : 1);
            lose(1);
        end

        $display("PASS alert: %0d checked rounds on an actual RV32I core",checked);
        $finish;
    end
endmodule
