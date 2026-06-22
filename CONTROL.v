`timescale 1ns / 1ps

// 커맨드 테이블
// CMD_LOAD_W    (000): weight 로드
// CMD_LOAD_I    (001): input 로드 (첫 레이어)
// CMD_LAYER_ADV (010): OUT_RF → input RF 복사 + 카운터 리셋 (레이어 전진)
// CMD_ACC       (011): MAC 실행 → OUT_RF 자동 저장
// CMD_READ_RESULT(100): AXI로 결과 읽기 (디버그/최종 출력)

module CONTROL (
    input i_clk,
    input i_rstn,
    // IR
    input [2:0] i_cmd,
    input i_cmd_valid_one_pulse,
    input i_mode,
    // W_I_RF
    output reg o_w_wen,
    output reg o_i_wen,
    // ACC
    output reg o_acc_start,
    input      i_acc_done,
    // ACC_R (AXI 읽기 경로)
    output reg o_acc_r_wen,
    output reg o_mode,
    // OUT_RF + W_I_RF 레이어 전진
    output reg o_layer_adv,   // OUT_RF 카운터 리셋 + W_I_RF 일괄 복사 (1사이클 펄스)
    // DEBUG
    output reg o_cmd_done
);

localparam S_IDLE        = 3'b000;
localparam S_LOAD_W      = 3'b001;
localparam S_LOAD_I      = 3'b010;
localparam S_LAYER_ADV   = 3'b011;  // CMD_LAYER_ADV: OUT_RF → input RF
localparam S_ACC_START   = 3'b100;
localparam S_READ_RESULT = 3'b101;
localparam S_DONE        = 3'b110;

localparam CMD_LOAD_W      = 3'b000;
localparam CMD_LOAD_I      = 3'b001;
localparam CMD_LAYER_ADV   = 3'b010;
localparam CMD_ACC         = 3'b011;
localparam CMD_READ_RESULT = 3'b100;

reg [2:0] state, next_state;

// ACC done 래치 (ACC는 1사이클 후 done, FSM은 이미 IDLE로 복귀한 뒤)
reg acc_done_flag;

always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn)              acc_done_flag <= 1'b0;
    else if (i_acc_done)      acc_done_flag <= 1'b1;
    else if (state == S_DONE) acc_done_flag <= 1'b0;
end

// state 전이
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) state <= S_IDLE;
    else         state <= next_state;
end

// next-state 조합 로직
always @(*) begin
    next_state = state;
    case (state)
        S_IDLE: begin
            if (i_cmd_valid_one_pulse) begin
                case (i_cmd)
                    CMD_LOAD_W:      next_state = S_LOAD_W;
                    CMD_LOAD_I:      next_state = S_LOAD_I;
                    CMD_LAYER_ADV:   next_state = S_LAYER_ADV;
                    CMD_ACC:         next_state = S_ACC_START;
                    CMD_READ_RESULT: if (acc_done_flag) next_state = S_READ_RESULT;
                    default: ;
                endcase
            end
        end
        S_LOAD_W:      next_state = S_IDLE;
        S_LOAD_I:      next_state = S_IDLE;
        S_LAYER_ADV:   next_state = S_IDLE;
        S_ACC_START:   next_state = S_IDLE;
        S_READ_RESULT: next_state = S_DONE;
        S_DONE:        next_state = S_IDLE;
        default:       next_state = S_IDLE;
    endcase
end

// DEBUG 핀
wire cmd_done_event = (state == S_LOAD_W)    ||
                      (state == S_LOAD_I)    ||
                      (state == S_LAYER_ADV) ||
                      (state == S_DONE)      ||
                      i_acc_done;

always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn)                    o_cmd_done <= 1'b0;
    else if (i_cmd_valid_one_pulse) o_cmd_done <= 1'b0;
    else if (cmd_done_event)        o_cmd_done <= 1'b1;
end

// output 로직 (next_state 기반)
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        o_w_wen     <= 1'b0;
        o_i_wen     <= 1'b0;
        o_acc_start <= 1'b0;
        o_acc_r_wen <= 1'b0;
        o_mode      <= 1'b0;
        o_layer_adv <= 1'b0;
    end else begin
        o_w_wen     <= 1'b0;
        o_i_wen     <= 1'b0;
        o_acc_start <= 1'b0;
        o_acc_r_wen <= 1'b0;
        o_layer_adv <= 1'b0;
        case (next_state)
            S_LOAD_W:      o_w_wen     <= 1'b1;
            S_LOAD_I:      o_i_wen     <= 1'b1;
            S_LAYER_ADV:   o_layer_adv <= 1'b1;  // OUT_RF→input RF + 카운터 리셋
            S_ACC_START:   o_acc_start <= 1'b1;
            S_READ_RESULT: begin
                o_acc_r_wen <= 1'b1;
                o_mode      <= i_mode;
            end
            default: ;
        endcase
    end
end

endmodule
