`timescale 1ns / 1ps
// iverilog -g2012 -o sim.out tb_TOP_AXI.v TOP.v AXI_slave.v IR.v CONTROL.v \
//           W_I_RF.v OUT_RF.v FPU.v ACC.v ACC_adder.v ACC_R.v && vvp sim.out

// AXI 16-bit 패킷: [15:13]=cmd [12:5]=data [4:1]=addr [0]=mode
// E4M3(mode=0): 1.0=0x38  9.0=0x51  -1.0=0xB8  81.0=0x6A
// E5M2(mode=1): 1.0=0x3C  9.0=0x48

module tb_TOP_AXI;

reg        i_clk, i_rstn;
reg  [3:0]  s_axi_awaddr;  reg         s_axi_awvalid; wire        s_axi_awready;
reg  [31:0] s_axi_wdata;   reg  [3:0]  s_axi_wstrb;
reg         s_axi_wvalid;  wire        s_axi_wready;
wire [1:0]  s_axi_bresp;   wire        s_axi_bvalid;  reg         s_axi_bready;
reg  [3:0]  s_axi_araddr;  reg         s_axi_arvalid; wire        s_axi_arready;
wire [31:0] s_axi_rdata;   wire [1:0]  s_axi_rresp;
wire        s_axi_rvalid;  reg         s_axi_rready;
wire        o_cmd_done;

TOP dut (
    .i_clk(i_clk), .i_rstn(i_rstn),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(s_axi_awready),
    .s_axi_wdata(s_axi_wdata),   .s_axi_wstrb(s_axi_wstrb),
    .s_axi_wvalid(s_axi_wvalid), .s_axi_wready(s_axi_wready),
    .s_axi_bresp(s_axi_bresp),   .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid),.s_axi_arready(s_axi_arready),
    .s_axi_rdata(s_axi_rdata),   .s_axi_rresp(s_axi_rresp),
    .s_axi_rvalid(s_axi_rvalid), .s_axi_rready(s_axi_rready),
    .o_cmd_done(o_cmd_done)
);

initial i_clk = 0;
always #5 i_clk = ~i_clk;

// ================================================================
// AXI write: 16-bit 패킷 → addr 0x0
// bready=0으로 유지 → bvalid가 1사이클만 뜨지 않고 ack 전까지 유지됨
// ================================================================
task axi_send_cmd;
    input [15:0] pkt;
    begin
        @(posedge i_clk); #1;
        s_axi_awaddr  = 4'h0;
        s_axi_awvalid = 1'b1;
        s_axi_wdata   = {16'h0000, pkt};
        s_axi_wstrb   = 4'hF;
        s_axi_wvalid  = 1'b1;
        s_axi_bready  = 1'b0;

        // AWREADY polling (NBA 업데이트 후 값을 다음 사이클에 확인)
        @(posedge i_clk);
        while (!s_axi_awready) @(posedge i_clk);
        #1;
        s_axi_awvalid = 1'b0;
        s_axi_wvalid  = 1'b0;

        // BVALID 대기 (bready=0 이므로 bvalid가 high 유지)
        wait(s_axi_bvalid);
        #1;
        s_axi_bready = 1'b1;
        @(posedge i_clk); #1;
        s_axi_bready = 1'b0;
        @(posedge i_clk); #1;
    end
endtask

// ================================================================
// AXI read: addr 0x4 → 8-bit 결과
// rready=0 → rvalid가 ack 전까지 유지됨
// ================================================================
task axi_read_result;
    output [7:0] data;
    reg    [31:0] rdata_r;
    begin
        @(posedge i_clk); #1;
        s_axi_araddr  = 4'h4;
        s_axi_arvalid = 1'b1;
        s_axi_rready  = 1'b0;

        @(posedge i_clk);
        while (!s_axi_arready) @(posedge i_clk);
        #1;
        s_axi_arvalid = 1'b0;

        // rvalid는 arready와 같은 사이클에 등록됨 → 이미 high
        wait(s_axi_rvalid);
        rdata_r = s_axi_rdata;
        #1;
        s_axi_rready = 1'b1;
        @(posedge i_clk); #1;
        s_axi_rready = 1'b0;
        @(posedge i_clk); #1;

        data = rdata_r[7:0];
    end
endtask

// ================================================================
// 커맨드 헬퍼
// ================================================================
task send_load_w; input [7:0] d; input [3:0] a; input m;
    begin axi_send_cmd({3'b000, d, a, m}); end
endtask

task send_load_i; input [7:0] d; input [3:0] a; input m;
    begin axi_send_cmd({3'b001, d, a, m}); end
endtask

task send_layer_adv;
    begin axi_send_cmd({3'b010, 8'h00, 4'h0, 1'b0}); end
endtask

task send_acc;
    begin axi_send_cmd({3'b011, 8'h00, 4'h0, 1'b0}); end
endtask

task send_read_result; input m;
    begin axi_send_cmd({3'b100, 8'h00, 4'h0, m}); end
endtask

// 명령 완료 대기: 몇 사이클 후 o_cmd_done=1 확인
task wait_done;
    begin
        repeat(4) @(posedge i_clk);
        if (!o_cmd_done) wait(o_cmd_done);
        @(posedge i_clk); #1;
    end
endtask

task do_reset;
    begin
        s_axi_awvalid=0; s_axi_wvalid=0; s_axi_bready=0;
        s_axi_arvalid=0; s_axi_rready=0;
        s_axi_awaddr=0; s_axi_wdata=0; s_axi_wstrb=0; s_axi_araddr=0;
        i_rstn=0; repeat(4) @(posedge i_clk);
        i_rstn=1; repeat(2) @(posedge i_clk);
    end
endtask

integer i;
reg [7:0] result;
integer pass_cnt, fail_cnt;

initial begin
    $dumpfile("tb_TOP_AXI.vcd");
    $dumpvars(0, tb_TOP_AXI);
    pass_cnt=0; fail_cnt=0;

    // ============================================================
    // TEST 1: W=X=[1.0×9], E4M3 → 9*(1.0*1.0)=9.0
    // ============================================================
    $display("\n=== TEST 1: 9*(1.0*1.0) = 9.0 (E4M3) ===");
    do_reset();
    for (i=0;i<9;i=i+1) send_load_w(8'h38, i[3:0], 1'b0);
    for (i=0;i<9;i=i+1) send_load_i(8'h38, i[3:0], 1'b0);
    send_acc();     wait_done();
    send_read_result(1'b0); wait_done();
    axi_read_result(result);
    $display("  Result=0x%02h  Expect=0x51 (9.0)", result);
    if (result===8'h51) begin $display("  PASS"); pass_cnt=pass_cnt+1; end
    else                begin $display("  FAIL"); fail_cnt=fail_cnt+1; end

    // ============================================================
    // TEST 2: E5M2 모드 → 9*(1.0*1.0)=9.0
    // ============================================================
    $display("\n=== TEST 2: 9*(1.0*1.0) = 9.0 (E5M2) ===");
    do_reset();
    for (i=0;i<9;i=i+1) send_load_w(8'h3C, i[3:0], 1'b1);
    for (i=0;i<9;i=i+1) send_load_i(8'h3C, i[3:0], 1'b1);
    send_acc();     wait_done();
    send_read_result(1'b1); wait_done();
    axi_read_result(result);
    $display("  Result=0x%02h  Expect=0x48 (9.0)", result);
    if (result===8'h48) begin $display("  PASS"); pass_cnt=pass_cnt+1; end
    else                begin $display("  FAIL"); fail_cnt=fail_cnt+1; end

    // ============================================================
    // TEST 3: X=0 → result=0
    // ============================================================
    $display("\n=== TEST 3: X=[0×9] → 0.0 ===");
    do_reset();
    for (i=0;i<9;i=i+1) send_load_w(8'h38, i[3:0], 1'b0);
    for (i=0;i<9;i=i+1) send_load_i(8'h00, i[3:0], 1'b0);
    send_acc();     wait_done();
    send_read_result(1'b0); wait_done();
    axi_read_result(result);
    $display("  Result=0x%02h  Expect=0x00 (0.0)", result);
    if (result===8'h00) begin $display("  PASS"); pass_cnt=pass_cnt+1; end
    else                begin $display("  FAIL"); fail_cnt=fail_cnt+1; end

    // ============================================================
    // TEST 4: 부호 혼합 W=[+1,-1,+1,-1,...×9], X=[1×9] → 1.0
    // idx 0,2,4,6,8=1.0(0x38)  idx 1,3,5,7=-1.0(0xB8)
    // 5*(+1) + 4*(-1) = 1.0
    // ============================================================
    $display("\n=== TEST 4: W=alternating ±1, X=[1×9] → 1.0 ===");
    do_reset();
    send_load_w(8'h38, 4'd0, 1'b0); send_load_w(8'hB8, 4'd1, 1'b0);
    send_load_w(8'h38, 4'd2, 1'b0); send_load_w(8'hB8, 4'd3, 1'b0);
    send_load_w(8'h38, 4'd4, 1'b0); send_load_w(8'hB8, 4'd5, 1'b0);
    send_load_w(8'h38, 4'd6, 1'b0); send_load_w(8'hB8, 4'd7, 1'b0);
    send_load_w(8'h38, 4'd8, 1'b0);
    for (i=0;i<9;i=i+1) send_load_i(8'h38, i[3:0], 1'b0);
    send_acc();     wait_done();
    send_read_result(1'b0); wait_done();
    axi_read_result(result);
    $display("  Result=0x%02h  Expect=0x38 (1.0)", result);
    if (result===8'h38) begin $display("  PASS"); pass_cnt=pass_cnt+1; end
    else                begin $display("  FAIL"); fail_cnt=fail_cnt+1; end

    // ============================================================
    // TEST 5: 2-layer MLP
    // Layer1: W=X=[1×9] → OUT_RF 9칸=9.0 (ACC 9회로 채움)
    // CMD_LAYER_ADV → input RF = 9.0×9
    // Layer2: W=[1×9], X=[9.0×9] → 9*(1*9)=81.0
    // E4M3 81.0 = 0x6A
    // ============================================================
    $display("\n=== TEST 5: 2-layer MLP → 81.0 ===");
    do_reset();

    // Layer1 weight/input 로드
    for (i=0;i<9;i=i+1) send_load_w(8'h38, i[3:0], 1'b0);
    for (i=0;i<9;i=i+1) send_load_i(8'h38, i[3:0], 1'b0);

    // ACC 9회 → OUT_RF[0..8] = 9.0
    for (i=0;i<9;i=i+1) begin
        send_acc(); wait_done();
    end

    // 레이어 전진: OUT_RF(9.0×9) → input RF
    send_layer_adv(); wait_done();

    // Layer2: weight 재로드 (동일 1.0)
    for (i=0;i<9;i=i+1) send_load_w(8'h38, i[3:0], 1'b0);

    send_acc();     wait_done();
    send_read_result(1'b0); wait_done();
    axi_read_result(result);
    $display("  Result=0x%02h  Expect=0x6A (81.0)", result);
    if (result===8'h6A) begin $display("  PASS"); pass_cnt=pass_cnt+1; end
    else                begin $display("  FAIL"); fail_cnt=fail_cnt+1; end

    // ============================================================
    repeat(10) @(posedge i_clk);
    $display("\n======================================");
    $display("  TOTAL: %0d PASS / %0d FAIL", pass_cnt, fail_cnt);
    $display("======================================\n");
    $finish;
end

initial begin #1_000_000; $display("TIMEOUT"); $finish; end

endmodule
