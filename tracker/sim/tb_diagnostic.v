`timescale 1ns/1ps
module tb_diagnostic;
    localparam CLOCK_HZ=1000000, BAUD=100000, DATA_BYTES=64;
    localparam PACKET_BYTES=DATA_BYTES+5;
    reg clk=0;
    always #5 clk=~clk;
    reg resetn=0, event_strobe=0;
    reg [511:0] event_data=0;
    wire tx,busy,overflow;
    diagnostic_uart #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD),.DATA_BYTES(DATA_BYTES)) dut(
        .clk(clk),.resetn(resetn),.event_strobe(event_strobe),.event_data(event_data),
        .tx(tx),.busy(busy),.overflow(overflow)
    );
    wire [7:0] received_byte;
    wire received_valid,framing_error;
    uart_rx #(.CLOCK_HZ(CLOCK_HZ),.BAUD(BAUD)) receiver(
        .clk(clk),.resetn(resetn),.rx(tx),.data(received_byte),
        .valid(received_valid),.framing_error(framing_error)
    );
    reg [7:0] expected[0:2*PACKET_BYTES-1];
    integer expected_count=0, received_count=0, capture_file;
    reg check_enabled=1;
    reg [511:0] first_payload,second_payload;
    integer i;

    task expect_packet;
        input [511:0] data;
        integer j;
        reg [7:0] sum;
        begin
            expected[expected_count]=8'ha5;
            expected[expected_count+1]=8'h5a;
            expected[expected_count+2]=1;
            expected[expected_count+3]=DATA_BYTES;
            sum=8'ha5+8'h5a+1+DATA_BYTES;
            for(j=0;j<DATA_BYTES;j=j+1) begin
                expected[expected_count+4+j]=data[j*8+:8];
                sum=sum+data[j*8+:8];
            end
            expected[expected_count+PACKET_BYTES-1]=sum;
            expected_count=expected_count+PACKET_BYTES;
        end
    endtask

    task send_event;
        input [511:0] data;
        begin
            @(negedge clk); event_data=data; event_strobe=1;
            @(negedge clk); event_strobe=0;
        end
    endtask

    always @(posedge clk) begin
        if (resetn && check_enabled && framing_error) begin
            $display("FAIL diagnostic UART framing error"); $finish(1);
        end
        if (resetn && check_enabled && received_valid) begin
            if (received_count>=expected_count || received_byte!==expected[received_count]) begin
                $display("FAIL diagnostic byte %0d received %02x expected %02x",
                         received_count,received_byte,expected[received_count]);
                $finish(1);
            end
            $fwrite(capture_file,"%c",received_byte);
            received_count=received_count+1;
        end
    end

    initial begin
        capture_file=$fopen("build/diagnostic_capture.bin","wb");
        if(!capture_file) begin $display("FAIL cannot open diagnostic capture"); $finish(1); end
        first_payload=0;
        first_payload[31:0]=1;
        first_payload[47:32]=100;
        first_payload[55:48]=8'h5d;
        first_payload[63:56]=7;
        first_payload[79:64]=230;
        first_payload[95:80]=120;
        first_payload[111:96]=1500;
        first_payload[127:112]=1500;
        first_payload[159:128]={16'd1500,16'd1510};
        first_payload[191:160]={16'd1500,16'd1446};
        first_payload[223:192]={16'd1500,16'd1510};
        first_payload[255:224]={16'd1500,16'd1510};
        first_payload[287:256]={16'd1500,16'd1510};
        first_payload[319:288]=100;
        first_payload[351:320]=1;
        first_payload[383:352]=1;
        first_payload[415:384]=1;
        first_payload[447:416]=1000;
        first_payload[479:448]=1100;
        second_payload=first_payload;
        second_payload[31:0]=3; // A sequence gap must remain visible to the host.
        second_payload[47:32]=102;
        second_payload[63:56]=3; // Third CPU is late, so its raw value is not valid.
        second_payload[351:320]=3;
        second_payload[383:352]=3;
        expect_packet(first_payload);
        expect_packet(second_payload);
        repeat(8) @(negedge clk);
        resetn=1;
        send_event(first_payload);
        @(negedge clk); event_data=~first_payload; // Must not change the snapshot.
        repeat(20) @(negedge clk);
        send_event(512'hdeadbeef); // Busy input must not replace or append data.
        repeat(2) @(negedge clk);
        if(!busy || !overflow) begin $display("FAIL diagnostic overflow indication"); $finish(1); end
        wait(received_count==PACKET_BYTES);
        wait(!busy);
        send_event(second_payload);
        @(negedge clk); event_data=0;
        wait(received_count==2*PACKET_BYTES);
        wait(!busy);
        if(!overflow) begin $display("FAIL overflow was not sticky"); $finish(1); end
        $fclose(capture_file);
        check_enabled=0;
        send_event(first_payload);
        repeat(150) @(negedge clk);
        resetn=0;
        repeat(5) @(negedge clk);
        if(tx!==1 || busy!==0 || overflow!==0) begin
            $display("FAIL reset must clear a partial packet and overflow"); $finish(1);
        end
        resetn=1;
        repeat(500) @(negedge clk);
        if(tx!==1 || busy!==0) begin $display("FAIL phantom event after reset"); $finish(1); end
        $display("PASS diagnostic UART: snapshot, checksum, busy drop, sticky overflow, reset; %0d bytes captured",received_count);
        $finish;
    end
    initial begin
        #10000000;
        $display("FAIL diagnostic UART simulation timed out"); $finish(1);
    end
endmodule
