// Optional, transmit-only diagnostics. A busy logger never stalls the controller.
// Wire format: A5 5A 01 length payload[0..length-1] sum8(all preceding bytes).
// Payload byte zero is event_data[7:0]. Events during a packet are dropped and
// overflow remains set until reset, so a missing diagnostic record is visible.
module diagnostic_uart #(
    parameter CLOCK_HZ = 50000000,
    parameter BAUD = 115200,
    parameter DATA_BYTES = 64
)(
    input clk, input resetn,
    input event_strobe,
    input [DATA_BYTES*8-1:0] event_data,
    output tx, output busy,
    output reg overflow
);
    localparam IDLE=0, SEND=1, DRAIN=2;
    reg [1:0] state;
    reg [DATA_BYTES*8-1:0] payload;
    reg [15:0] byte_index;
    reg [7:0] checksum, tx_data;
    reg tx_start;
    wire tx_busy;
    reg [7:0] next_byte;
    assign busy = state != IDLE;

    uart_tx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) u_tx(
        .clk(clk),.resetn(resetn),.start(tx_start),.data(tx_data),
        .tx(tx),.busy(tx_busy)
    );

    always @* begin
        case (byte_index)
            0: next_byte=8'ha5;
            1: next_byte=8'h5a;
            2: next_byte=8'h01;
            3: next_byte=DATA_BYTES;
            default: next_byte=byte_index==DATA_BYTES+4 ? checksum : payload[7:0];
        endcase
    end

    always @(posedge clk) begin
        tx_start<=0;
        if (!resetn) begin
            state<=IDLE; payload<=0; byte_index<=0; checksum<=0;
            tx_data<=0; tx_start<=0; overflow<=0;
        end else begin
            if (event_strobe && busy) overflow<=1;
            case (state)
                IDLE: if (event_strobe) begin
                    payload<=event_data; byte_index<=0; checksum<=0; state<=SEND;
                end
                SEND: if (!tx_busy && !tx_start) begin
                    tx_data<=next_byte; tx_start<=1;
                    checksum<=checksum+next_byte;
                    if (byte_index>=4 && byte_index<DATA_BYTES+4) payload<=payload>>8;
                    if (byte_index==DATA_BYTES+4) state<=DRAIN;
                    else byte_index<=byte_index+1;
                end
                DRAIN: if (!tx_busy && !tx_start) state<=IDLE;
                default: state<=IDLE;
            endcase
        end
    end
endmodule
