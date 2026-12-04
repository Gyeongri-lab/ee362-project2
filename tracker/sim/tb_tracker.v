`timescale 1ns/1ps
`include "config.vh"
// Bit-level SEN0305 camera -> v1 parser -> three actual PicoRV32 cores
// executing firmware/firmware.hex -> same-round voter -> two PWM channels.
// No CPU and no control calculation are mocked.
module tb_tracker;
    localparam DIV=10;
    reg clk=0;
    always #500 clk=~clk;
    reg resetn=0,cam_tx=1,mode_tmr=1,inject_fault=0,pwm_enable=1;
    wire fpga_tx,pan_pwm,tilt_pwm,target_valid,comm_error,link_ready,mismatch,vote_error;
    wire [15:0] pan_us,tilt_us;
    wire [1:0] alert_level;
    wire [2:0] cpu_traps,done_mask;
    wire round_finished,round_ok;
    wire [31:0] sequence;
    tracker_system #(.CLOCK_HZ(1000000),.BAUD(100000),.BOOT_MS(1),.POLL_MS(2),
                     .REPLY_TIMEOUT_MS(12),.CPU_TIMEOUT_MS(5)) dut(
        .clk(clk),.resetn(resetn),.uart_rx_pin(cam_tx),.uart_tx_pin(fpga_tx),
        .mode_tmr(mode_tmr),.inject_fault(inject_fault),.pwm_enable(pwm_enable),.judge_off(1'b0),.alert_level(alert_level),
        .pan_pwm(pan_pwm),.tilt_pwm(tilt_pwm),.pan_us(pan_us),.tilt_us(tilt_us),
        .target_valid(target_valid),.comm_error(comm_error),.link_ready(link_ready),
        .mismatch(mismatch),.vote_error(vote_error),.cpu_traps(cpu_traps),.done_mask(done_mask),
        .round_finished(round_finished),.round_ok(round_ok),.sequence(sequence)
    );

    // 0 normal, 1 lost, 2 corrupt block, 3 silent, 4 invalid coordinate,
    // 5 other ID, 6 three blocks with ID1 in the middle, 7 corrupt last block.
    integer camera_mode=0,camera_x=230,camera_y=170;
    integer camera_frame=1;
    reg repeat_frame=0;
    integer knocks=0,requests=0,checked=0;
    reg [7:0] rx_payload[0:255],tx_payload[0:255];
    reg [7:0] command,address,length;
    integer j,mode_copy,x_copy,y_copy,frame_copy;
    reg [7:0] byte_value,received_sum,expected_sum;

    task send_byte;
        input [7:0] value;
        integer bit_no;
        begin
            @(negedge clk); cam_tx=0;
            repeat(DIV) @(negedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                cam_tx=value[bit_no];repeat(DIV) @(negedge clk);
            end
            cam_tx=1;repeat(DIV) @(negedge clk);
        end
    endtask
    task receive_byte;
        output [7:0] value;
        integer bit_no;
        begin
            @(negedge fpga_tx);
            repeat(DIV+DIV/2) @(posedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                value[bit_no]=fpga_tx;repeat(DIV) @(posedge clk);
            end
            if(fpga_tx!==1'b1) $fatal(1,"FPGA UART stop bit invalid");
        end
    endtask
    task clear_payload;
        integer k;
        begin for(k=0;k<256;k=k+1) tx_payload[k]=0; end
    endtask
    task send_packet;
        input [7:0] cmd,len;
        input corrupt;
        integer k;
        reg [7:0] sum;
        begin
            sum=8'h55+8'haa+8'h11+len+cmd;
            send_byte(8'h55);send_byte(8'haa);send_byte(8'h11);send_byte(len);send_byte(cmd);
            for(k=0;k<len;k=k+1) begin send_byte(tx_payload[k]);sum=sum+tx_payload[k];end
            send_byte(corrupt ? sum^8'h80 : sum);
        end
    endtask
    task send_info;
        input integer count,frame_id;
        begin
            clear_payload;
            tx_payload[0]=count;tx_payload[1]=count>>8;
            tx_payload[2]=1;
            tx_payload[4]=frame_id;tx_payload[5]=frame_id>>8;
            send_packet(8'h29,10,0);
        end
    endtask
    task send_block;
        input integer bx,by,id;
        input corrupt;
        begin
            clear_payload;
            tx_payload[0]=bx;tx_payload[1]=bx>>8;
            tx_payload[2]=by;tx_payload[3]=by>>8;
            tx_payload[4]=40;tx_payload[6]=40;
            tx_payload[8]=id;tx_payload[9]=id>>8;
            send_packet(8'h2a,10,corrupt);
        end
    endtask

    // The camera validates every outgoing v1 request, including its checksum.
    initial begin
        wait(resetn);
        forever begin
            receive_byte(byte_value);
            if(byte_value!==8'h55) $fatal(1,"Wrong request header 0");
            receive_byte(byte_value);
            if(byte_value!==8'haa) $fatal(1,"Wrong request header 1");
            receive_byte(address);receive_byte(length);receive_byte(command);
            if(address!==8'h11) $fatal(1,"Wrong v1 request address");
            expected_sum=8'h55+8'haa+address+length+command;
            for(j=0;j<length;j=j+1) begin
                receive_byte(rx_payload[j]);expected_sum=expected_sum+rx_payload[j];
            end
            receive_byte(received_sum);
            if(received_sum!==expected_sum) $fatal(1,"Wrong request checksum");
            repeat(2*DIV) @(posedge clk);
            clear_payload;
            case(command)
                8'h2c: begin
                    if(length!=0) $fatal(1,"KNOCK must have no payload");
                    knocks=knocks+1;send_packet(8'h2e,0,0);
                end
                8'h2d: begin
                    if(length!=2 || rx_payload[0]!=`CFG_HUSKY_ALGORITHM || rx_payload[1]!=0)
                        $fatal(1,"Algorithm request must match HUSKY_ALGORITHM");
                    send_packet(8'h2e,0,0);
                end
                8'h21: begin
                    if(length!=0) $fatal(1,"REQUEST_BLOCKS must have no payload");
                    requests=requests+1;
                    mode_copy=camera_mode;x_copy=camera_x;y_copy=camera_y;
                    if(!repeat_frame) camera_frame=(camera_frame+1)&16'hffff;
                    frame_copy=camera_frame;
                    case(mode_copy)
                        1: send_info(0,frame_copy);
                        3: begin end
                        5: begin send_info(1,frame_copy);send_block(x_copy,y_copy,2,0);end
                        6,7: begin
                            send_info(3,frame_copy);
                            send_block(70,60,2,0);
                            send_block(x_copy,y_copy,1,0);
                            send_block(250,200,3,mode_copy==7);
                        end
                        default: begin
                            send_info(1,frame_copy);
                            send_block(mode_copy==4 ? 320 : x_copy,y_copy,1,mode_copy==2);
                        end
                    endcase
                end
                default: $fatal(1,"Unexpected FPGA v1 command %h",command);
            endcase
        end
    end

    task check_round;
        input integer expected_pan,expected_tilt;
        input expected_target,expected_comm,expected_ok;
        reg [511:0] snapshot;
        reg [2:0] snapshot_done;
        reg [31:0] snap_r0,snap_r1,snap_r2;
        integer lane_no;
        begin
            @(posedge round_finished); #1;
            checked=checked+1;
            if(cpu_traps!==0) $fatal(1,"PicoRV32 trapped: %b",cpu_traps);
            if(pan_us!==expected_pan || tilt_us!==expected_tilt)
                $fatal(1,"Round %0d expected %0d/%0d, got %0d/%0d",sequence,expected_pan,expected_tilt,pan_us,tilt_us);
            if(target_valid!==expected_target || comm_error!==expected_comm || round_ok!==expected_ok)
                $fatal(1,"Round flags incorrect: target=%b comm=%b ok=%b",target_valid,comm_error,round_ok);
            // Independent expectations for the alert inputs: mode 5 shows only BIRD_ID (2),
            // mode 6 shows ID2 next to ID1, and every block the camera sends is 40 x 40.
            if(dut.input_flags[4]!==(mode_copy==5) || (mode_copy==5 && alert_level!==2'd3))
                $fatal(1,"Bird flag/level wrong: mode=%0d other=%b alert=%0d",mode_copy,dut.input_flags[4],alert_level);
            if(dut.input_w!==(expected_target ? 40 : 0) || dut.input_h!==(expected_target ? 40 : 0))
                $fatal(1,"Box size wrong: w=%0d h=%0d",dut.input_w,dut.input_h);
            if(dut.input_flags[3:2]!=={pwm_enable,1'b0})
                $fatal(1,"PWM/judge_off flag bits wrong: %b",dut.input_flags[3:2]);
            snapshot=dut.diagnostic_data;
            snapshot_done=snapshot[56+:3];
            snap_r0=snapshot[160+:32];snap_r1=snapshot[192+:32];snap_r2=snapshot[224+:32];
            if(snapshot[0+:32]!==sequence || snapshot[32+:16]!==dut.input_frame ||
               snapshot[64+:16]!==dut.input_x || snapshot[80+:16]!==dut.input_y ||
               snapshot[96+:16]!==dut.previous_pan || snapshot[112+:16]!==dut.previous_tilt ||
               snapshot[256+:16]!==pan_us || snapshot[272+:16]!==tilt_us)
                $fatal(1,"Diagnostic snapshot input/output/round fields disagree with completed control round");
            if(expected_target && (snapshot[64+:16]!==x_copy || snapshot[80+:16]!==y_copy ||
                                   snapshot[32+:16]!==frame_copy))
                $fatal(1,"Diagnostic snapshot did not preserve the received camera coordinates/frame");
            if(snapshot[48+:8]!=={dut.round_pwm,expected_ok,!expected_ok,mismatch,
                                  dut.round_fault,dut.round_tmr,expected_comm,expected_target} ||
               snapshot[59+:3]!==cpu_traps || snapshot[480+:8]!=={6'b0,alert_level} ||
               snapshot[488+:8]!=={3'b0,dut.input_flags[4:0]} || snapshot[496+:16]!==0)
                $fatal(1,"Diagnostic flags/traps/reserved fields incorrect");
            if(snapshot[160+:32] !== (snapshot[128+:32] ^ (dut.round_fault ? 32'h40 : 32'h0)))
                $fatal(1,"Diagnostic raw/injected CPU0 outputs disagree");
            if(snapshot[288+:32]!==snapshot[448+:32]-snapshot[416+:32] ||
               snapshot[288+:32]==0 || snapshot[288+:32]>5000)
                $fatal(1,"Diagnostic processing duration/start/end timestamps disagree");
            for(lane_no=0;lane_no<3;lane_no=lane_no+1) begin
                if(snapshot_done[lane_no] && snapshot[320+lane_no*32+:32]!==sequence)
                    $fatal(1,"Diagnostic marked a result from another round complete");
            end
            if(expected_ok) begin
                if(dut.round_tmr) begin
                    if(!((snapshot_done[0] && snapshot_done[1] && snap_r0==snap_r1) ||
                         (snapshot_done[0] && snapshot_done[2] && snap_r0==snap_r2) ||
                         (snapshot_done[1] && snapshot_done[2] && snap_r1==snap_r2)))
                        $fatal(1,"Successful TMR round has no same-round agreeing pair in snapshot");
                end else if(!snapshot_done[0])
                    $fatal(1,"Successful direct round has no CPU0 result in snapshot");
            end
            @(posedge clk);#1;
            if(dut.diagnostic_data!==snapshot)
                $fatal(1,"Diagnostic snapshot changed after decision edge");
            $display("PASS round=%0d pan=%0d tilt=%0d target=%b comm=%b mismatch=%b ok=%b",sequence,pan_us,tilt_us,target_valid,comm_error,mismatch,round_ok);
        end
    endtask

    function integer step_up;
        input integer previous;
        begin step_up=previous<1690 ? previous+10 : 1700;end
    endfunction
    integer before_pan,before_tilt,before_requests,k;
    reg [31:0] before_sequence;
    initial begin
        repeat(10) @(negedge clk);resetn=1;
        check_round(1510,1510,1,0,1);
        check_round(1520,1520,1,0,1);
        camera_x=160;camera_y=120;
        check_round(1520,1520,1,0,1);
        camera_x=150;camera_y=110;
        check_round(1520,1520,1,0,1); // Inclusive lower dead-band edge.
        camera_x=170;camera_y=130;
        check_round(1520,1520,1,0,1); // Inclusive upper dead-band edge.
        camera_x=149;camera_y=109;
        check_round(1510,1510,1,0,1);
        camera_x=171;camera_y=131;
        check_round(1520,1520,1,0,1);
        camera_x=149;camera_y=131;
        check_round(1510,1530,1,0,1); // Axes can move in opposite directions.
        camera_x=171;camera_y=109;
        check_round(1520,1520,1,0,1);
        camera_mode=1;
        check_round(1520,1520,0,0,1);
        camera_mode=5;
        check_round(1520,1520,0,0,1); // A different learned ID is not our target.
        camera_mode=6;camera_x=230;camera_y=170;
        check_round(1530,1530,1,0,1); // Drain all three blocks, select ID1.
        camera_mode=0;inject_fault=1;
        check_round(1540,1540,1,0,1);
        if(!mismatch) $fatal(1,"TMR did not expose injected mismatch");
        // Keep the fault enabled: fresh camera input must keep moving both axes.
        for(k=0;k<3;k=k+1) begin
            before_pan=pan_us;before_tilt=tilt_us;
            check_round(before_pan+10,before_tilt+10,1,0,1);
        end
        mode_tmr=0;
        check_round((1580^64),1580,1,0,1);
        mode_tmr=1;inject_fault=0;
        before_pan=pan_us;before_tilt=tilt_us;
        camera_mode=2;
        check_round(before_pan,before_tilt,0,1,1);
        camera_mode=4;
        check_round(before_pan,before_tilt,0,1,1);
        camera_mode=7;
        check_round(before_pan,before_tilt,0,1,1); // Late bad block cannot publish ID1 early.
        camera_mode=3;
        check_round(before_pan,before_tilt,0,1,1);
        camera_mode=0;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);
        if(knocks<5) $fatal(1,"Camera failures did not restart handshake");

        // Same sensor frame must not increment commands or the control round.
        repeat_frame=1;before_sequence=sequence;before_requests=requests;
        before_pan=pan_us;before_tilt=tilt_us;
        wait(requests>=before_requests+2);
        repeat(4500) @(posedge clk);#1;
        if(sequence!=before_sequence || pan_us!=before_pan || tilt_us!=before_tilt)
            $fatal(1,"Repeated sensor frame was used more than once");
        repeat_frame=0;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);

        // Frame-number wrap is a new observation, not a stale/control-tag match.
        camera_frame=16'hfffe;
        before_pan=pan_us;before_tilt=tilt_us;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);
        before_pan=pan_us;before_tilt=tilt_us;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);

        // A stalled CPU cannot block two agreeing, same-round outputs.
        before_pan=pan_us;before_tilt=tilt_us;
        force dut.lane[2].u_lane.mem_ready=1'b0;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);
        before_pan=pan_us;before_tilt=tilt_us;
        force dut.lane[1].u_lane.mem_ready=1'b0;
        check_round(before_pan,before_tilt,1,0,0);
        if(!vote_error) $fatal(1,"No-quorum deadline was not reported");
        release dut.lane[1].u_lane.mem_ready;
        release dut.lane[2].u_lane.mem_ready;
        check_round(step_up(before_pan),step_up(before_tilt),1,0,1);

        // Reach each physical command limit through actual firmware execution.
        for(k=0;k<25;k=k+1) begin
            before_pan=pan_us+10;if(before_pan>1700) before_pan=1700;
            before_tilt=tilt_us+10;if(before_tilt>1700) before_tilt=1700;
            check_round(before_pan,before_tilt,1,0,1);
        end
        if(pan_us!=1700 || tilt_us!=1700) $fatal(1,"Upper command bound not reached");
        camera_x=0;camera_y=0;
        for(k=0;k<45;k=k+1) begin
            before_pan=pan_us-10;if(before_pan<1300) before_pan=1300;
            before_tilt=tilt_us-10;if(before_tilt<1300) before_tilt=1300;
            check_round(before_pan,before_tilt,1,0,1);
        end
        if(pan_us!=1300 || tilt_us!=1300) $fatal(1,"Lower command bound not reached");
        camera_x=319;camera_y=239;
        check_round(1310,1310,1,0,1); // Largest legal v1 coordinate.
        pwm_enable=0;repeat(3) @(posedge clk);#1;
        if(pan_pwm || tilt_pwm) $fatal(1,"Disabled PWM is not low");
        $display("PASS integration: %0d checked rounds, %0d camera requests, %0d handshakes; three actual RV32I cores",checked,requests,knocks);
        $finish;
    end
    initial begin #2000000000; $fatal(1,"Integration watchdog: firmware or v1 UART did not progress"); end
endmodule
