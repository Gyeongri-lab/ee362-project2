// T0 합성 시험용 최소 SoC: PicoRV32 + 4KB 내장 RAM + LED 출력 레지스터
// 목적: DE2(EP2C35)에서 코어 1개의 LE, 메모리, fmax를 재는 것. 기능 검증용이 아님.
// 메모리 맵 (임시): 0x0000_0000~0x0000_0FFF RAM 4KB, 0x1000_0000 LED 레지스터 (쓰기 전용)
// shortcut: RAM 초기값(.mif) 없음, 프로그램 적재는 T1에서 추가.
module t0_soc (
    input  wire       clk,      // 보드 클럭 (DE2 50 MHz 가정, 핀 배치는 T1에서)
    input  wire       resetn,   // 낮으면 리셋
    output reg  [7:0] led,      // LED 레지스터 하위 8비트
    output wire       trap      // 코어 트랩(예외) 표시
);
    wire        mem_valid, mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr, mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    picorv32 #(
        .ENABLE_COUNTERS(0),     // rdcycle 등 불필요, 면적 절약
        .ENABLE_COUNTERS64(0),
        .CATCH_MISALIGN(1),
        .CATCH_ILLINSN(1)
    ) cpu (
        .clk(clk), .resetn(resetn), .trap(trap),
        .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),
        .pcpi_wr(1'b0), .pcpi_rd(32'b0), .pcpi_wait(1'b0), .pcpi_ready(1'b0),
        .irq(32'b0)
    );

    // 바이트 단위 쓰기를 위해 바이트 배열 4개로 나눔 (Quartus가 M4K로 추론)
    reg [7:0] ram0 [0:1023];
    reg [7:0] ram1 [0:1023];
    reg [7:0] ram2 [0:1023];
    reg [7:0] ram3 [0:1023];
    wire       sel_ram = (mem_addr[31:12] == 20'h00000);
    wire       sel_led = (mem_addr == 32'h1000_0000);
    wire [9:0] widx    = mem_addr[11:2];

    always @(posedge clk) begin
        mem_ready <= 1'b0;
        if (!resetn) begin
            led <= 8'h00;
        end else if (mem_valid && !mem_ready) begin
            mem_ready <= 1'b1;  // 1사이클 응답
            if (sel_ram) begin
                if (mem_wstrb[0]) ram0[widx] <= mem_wdata[7:0];
                if (mem_wstrb[1]) ram1[widx] <= mem_wdata[15:8];
                if (mem_wstrb[2]) ram2[widx] <= mem_wdata[23:16];
                if (mem_wstrb[3]) ram3[widx] <= mem_wdata[31:24];
            end
            if (sel_led && mem_wstrb[0]) led <= mem_wdata[7:0];
        end
    end

    always @(posedge clk)
        mem_rdata <= {ram3[widx], ram2[widx], ram1[widx], ram0[widx]};
endmodule
