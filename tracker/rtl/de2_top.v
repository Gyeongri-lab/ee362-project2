// Original DE2 / EP2C35F672C6 only. GPIO names are logical signals, not header pin numbers.
`include "config.vh"
module de2_top(
    input CLOCK_50, input [0:0] KEY, input [3:0] SW,
    input HUSKY_RX, output HUSKY_TX, output PAN_PWM, output TILT_PWM,
    output DIAG_TX,
    output [8:0] LEDR, output [2:0] LEDG
);
    reg [1:0] reset_pipe=0;
    always @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) reset_pipe<=0; else reset_pipe<={reset_pipe[0],1'b1};
    end
    wire resetn=reset_pipe[1];
    reg [3:0] sw_meta,sw_sync;
    always @(posedge CLOCK_50) begin
        if (!resetn) begin sw_meta<=0; sw_sync<=0; end
        else begin sw_meta<=SW; sw_sync<=sw_meta; end
    end
    wire target_valid,comm_error,link_ready,mismatch,vote_error;
    wire [2:0] cpu_traps,done_mask;
    wire [31:0] sequence;
    wire [15:0] pan_us,tilt_us;
    wire [1:0] alert_level;
    wire round_finished,round_ok;
    wire [511:0] diagnostic_data;
    wire diagnostic_busy,diagnostic_overflow;
    tracker_system u_system(
        .clk(CLOCK_50),.resetn(resetn),.uart_rx_pin(HUSKY_RX),.uart_tx_pin(HUSKY_TX),
        .mode_tmr(sw_sync[0]),.inject_fault(sw_sync[1]),.pwm_enable(sw_sync[2]),.judge_off(sw_sync[3]),.alert_level(alert_level),
        .pan_pwm(PAN_PWM),.tilt_pwm(TILT_PWM),.pan_us(pan_us),.tilt_us(tilt_us),
        .target_valid(target_valid),.comm_error(comm_error),.link_ready(link_ready),
        .mismatch(mismatch),.vote_error(vote_error),.cpu_traps(cpu_traps),.done_mask(done_mask),
        .round_finished(round_finished),.round_ok(round_ok),.sequence(sequence),
        .diagnostic_data(diagnostic_data)
    );
    diagnostic_uart #(.CLOCK_HZ(`CFG_CLOCK_HZ),.BAUD(`CFG_DIAGNOSTIC_BAUD),.DATA_BYTES(64)) u_diagnostic(
        .clk(CLOCK_50),.resetn(resetn),.event_strobe(round_finished),.event_data(diagnostic_data),
        .tx(DIAG_TX),.busy(diagnostic_busy),.overflow(diagnostic_overflow)
    );
    // LEDs: target, communication error, mismatch, vote timeout, CPU trap,
    //       TMR mode, PWM enabled, completed-round heartbeat.
    reg heartbeat;
    always @(posedge CLOCK_50) begin
        if (!resetn) heartbeat<=0; else if (round_finished) heartbeat<=!heartbeat;
    end
    // LEDG0 confirmed drone (1 or 2), LEDG1 threat (2), LEDG2 judged bird (3).
    assign LEDG={alert_level==2'd3,alert_level==2'd2,alert_level==2'd1 || alert_level==2'd2};
    assign LEDR={diagnostic_overflow,heartbeat,sw_sync[2],sw_sync[0],|cpu_traps,vote_error,mismatch,comm_error,target_valid};
endmodule
