// Plain 8N1 UART. One byte at a time; no FIFO.
module uart_tx #(parameter CLOCK_HZ = 50000000, parameter BAUD = 115200)(
    input clk, input resetn, input start, input [7:0] data,
    output reg tx, output reg busy
);
    localparam DIV = (CLOCK_HZ + BAUD/2) / BAUD;
    reg [31:0] timer;
    reg [3:0] bit_index;
    reg [9:0] bits;
    always @(posedge clk) begin
        if (!resetn) begin
            tx <= 1; busy <= 0; timer <= 0; bit_index <= 0; bits <= 10'h3ff;
        end else if (!busy) begin
            tx <= 1;
            if (start) begin
                bits <= {1'b1, data, 1'b0};
                tx <= 0; busy <= 1; timer <= DIV-1; bit_index <= 0;
            end
        end else if (timer != 0) timer <= timer - 1;
        else begin
            timer <= DIV-1;
            if (bit_index == 9) begin tx <= 1; busy <= 0; end
            else begin bit_index <= bit_index + 1; bits <= {1'b1, bits[9:1]}; tx <= bits[1]; end
        end
    end
endmodule

module uart_rx #(parameter CLOCK_HZ = 50000000, parameter BAUD = 115200)(
    input clk, input resetn, input rx,
    output reg [7:0] data, output reg valid, output reg framing_error
);
    localparam DIV = (CLOCK_HZ + BAUD/2) / BAUD;
    reg rx_meta, rx_sync;
    reg [1:0] state;
    reg [31:0] timer;
    reg [2:0] bit_index;
    reg [7:0] bits;
    always @(posedge clk) begin
        if (!resetn) begin rx_meta <= 1; rx_sync <= 1; end
        else begin rx_meta <= rx; rx_sync <= rx_meta; end
    end
    always @(posedge clk) begin
        valid <= 0; framing_error <= 0;
        if (!resetn) begin
            state <= 0; timer <= 0; bit_index <= 0; bits <= 0; data <= 0;
        end else case (state)
            0: if (!rx_sync) begin state <= 1; timer <= DIV/2-1; end
            1: if (timer != 0) timer <= timer-1;
               else if (rx_sync) state <= 0;
               else begin state <= 2; timer <= DIV-1; bit_index <= 0; end
            2: if (timer != 0) timer <= timer-1;
               else begin
                   bits[bit_index] <= rx_sync; timer <= DIV-1;
                   if (bit_index == 7) state <= 3; else bit_index <= bit_index+1;
               end
            3: if (timer != 0) timer <= timer-1;
               else begin
                   state <= 0;
                   if (rx_sync) begin data <= bits; valid <= 1; end
                   else framing_error <= 1;
               end
        endcase
    end
endmodule
