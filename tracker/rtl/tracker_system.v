`include "config.vh"
module tracker_system #(
    parameter CLOCK_HZ=`CFG_CLOCK_HZ, parameter BAUD=`CFG_UART_BAUD,
    parameter BOOT_MS=`CFG_BOOT_MS, parameter POLL_MS=`CFG_POLL_MS,
    parameter REPLY_TIMEOUT_MS=`CFG_REPLY_TIMEOUT_MS, parameter CPU_TIMEOUT_MS=`CFG_CPU_TIMEOUT_MS
)(
    input clk, input resetn, input uart_rx_pin, output uart_tx_pin,
    input mode_tmr, input inject_fault, input pwm_enable, input judge_off,
    output pan_pwm, output tilt_pwm,
    output reg [15:0] pan_us, output reg [15:0] tilt_us,
    output reg [1:0] alert_level,
    output target_valid, output comm_error, output link_ready,
    output reg mismatch, output reg vote_error,
    output [2:0] cpu_traps, output [2:0] done_mask,
    output reg round_finished, output reg round_ok,
    output reg [31:0] sequence,
    output reg [511:0] diagnostic_data
);
    wire sample_strobe;
    wire [15:0] sample_x,sample_y,sample_w,sample_h,sample_frame;
    reg busy;
    wire other_seen;
    huskylens #(
        .CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD),.BOOT_MS(BOOT_MS),.POLL_MS(POLL_MS),
        .TIMEOUT_MS(REPLY_TIMEOUT_MS),.IMAGE_WIDTH(`CFG_IMAGE_WIDTH),.IMAGE_HEIGHT(`CFG_IMAGE_HEIGHT),
        .TARGET_ID(`CFG_TARGET_ID),.ALGORITHM(`CFG_HUSKY_ALGORITHM),.OTHER_ID(`CFG_BIRD_ID)
    ) u_camera(
        .clk(clk),.resetn(resetn),.can_request(!busy),.rx(uart_rx_pin),.tx(uart_tx_pin),
        .sample_strobe(sample_strobe),.target_valid(target_valid),.comm_error(comm_error),.other_seen(other_seen),
        .x(sample_x),.y(sample_y),.w(sample_w),.h(sample_h),.link_ready(link_ready),.frame_number(sample_frame)
    );

    reg [31:0] input_flags;
    reg [15:0] input_x,input_y,input_w,input_h,input_frame,previous_pan,previous_tilt;
    reg round_tmr,round_fault,round_pwm;
    reg [31:0] deadline,cycle_tick,start_tick;
    wire [143:0] results;
    wire [95:0] result_sequences;
    genvar i;
    generate for (i=0;i<3;i=i+1) begin: lane
        cpu_lane u_lane(
            .clk(clk),.resetn(resetn),.sequence(sequence),.flags(input_flags),
            .x(input_x),.y(input_y),.w(input_w),.h(input_h),.previous_pan(previous_pan),.previous_tilt(previous_tilt),
            .result(results[i*48+:48]),.result_sequence(result_sequences[i*32+:32]),.trap(cpu_traps[i])
        );
        assign done_mask[i]=busy && result_sequences[i*32+:32]==sequence && sequence!=0;
    end endgenerate

    // The injected bit is downstream of CPU 0's result, not an internal CPU fault.
    // Each result is {alert, tilt, pan}, 16 bits each.
    wire [47:0] r0=results[47:0] ^ (round_fault ? 48'h40 : 48'h0);
    wire [47:0] r1=results[95:48],r2=results[143:96];
    wire eq01=done_mask[0] && done_mask[1] && r0==r1;
    wire eq02=done_mask[0] && done_mask[2] && r0==r2;
    wire eq12=done_mask[1] && done_mask[2] && r1==r2;
    wire pair_ready=eq01 || eq02 || eq12;
    wire [47:0] majority=(eq01 || eq02) ? r0 : r1;
    wire output_ready=round_tmr ? pair_ready : done_mask[0];
    wire [47:0] selected=round_tmr ? majority : r0;
    wire current_mismatch=(done_mask[0] && done_mask[1] && r0!=r1) ||
                          (done_mask[0] && done_mask[2] && r0!=r2) ||
                          (done_mask[1] && done_mask[2] && r1!=r2);
    function [15:0] clamp;
        input [15:0] value;
        begin
            if (value<`CFG_SERVO_MIN_US) clamp=`CFG_SERVO_MIN_US;
            else if (value>`CFG_SERVO_MAX_US) clamp=`CFG_SERVO_MAX_US;
            else clamp=value;
        end
    endfunction

    wire [15:0] selected_pan=clamp(selected[15:0]);
    wire [15:0] selected_tilt=clamp(selected[31:16]);
    wire valid_input=input_flags[1:0]==2'b01;
    wire [1:0] selected_alert=selected[33:32];

    // Store the complete transaction at the decision edge, before a late CPU
    // can update its result or the next camera response can replace the input.
    // Byte layout is documented in README and tools/capture_log.py (little endian).
    task capture_diagnostic;
        input success;
        begin
            diagnostic_data<=0;
            diagnostic_data[0+:32]<=sequence;
            diagnostic_data[32+:16]<=input_frame;
            diagnostic_data[48+:8]<={round_pwm,success,!success,
                (mismatch || current_mismatch),round_fault,round_tmr,input_flags[1:0]};
            diagnostic_data[56+:8]<={2'b0,cpu_traps,done_mask};
            diagnostic_data[64+:16]<=input_x;
            diagnostic_data[80+:16]<=input_y;
            diagnostic_data[96+:16]<=previous_pan;
            diagnostic_data[112+:16]<=previous_tilt;
            diagnostic_data[128+:32]<=results[31:0];
            diagnostic_data[160+:32]<=r0[31:0];
            diagnostic_data[192+:32]<=r1[31:0];
            diagnostic_data[224+:32]<=r2[31:0];
            diagnostic_data[256+:32]<=(success && valid_input) ?
                {selected_tilt,selected_pan} : {tilt_us,pan_us};
            diagnostic_data[288+:32]<=deadline+1;
            diagnostic_data[320+:96]<=result_sequences;
            diagnostic_data[416+:32]<=start_tick;
            diagnostic_data[448+:32]<=cycle_tick;
            diagnostic_data[480+:8]<={6'b0,success ? selected_alert : alert_level};
            diagnostic_data[488+:8]<={3'b0,input_flags[4:0]};
        end
    endtask

    always @(posedge clk) begin
        round_finished<=0;
        if (!resetn) begin
            sequence<=0; busy<=0; deadline<=0; input_flags<=0; input_x<=0; input_y<=0;
            input_w<=0; input_h<=0; alert_level<=0;
            input_frame<=0; cycle_tick<=0; start_tick<=0; diagnostic_data<=0; round_pwm<=0;
            pan_us<=`CFG_SERVO_CENTER_US; tilt_us<=`CFG_SERVO_CENTER_US;
            previous_pan<=`CFG_SERVO_CENTER_US; previous_tilt<=`CFG_SERVO_CENTER_US;
            round_tmr<=1; round_fault<=0; mismatch<=0; vote_error<=0; round_ok<=0;
        end else begin
          cycle_tick<=cycle_tick+1;
          if (!busy && sample_strobe) begin
            sequence<=sequence==32'hffffffff ? 32'd1 : sequence+1;
            input_flags<={27'b0,other_seen,pwm_enable,judge_off,comm_error,target_valid};
            input_x<=sample_x; input_y<=sample_y; input_w<=sample_w; input_h<=sample_h;
            input_frame<=sample_frame; start_tick<=cycle_tick; round_pwm<=pwm_enable;
            previous_pan<=pan_us; previous_tilt<=tilt_us;
            round_tmr<=mode_tmr; round_fault<=inject_fault;
            busy<=1; deadline<=0; mismatch<=0; vote_error<=0; round_ok<=0;
          end else if (busy) begin
            deadline<=deadline+1;
            if (current_mismatch) mismatch<=1;
            if (output_ready) begin
                // Also enforce hold on lost/invalid input at the final output boundary.
                if (valid_input) begin
                    pan_us<=selected_pan; tilt_us<=selected_tilt;
                end
                // Firmware decides alert on every round, including lost target.
                alert_level<=selected_alert;
                capture_diagnostic(1);
                busy<=0; round_finished<=1; round_ok<=1;
            end else if (deadline>=CLOCK_HZ/1000*CPU_TIMEOUT_MS-1) begin
                capture_diagnostic(0);
                busy<=0; vote_error<=1; round_finished<=1; round_ok<=0;
            end
          end
        end
    end

    servo_pwm #(.CLOCK_HZ(CLOCK_HZ),.PERIOD_US(`CFG_SERVO_PERIOD_US),.CENTER_US(`CFG_SERVO_CENTER_US)) u_pwm(
        .clk(clk),.resetn(resetn),.enable(pwm_enable),.pan_us(pan_us),.tilt_us(tilt_us),
        .pan_pwm(pan_pwm),.tilt_pwm(tilt_pwm)
    );
endmodule
