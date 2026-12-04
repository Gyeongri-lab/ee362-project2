// SEN0305 HUSKYLENS v1: 55 AA 11 length command payload checksum(sum8).
// KNOCK -> ALGORITHM (1 Object Tracking, 2 Object Recognition) -> REQUEST_BLOCKS. UART is 8N1.
// OTHER_ID (e.g. a learned bird) is reported only as other_seen, never as a target.
// Consume/check the WHOLE response before publishing one learned target.
// A repeated sensor frame never causes another control step.
module huskylens #(
    parameter CLOCK_HZ=50000000, parameter BAUD=9600,
    parameter BOOT_MS=2000, parameter POLL_MS=100, parameter TIMEOUT_MS=1000,
    parameter IMAGE_WIDTH=320, parameter IMAGE_HEIGHT=240,
    parameter TARGET_ID=1, parameter MAX_BLOCKS=32,
    parameter ALGORITHM=1, parameter OTHER_ID=2
)(
    input clk, input resetn, input can_request,
    input rx, output tx,
    output reg sample_strobe, output reg target_valid, output reg comm_error, output reg other_seen,
    output reg [15:0] x, output reg [15:0] y,
    output reg [15:0] w, output reg [15:0] h,
    output reg link_ready,
    output reg [15:0] frame_number
);
    localparam [7:0] ALGORITHM_BYTE=ALGORITHM;
    localparam BOOT=0, BEGIN_REQUEST=1, SEND=2, DRAIN=3, WAIT_REPLY=4, PAUSE=5;
    localparam BOOT_CYCLES=(CLOCK_HZ/1000)*BOOT_MS;
    localparam POLL_CYCLES=(CLOCK_HZ/1000)*POLL_MS;
    localparam TIMEOUT_CYCLES=(CLOCK_HZ/1000)*TIMEOUT_MS;
    reg [2:0] state;
    reg [1:0] phase;
    reg [31:0] timer;
    reg [3:0] tx_index;
    reg [7:0] tx_sum,tx_data;
    reg tx_start;
    wire tx_busy;
    wire [7:0] rx_data;
    wire rx_valid,rx_error;
    uart_tx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) u_tx
        (.clk(clk),.resetn(resetn),.start(tx_start),.data(tx_data),.tx(tx),.busy(tx_busy));
    uart_rx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) u_rx
        (.clk(clk),.resetn(resetn),.rx(rx),.data(rx_data),.valid(rx_valid),.framing_error(rx_error));

    wire [7:0] request_cmd=phase==0 ? 8'h2c : phase==1 ? 8'h2d : 8'h21;
    wire [7:0] request_length=phase==1 ? 8'd2 : 8'd0;
    reg [7:0] next_tx_byte;
    always @* begin
        case(tx_index)
            0: next_tx_byte=8'h55;
            1: next_tx_byte=8'haa;
            2: next_tx_byte=8'h11;
            3: next_tx_byte=request_length;
            4: next_tx_byte=request_cmd;
            5: next_tx_byte=phase==1 ? ALGORITHM_BYTE : tx_sum;
            6: next_tx_byte=8'h00;
            7: next_tx_byte=tx_sum;
            default: next_tx_byte=8'h00;
        endcase
    end

    reg [2:0] parse_state;
    reg [7:0] packet_cmd,packet_length,payload_index,checksum;
    reg [7:0] payload[0:9];
    reg packet_valid,packet_error;
    // Listening during DRAIN also accepts a camera with minimal turnaround.
    wire reply_active=state==DRAIN || state==WAIT_REPLY;
    always @(posedge clk) begin
        packet_valid<=0; packet_error<=0;
        if(!resetn || !reply_active || rx_error) begin
            parse_state<=0; payload_index<=0; checksum<=0;
            packet_cmd<=0; packet_length<=0;
        end else if(rx_valid) begin
            case(parse_state)
                0: if(rx_data==8'h55) begin checksum<=8'h55; parse_state<=1; end
                1: if(rx_data==8'haa) begin checksum<=checksum+rx_data; parse_state<=2; end
                   else if(rx_data==8'h55) checksum<=8'h55;
                   else parse_state<=0;
                2: begin
                    checksum<=checksum+rx_data;
                    if(rx_data==8'h11) parse_state<=3;
                    else begin packet_error<=1; parse_state<=0; end
                end
                3: begin
                    packet_length<=rx_data; checksum<=checksum+rx_data; payload_index<=0;
                    if(rx_data<=10) parse_state<=4;
                    else begin packet_error<=1; parse_state<=0; end
                end
                4: begin
                    packet_cmd<=rx_data; checksum<=checksum+rx_data;
                    parse_state<=packet_length==0 ? 6 : 5;
                end
                5: begin
                    payload[payload_index]<=rx_data; checksum<=checksum+rx_data;
                    if(payload_index==packet_length-1) parse_state<=6;
                    else payload_index<=payload_index+1;
                end
                6: begin
                    parse_state<=0;
                    if(rx_data==checksum) packet_valid<=1; else packet_error<=1;
                end
                default: parse_state<=0;
            endcase
        end
    end

    wire [15:0] info_count={payload[1],payload[0]};
    wire [15:0] info_learned={payload[3],payload[2]};
    wire [15:0] info_frame={payload[5],payload[4]};
    wire [15:0] block_x={payload[1],payload[0]};
    wire [15:0] block_y={payload[3],payload[2]};
    wire [15:0] block_width={payload[5],payload[4]};
    wire [15:0] block_height={payload[7],payload[6]};
    wire [15:0] block_id={payload[9],payload[8]};
    // Several target-ID boxes (Object Recognition can report more than one):
    // keep the largest (width+height), i.e. the closest; ties keep the first.
    wire take_block=block_id==TARGET_ID && (!found_target ||
        {1'b0,block_width}+block_height > {1'b0,candidate_w}+candidate_h);
    reg info_seen,found_target,found_other,have_last_frame,duplicate_frame;
    reg [15:0] blocks_left,response_frame,last_frame,learned_ids,candidate_x,candidate_y,candidate_w,candidate_h;

    task fail_response;
        begin
            sample_strobe<=1; target_valid<=0; comm_error<=1; other_seen<=0; x<=0; y<=0; w<=0; h<=0;
            timer<=0; state<=PAUSE; phase<=0; link_ready<=0;
            // A restarted camera can restart its frame counter too.
            have_last_frame<=0;
        end
    endtask

    task finish_response;
        input valid_target,other;
        input [15:0] new_x,new_y,new_w,new_h,new_frame;
        input repeated;
        begin
            timer<=0; state<=PAUSE;
            if(!repeated) begin
                sample_strobe<=1; target_valid<=valid_target; comm_error<=0;
                other_seen<=!valid_target && other;
                x<=valid_target ? new_x : 16'd0; y<=valid_target ? new_y : 16'd0;
                w<=valid_target ? new_w : 16'd0; h<=valid_target ? new_h : 16'd0;
                frame_number<=new_frame; last_frame<=new_frame; have_last_frame<=1;
            end
        end
    endtask

    always @(posedge clk) begin
        tx_start<=0; sample_strobe<=0;
        if(!resetn) begin
            state<=BOOT; phase<=0; timer<=0; tx_index<=0; tx_sum<=0; tx_data<=0;
            target_valid<=0; comm_error<=0; other_seen<=0; found_other<=0; x<=0; y<=0; w<=0; h<=0; link_ready<=0; frame_number<=0;
            info_seen<=0; found_target<=0; blocks_left<=0; response_frame<=0;
            have_last_frame<=0; duplicate_frame<=0; last_frame<=0; learned_ids<=0;
            candidate_x<=0; candidate_y<=0; candidate_w<=0; candidate_h<=0;
        end else case(state)
            BOOT: if(timer>=BOOT_CYCLES-1) begin timer<=0; state<=BEGIN_REQUEST; end
                  else timer<=timer+1;
            BEGIN_REQUEST: if(can_request) begin
                tx_index<=0; tx_sum<=0; info_seen<=0; found_target<=0; found_other<=0;
                duplicate_frame<=0; blocks_left<=0; state<=SEND;
            end
            SEND: if(!tx_busy && !tx_start) begin
                tx_data<=next_tx_byte; tx_start<=1; tx_sum<=tx_sum+next_tx_byte;
                if(tx_index==5+request_length) state<=DRAIN;
                else tx_index<=tx_index+1;
            end
            DRAIN: if(!tx_busy && !tx_start) begin timer<=0; state<=WAIT_REPLY; end
            WAIT_REPLY: begin
                timer<=timer+1;
                if(packet_error || rx_error || timer>=TIMEOUT_CYCLES-1) fail_response;
                else if(packet_valid) begin
                    if(phase!=2) begin
                        if(packet_cmd==8'h2e && packet_length==0) begin
                            phase<=phase+1; state<=BEGIN_REQUEST; timer<=0;
                            if(phase==1) link_ready<=1;
                        end else fail_response;
                    end else if(!info_seen) begin
                        if(packet_cmd!=8'h29 || packet_length!=10 || info_count>MAX_BLOCKS)
                            fail_response;
                        else begin
                            response_frame<=info_frame; learned_ids<=info_learned;
                            duplicate_frame<=have_last_frame && last_frame==info_frame;
                            if(info_count==0)
                                finish_response(0,0,0,0,0,0,info_frame,have_last_frame && last_frame==info_frame);
                            else begin info_seen<=1; blocks_left<=info_count; end
                        end
                    end else begin
                        if(packet_cmd!=8'h2a || packet_length!=10 || block_x>=IMAGE_WIDTH ||
                           block_y>=IMAGE_HEIGHT || block_width==0 || block_height==0 ||
                           block_width>IMAGE_WIDTH || block_height>IMAGE_HEIGHT ||
                           (block_id==TARGET_ID && learned_ids==0))
                            fail_response;
                        else begin
                            if(block_id==OTHER_ID) found_other<=1;
                            if(block_id==TARGET_ID) found_target<=1;
                            if(take_block) begin
                                candidate_x<=block_x; candidate_y<=block_y;
                                candidate_w<=block_width; candidate_h<=block_height;
                            end
                            if(blocks_left==1)
                                finish_response(found_target || block_id==TARGET_ID,
                                    found_other || block_id==OTHER_ID,
                                    take_block ? block_x : candidate_x,
                                    take_block ? block_y : candidate_y,
                                    take_block ? block_width : candidate_w,
                                    take_block ? block_height : candidate_h,
                                    response_frame,duplicate_frame);
                            else blocks_left<=blocks_left-1;
                        end
                    end
                end
            end
            PAUSE: if(timer>=POLL_CYCLES-1) begin
                if(can_request) begin timer<=0; state<=BEGIN_REQUEST; end
            end else timer<=timer+1;
            default: begin state<=BOOT; phase<=0; timer<=0; link_ready<=0; end
        endcase
    end
endmodule
