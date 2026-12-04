`timescale 1ns/1ps
// Independent bit-level v1 protocol/transaction regression. The camera builds
// wire packets from the published SEN0305 format, not from DUT internals.
module tb_huskylens;
    localparam DIV=10;
    reg clk=0;always #500 clk=~clk;
    reg resetn=0,can_request=1,cam_tx=1;
    wire fpga_tx,sample_strobe,target_valid,comm_error,link_ready;
    wire [15:0] x,y,frame_number;
    huskylens #(.CLOCK_HZ(1000000),.BAUD(100000),.BOOT_MS(1),.POLL_MS(2),
                .TIMEOUT_MS(12),.IMAGE_WIDTH(320),.IMAGE_HEIGHT(240),.TARGET_ID(1)) dut(
        .clk(clk),.resetn(resetn),.can_request(can_request),.rx(cam_tx),.tx(fpga_tx),
        .sample_strobe(sample_strobe),.target_valid(target_valid),.comm_error(comm_error),
        .x(x),.y(y),.frame_number(frame_number),.link_ready(link_ready)
    );
    integer camera_mode=0,camera_frame=100,camera_x=230,camera_y=170;
    integer requests=0,knocks=0,samples=0,checked=0;
    reg [7:0] request_payload[0:255],payload[0:255];
    reg [7:0] value,address,command,length,sum,received_sum;
    integer k,mode_copy,frame_copy,x_copy,y_copy;
    always @(posedge sample_strobe) samples=samples+1;

    task send_byte;
        input [7:0] data;
        integer bit_no;
        begin
            @(negedge clk);cam_tx=0;
            repeat(DIV) @(negedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                cam_tx=data[bit_no];repeat(DIV) @(negedge clk);
            end
            cam_tx=1;repeat(DIV) @(negedge clk);
        end
    endtask
    task receive_byte;
        output [7:0] data;
        integer bit_no;
        begin
            @(negedge fpga_tx);
            repeat(DIV+DIV/2) @(posedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                data[bit_no]=fpga_tx;repeat(DIV) @(posedge clk);
            end
            if(fpga_tx!==1'b1) $fatal(1,"Request UART stop bit invalid");
        end
    endtask
    task send_bad_stop;
        input [7:0] data;
        integer bit_no;
        begin
            @(negedge clk);cam_tx=0;repeat(DIV) @(negedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                cam_tx=data[bit_no];repeat(DIV) @(negedge clk);
            end
            cam_tx=0;repeat(DIV) @(negedge clk);
            cam_tx=1;repeat(2*DIV) @(negedge clk);
        end
    endtask
    task clear_payload;
        integer i;
        begin for(i=0;i<256;i=i+1) payload[i]=0;end
    endtask
    task send_packet;
        input [7:0] addr,cmd,len;
        input corrupt;
        integer i;
        reg [7:0] checksum;
        begin
            checksum=8'h55+8'haa+addr+len+cmd;
            send_byte(8'h55);send_byte(8'haa);send_byte(addr);send_byte(len);send_byte(cmd);
            for(i=0;i<len;i=i+1) begin send_byte(payload[i]);checksum=checksum+payload[i];end
            send_byte(corrupt ? checksum^8'h80 : checksum);
        end
    endtask
    task send_info;
        input integer count,frame_id;
        input [7:0] len;
        input corrupt;
        begin
            clear_payload;
            payload[0]=count;payload[1]=count>>8;payload[2]=1;
            payload[4]=frame_id;payload[5]=frame_id>>8;
            send_packet(8'h11,8'h29,len,corrupt);
        end
    endtask
    task send_block;
        input integer bx,by,bw,bh,id;
        input [7:0] addr,len;
        input corrupt;
        begin
            clear_payload;
            payload[0]=bx;payload[1]=bx>>8;payload[2]=by;payload[3]=by>>8;
            payload[4]=bw;payload[5]=bw>>8;payload[6]=bh;payload[7]=bh>>8;
            payload[8]=id;payload[9]=id>>8;
            send_packet(addr,8'h2a,len,corrupt);
        end
    endtask

    initial begin
        wait(resetn);
        forever begin
            receive_byte(value);if(value!==8'h55) $fatal(1,"v1 header[0]");
            receive_byte(value);if(value!==8'haa) $fatal(1,"v1 header[1]");
            receive_byte(address);receive_byte(length);receive_byte(command);
            if(address!==8'h11) $fatal(1,"v1 address");
            sum=8'h55+8'haa+address+length+command;
            for(k=0;k<length;k=k+1) begin
                receive_byte(request_payload[k]);sum=sum+request_payload[k];
            end
            receive_byte(received_sum);
            if(sum!==received_sum) $fatal(1,"v1 request checksum");
            repeat(2*DIV) @(posedge clk);
            case(command)
                8'h2c: begin
                    if(length!=0) $fatal(1,"KNOCK length");
                    knocks=knocks+1;clear_payload;send_packet(8'h11,8'h2e,0,0);
                end
                8'h2d: begin
                    if(length!=2 || request_payload[0]!=1 || request_payload[1]!=0)
                        $fatal(1,"Object Tracking algorithm must be LE 0x0001");
                    clear_payload;send_packet(8'h11,8'h2e,0,0);
                end
                8'h21: begin
                    if(length!=0) $fatal(1,"REQUEST_BLOCKS length");
                    requests=requests+1;mode_copy=camera_mode;frame_copy=camera_frame;
                    x_copy=camera_x;y_copy=camera_y;
                    case(mode_copy)
                        1: send_info(0,frame_copy,10,0);
                        3: begin end
                        5: begin send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,40,40,2,8'h11,10,0);end
                        6,13: begin
                            send_info(3,frame_copy,10,0);
                            send_block(50,60,40,40,2,8'h11,10,0);
                            send_block(x_copy,y_copy,40,40,1,8'h11,10,0);
                            send_block(250,200,40,40,3,8'h11,10,mode_copy==13);
                        end
                        7: begin
                            send_info(2,frame_copy,10,0);
                            // Two target boxes: the larger (closer) second one must win.
                            send_block(x_copy+1,y_copy,30,30,1,8'h11,10,0);
                            send_block(x_copy,y_copy,40,40,1,8'h11,10,0);
                        end
                        8: send_info(1,frame_copy,8,0);
                        9: begin send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,40,40,1,8'h11,8,0);end
                        10: begin send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,40,40,1,8'h12,10,0);end
                        11: begin
                            send_info(1,frame_copy,10,0);
                            send_byte(8'h55);send_byte(8'haa);send_byte(8'h11);
                            send_byte(10);send_byte(8'h2a);send_byte(x_copy);
                        end
                        14: send_info(1,frame_copy,10,1);
                        17: begin
                            send_byte(8'h03);send_byte(8'h55);send_byte(8'h55);
                            send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,40,40,1,8'h11,10,0);
                        end
                        18: send_info(1,frame_copy,11,0); // Buffer length is bounded.
                        19: send_info(33,frame_copy,10,0); // Bounded response count.
                        20: begin
                            clear_payload;payload[0]=1;payload[4]=frame_copy;payload[5]=frame_copy>>8;
                            send_packet(8'h11,8'h29,10,0);
                            send_block(x_copy,y_copy,40,40,1,8'h11,10,0); // Claimed ID without any learned ID.
                        end
                        21: begin clear_payload;send_packet(8'h11,8'h2e,0,0);end
                        22: begin send_info(1,frame_copy,10,0);clear_payload;send_packet(8'h11,8'h2e,0,0);end
                        23: begin send_info(1,frame_copy,10,0);send_block(x_copy,240,40,40,1,8'h11,10,0);end
                        24: begin send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,321,40,1,8'h11,10,0);end
                        25: begin send_info(1,frame_copy,10,0);send_block(x_copy,y_copy,40,241,1,8'h11,10,0);end
                        26: send_block(x_copy,y_copy,40,40,1,8'h11,10,0); // BLOCK before INFO.
                        27: send_bad_stop(8'h55);
                        28: begin clear_payload;send_packet(8'h11,8'h3d,0,0);end // Camera BUSY is not data.
                        29: begin send_info(1,frame_copy,10,0);send_block(320,y_copy,40,40,2,8'h11,10,0);end
                        default: begin
                            send_info(1,frame_copy,10,0);
                            send_block(mode_copy==4 ? 320 : x_copy,y_copy,
                                       mode_copy==15 ? 0 : 40,mode_copy==16 ? 0 : 40,
                                       1,8'h11,10,mode_copy==2);
                        end
                    endcase
                end
                default: $fatal(1,"Unexpected v1 command %h",command);
            endcase
        end
    end

    task check_sample;
        input valid_expected,error_expected;
        input integer frame_expected;
        begin
            @(posedge sample_strobe);#1;checked=checked+1;
            if(target_valid!==valid_expected || comm_error!==error_expected)
                $fatal(1,"Sample %0d mode %0d flags valid=%b error=%b",checked,camera_mode,target_valid,comm_error);
            if(valid_expected && (x!==camera_x || y!==camera_y || frame_number!==frame_expected || !link_ready))
                $fatal(1,"Sample %0d data x=%0d y=%0d frame=%0d link=%b",checked,x,y,frame_number,link_ready);
            $display("PASS v1 sample=%0d mode=%0d valid=%b error=%b frame=%0d",checked,camera_mode,target_valid,comm_error,frame_number);
        end
    endtask
    task test_mode;
        input integer new_mode,new_frame;
        input valid_expected,error_expected;
        begin
            camera_mode=new_mode;camera_frame=new_frame;
            check_sample(valid_expected,error_expected,new_frame);
        end
    endtask
    integer before_samples,before_requests,mode_no;
    initial begin
        repeat(10) @(negedge clk);resetn=1;
        check_sample(1,0,100);
        test_mode(1,101,0,0);
        test_mode(5,102,0,0);
        test_mode(6,103,1,0);

        before_samples=samples;before_requests=requests;
        wait(requests>=before_requests+2);
        repeat(7000) @(posedge clk);#1;
        if(samples!=before_samples) $fatal(1,"Duplicate frame generated an extra control sample");
        $display("PASS v1 duplicate frame suppressed across repeated requests");
        test_mode(0,104,1,0);
        test_mode(0,65535,1,0);
        test_mode(0,0,1,0);

        // Malformed transactions invalidate the sample, followed by a complete
        // KNOCK/algorithm handshake and a fresh valid observation.
        for(mode_no=2;mode_no<=29;mode_no=mode_no+1) begin
            if(mode_no!=5 && mode_no!=6 && mode_no!=7 && mode_no!=12 && mode_no!=17) begin
                test_mode(mode_no,200+mode_no,0,1);
                test_mode(0,300+mode_no,1,0);
            end
        end
        test_mode(7,399,1,0); // duplicate target ID: largest box selected
        test_mode(17,400,1,0);
        camera_x=0;camera_y=0;test_mode(0,401,1,0);
        camera_x=319;camera_y=239;test_mode(0,402,1,0);

        // A rebooted camera may reuse its last frame number after an error.
        test_mode(3,402,0,1);
        test_mode(0,402,1,0);

        can_request=0;before_requests=requests;
        repeat(10000) @(posedge clk);#1;
        if(requests!=before_requests) $fatal(1,"Camera ignored can_request backpressure");
        can_request=1;test_mode(0,403,1,0);
        if(knocks<13) $fatal(1,"Failure recovery did not perform camera handshakes");
        $display("PASS v1 protocol: %0d checked samples, %0d requests, %0d handshakes",checked,requests,knocks);
        $finish;
    end
    initial begin #2000000000;$fatal(1,"v1 protocol watchdog");end
endmodule
