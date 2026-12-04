// One PicoRV32, one independent 8 KiB memory, one set of MMIO result registers.
// See firmware/main.c for the readable control algorithm.
module cpu_lane(
    input clk, input resetn,
    input [31:0] sequence, input [31:0] flags,
    input [15:0] x, input [15:0] y, input [15:0] w, input [15:0] h,
    input [15:0] previous_pan, input [15:0] previous_tilt,
    output reg [47:0] result, output reg [31:0] result_sequence,
    output trap
);
    wire mem_valid;
    reg mem_ready;
    wire [31:0] mem_addr, mem_wdata, ram_rdata;
    wire [3:0] mem_wstrb;
    reg [31:0] io_rdata;
    reg read_is_ram;
    wire [31:0] mem_rdata=read_is_ram ? ram_rdata : io_rdata;
    wire accept=resetn && mem_valid && !mem_ready;
    wire ram_select=mem_addr[31:13]==0;
    wire io_select=mem_addr[31:8]==24'h100000;
    reg [15:0] pending_pan, pending_tilt, pending_alert;

`ifdef SIMULATION
    reg [31:0] memory [0:2047];
    reg [31:0] sim_rdata;
    assign ram_rdata=sim_rdata;
    initial $readmemh("firmware/firmware.hex",memory);
    always @(posedge clk) begin
        sim_rdata<=memory[mem_addr[12:2]];
        if (accept && ram_select) begin
            if (mem_wstrb[0]) memory[mem_addr[12:2]][7:0]<=mem_wdata[7:0];
            if (mem_wstrb[1]) memory[mem_addr[12:2]][15:8]<=mem_wdata[15:8];
            if (mem_wstrb[2]) memory[mem_addr[12:2]][23:16]<=mem_wdata[23:16];
            if (mem_wstrb[3]) memory[mem_addr[12:2]][31:24]<=mem_wdata[31:24];
        end
    end
`else
    altsyncram #(
        .operation_mode("SINGLE_PORT"), .intended_device_family("Cyclone II"),
        .ram_block_type("M4K"), .width_a(32), .widthad_a(11), .numwords_a(2048),
        .width_byteena_a(4), .byte_size(8), .outdata_reg_a("UNREGISTERED"),
        .init_file("firmware/firmware.mif")
    ) u_ram(
        .clock0(clk),.clocken0(1'b1),.aclr0(1'b0),.address_a(mem_addr[12:2]),
        .data_a(mem_wdata),.wren_a(accept && ram_select && |mem_wstrb),
        .byteena_a(mem_wstrb),.rden_a(1'b1),.q_a(ram_rdata)
    );
`endif

    always @(posedge clk) begin
        if (!resetn) begin
            mem_ready<=0; io_rdata<=0; read_is_ram<=0;
            pending_pan<=0; pending_tilt<=0; pending_alert<=0; result<=0; result_sequence<=0;
        end else begin
            mem_ready<=0;
            if (accept) begin
                mem_ready<=1; read_is_ram<=ram_select;
                io_rdata<=32'h00100073; // EBREAK if code fetch leaves RAM/MMIO.
                if (io_select) begin
                    case (mem_addr[7:0])
                        8'h00: io_rdata<=sequence;
                        8'h04: io_rdata<=flags;
                        8'h08: io_rdata<={16'b0,x};
                        8'h0c: io_rdata<={16'b0,y};
                        8'h10: io_rdata<={16'b0,previous_pan};
                        8'h14: io_rdata<={16'b0,previous_tilt};
                        8'h28: io_rdata<={16'b0,w};
                        8'h2c: io_rdata<={16'b0,h};
                        default: io_rdata<=0;
                    endcase
                    if (mem_wstrb==4'b1111) case (mem_addr[7:0])
                        8'h18: pending_pan<=mem_wdata[15:0];
                        8'h1c: pending_tilt<=mem_wdata[15:0];
                        8'h24: pending_alert<=mem_wdata[15:0];
                        8'h20: if (mem_wdata==sequence && sequence!=0) begin
                            result<={pending_alert,pending_tilt,pending_pan}; result_sequence<=mem_wdata;
                        end
                    endcase
                end
            end
        end
    end

    picorv32 #(
        .ENABLE_COUNTERS(0),.ENABLE_COUNTERS64(0),.ENABLE_REGS_16_31(1),
        .ENABLE_REGS_DUALPORT(1),.COMPRESSED_ISA(0),.ENABLE_MUL(0),
        .ENABLE_FAST_MUL(0),.ENABLE_DIV(0),.ENABLE_IRQ(0),.ENABLE_PCPI(0),
        .PROGADDR_RESET(0),.STACKADDR(32'h2000)
    ) u_cpu(
        .clk(clk),.resetn(resetn),.trap(trap),.mem_valid(mem_valid),.mem_ready(mem_ready),
        .mem_addr(mem_addr),.mem_wdata(mem_wdata),.mem_wstrb(mem_wstrb),.mem_rdata(mem_rdata),
        .pcpi_wr(1'b0),.pcpi_rd(32'b0),.pcpi_wait(1'b0),.pcpi_ready(1'b0),.irq(32'b0)
    );
endmodule
