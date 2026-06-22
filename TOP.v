`timescale 1ns / 1ps

module TOP (
    input        i_clk,
    input        i_rstn,
    // AXI4-Lite Slave Interface
    input  [3:0]  s_axi_awaddr,
    input         s_axi_awvalid,
    output        s_axi_awready,
    input  [31:0] s_axi_wdata,
    input  [3:0]  s_axi_wstrb,
    input         s_axi_wvalid,
    output        s_axi_wready,
    output [1:0]  s_axi_bresp,
    output        s_axi_bvalid,
    input         s_axi_bready,
    input  [3:0]  s_axi_araddr,
    input         s_axi_arvalid,
    output        s_axi_arready,
    output [31:0] s_axi_rdata,
    output [1:0]  s_axi_rresp,
    output        s_axi_rvalid,
    input         s_axi_rready,
    // DEBUG
    output        o_cmd_done
);

// ===== Internal wires =====

// AXI_slave → IR
wire [15:0] axi_rx_data;
wire        axi_rx_done;

// IR
wire [2:0]  ir_cmd;
wire        ir_cmd_valid_one_pulse;
wire        ir_mode;
wire [8:0]  ir_data;
wire [3:0]  ir_addr;

// CONTROL
wire        ctrl_w_wen;
wire        ctrl_i_wen;
wire        ctrl_acc_start;
wire        ctrl_acc_r_wen;
wire        ctrl_mode;
wire        ctrl_cmd_done;
wire        ctrl_layer_adv;   // OUT_RF 카운터 리셋 + W_I_RF 일괄 복사

// W_I_RF
wire [8:0]  w_data    [8:0];
wire [8:0]  i_data_rf [8:0];

// FPU x9
wire [8:0]  fpu_prod  [8:0];

// ACC
wire [12:0] acc_result;
wire        acc_done;

// OUT_RF → W_I_RF
wire [8:0]  out_rf_data [8:0];

// ACC_R
wire [7:0]  acc_r_data;

// ===== AXI_slave =====
AXI_slave u_axi (
    .aclk           (i_clk),
    .aresetn        (i_rstn),
    .s_axi_awaddr   (s_axi_awaddr),
    .s_axi_awvalid  (s_axi_awvalid),
    .s_axi_awready  (s_axi_awready),
    .s_axi_wdata    (s_axi_wdata),
    .s_axi_wstrb    (s_axi_wstrb),
    .s_axi_wvalid   (s_axi_wvalid),
    .s_axi_wready   (s_axi_wready),
    .s_axi_bresp    (s_axi_bresp),
    .s_axi_bvalid   (s_axi_bvalid),
    .s_axi_bready   (s_axi_bready),
    .s_axi_araddr   (s_axi_araddr),
    .s_axi_arvalid  (s_axi_arvalid),
    .s_axi_arready  (s_axi_arready),
    .s_axi_rdata    (s_axi_rdata),
    .s_axi_rresp    (s_axi_rresp),
    .s_axi_rvalid   (s_axi_rvalid),
    .s_axi_rready   (s_axi_rready),
    .o_rx_data      (axi_rx_data),
    .o_rx_done      (axi_rx_done),
    .i_result       (acc_r_data)
);

// ===== IR =====
IR u_ir (
    .i_rx_data             (axi_rx_data),
    .i_rx_done             (axi_rx_done),
    .o_cmd                 (ir_cmd),
    .o_cmd_valid_one_pulse (ir_cmd_valid_one_pulse),
    .o_mode                (ir_mode),
    .o_data                (ir_data),
    .o_addr                (ir_addr)
);

// ===== CONTROL =====
CONTROL u_ctrl (
    .i_clk                 (i_clk),
    .i_rstn                (i_rstn),
    .i_cmd                 (ir_cmd),
    .i_cmd_valid_one_pulse (ir_cmd_valid_one_pulse),
    .i_mode                (ir_mode),
    .o_w_wen               (ctrl_w_wen),
    .o_i_wen               (ctrl_i_wen),
    .o_acc_start           (ctrl_acc_start),
    .i_acc_done            (acc_done),
    .o_acc_r_wen           (ctrl_acc_r_wen),
    .o_mode                (ctrl_mode),
    .o_layer_adv           (ctrl_layer_adv),
    .o_cmd_done            (ctrl_cmd_done)
);

assign o_cmd_done = ctrl_cmd_done;

// ===== W_I_RF =====
W_I_RF u_w_i_rf (
    .i_clk          (i_clk),
    .i_rstn         (i_rstn),
    .i_w_wen        (ctrl_w_wen),
    .i_i_wen        (ctrl_i_wen),
    .i_addr         (ir_addr),
    .i_data         (ir_data),
    .i_out_rf_load  (ctrl_layer_adv),   // 레이어 전진 시 OUT_RF에서 일괄 복사
    .i_out_rf_data  (out_rf_data),
    .o_w_data       (w_data),
    .o_i_data       (i_data_rf)
);

// ===== FPU x9 (완전 병렬) =====
genvar fi;
generate
    for (fi = 0; fi < 9; fi = fi + 1) begin : gen_fpu
        FPU u_fpu (
            .i_weight (w_data   [fi]),
            .i_input  (i_data_rf[fi]),
            .o_result (fpu_prod [fi])
        );
    end
endgenerate

// ===== ACC (병렬 adder tree, 1사이클) =====
ACC u_acc (
    .i_clk    (i_clk),
    .i_rstn   (i_rstn),
    .i_start  (ctrl_acc_start),
    .i_data   (fpu_prod),
    .o_result (acc_result),
    .o_done   (acc_done)
);

// ===== OUT_RF (레이어 출력 버퍼) =====
// acc_done이 뜨는 사이클에 acc_result가 유효 → 직결
OUT_RF u_out_rf (
    .i_clk       (i_clk),
    .i_rstn      (i_rstn),
    .i_wen       (acc_done),       // ACC 완료 시마다 자동 저장
    .i_cnt_reset (ctrl_layer_adv), // 레이어 전진 시 포인터 리셋
    .i_data      (acc_result),     // E5M7 누산 결과
    .o_data      (out_rf_data)     // E5M3 × 9 → W_I_RF로
);

// ===== ACC_R (AXI 읽기 경로, 디버그/최종 출력용) =====
ACC_R u_acc_r (
    .i_clk  (i_clk),
    .i_rstn (i_rstn),
    .i_wen  (ctrl_acc_r_wen),
    .i_mode (ctrl_mode),
    .i_data (acc_result),
    .o_data (acc_r_data)
);

endmodule
