`timescale 1ns/1ps
// Exercise the UART at an odd, rounded baud divisor, including start-bit
// filtering, every data bit position, framing errors and subsequent recovery.
module tb_uart;
    localparam DIV=11;
    reg clk=0;always #500 clk=~clk;
    reg resetn=0,start=0,manual_rx=1,loopback=0;
    reg [7:0] tx_data=0;
    wire tx,busy,valid,framing_error;
    wire [7:0] rx_data;
    wire rx=loopback ? tx : manual_rx;
    uart_tx #(.CLOCK_HZ(1000000),.BAUD(90000)) u_tx(
        .clk(clk),.resetn(resetn),.start(start),.data(tx_data),.tx(tx),.busy(busy));
    uart_rx #(.CLOCK_HZ(1000000),.BAUD(90000)) u_rx(
        .clk(clk),.resetn(resetn),.rx(rx),.data(rx_data),.valid(valid),.framing_error(framing_error));
    integer received=0,errors=0,checked=0;
    reg [7:0] last_data;
    always @(posedge clk) begin
        if(resetn && valid) begin received=received+1;last_data=rx_data;end
        if(resetn && framing_error) errors=errors+1;
    end

    task send_manual;
        input [7:0] data;
        input good_stop;
        integer bit_no;
        begin
            @(negedge clk);manual_rx=0;repeat(DIV) @(negedge clk);
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                manual_rx=data[bit_no];repeat(DIV) @(negedge clk);
            end
            manual_rx=good_stop;repeat(DIV) @(negedge clk);
            manual_rx=1;repeat(2*DIV) @(negedge clk);
        end
    endtask
    task check_receive;
        input [7:0] data;
        integer before_received,before_errors;
        begin
            before_received=received;before_errors=errors;
            send_manual(data,1);
            if(received!=before_received+1 || errors!=before_errors || last_data!==data)
                $fatal(1,"RX expected %h, got %h; received=%0d errors=%0d",data,last_data,received,errors);
            checked=checked+1;
        end
    endtask
    task check_transmit;
        input [7:0] data;
        integer bit_no,before_received,before_errors;
        begin
            before_received=received;before_errors=errors;
            @(negedge clk);tx_data=data;start=1;
            @(posedge busy);#1;
            if(tx!==0) $fatal(1,"TX start bit is not low");
            @(negedge clk);start=0;
            repeat(DIV/2) @(posedge clk);#1;
            if(tx!==0) $fatal(1,"TX start bit too short");
            for(bit_no=0;bit_no<8;bit_no=bit_no+1) begin
                repeat(DIV) @(posedge clk);#1;
                if(tx!==data[bit_no]) $fatal(1,"TX bit %0d of %h is wrong",bit_no,data);
            end
            repeat(DIV) @(posedge clk);#1;
            if(tx!==1) $fatal(1,"TX stop bit is not high");
            wait(!busy);repeat(2*DIV) @(posedge clk);#1;
            if(received!=before_received+1 || errors!=before_errors || last_data!==data)
                $fatal(1,"TX/RX loopback expected %h got %h",data,last_data);
            checked=checked+1;
        end
    endtask

    integer before_received,before_errors,k;
    initial begin
        repeat(5) @(negedge clk);resetn=1;repeat(2*DIV) @(negedge clk);
        // A glitch shorter than half a bit must not become a start bit.
        manual_rx=0;repeat(2) @(negedge clk);manual_rx=1;
        repeat(12*DIV) @(negedge clk);
        if(received || errors) $fatal(1,"Short start-bit glitch was accepted");
        check_receive(8'h00);check_receive(8'hff);check_receive(8'h55);check_receive(8'haa);
        for(k=0;k<8;k=k+1) check_receive(8'h01<<k);

        before_received=received;before_errors=errors;
        send_manual(8'h53,0);
        if(received!=before_received || errors!=before_errors+1)
            $fatal(1,"Bad stop bit did not produce exactly one framing error");
        check_receive(8'hc6);
        $display("PASS UART: false-start filtering, RX data bits, framing error and recovery");

        loopback=1;repeat(2*DIV) @(negedge clk);
        check_transmit(8'h00);check_transmit(8'hff);check_transmit(8'h55);check_transmit(8'haa);
        for(k=0;k<8;k=k+1) check_transmit(8'h01<<k);
        if(tx!==1 || busy!==0) $fatal(1,"UART idle state is wrong");
        $display("PASS UART: %0d checked bytes; exact TX 8N1 order and odd divisor loopback",checked);
        $finish;
    end
    initial begin #100000000;$fatal(1,"UART watchdog");end
endmodule
