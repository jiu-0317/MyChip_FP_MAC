/*
Weight/Input Register File.
입력 소스 2가지:
  1) AXI 경로 : i_w_wen / i_i_wen + i_addr + i_data  (기존)
  2) OUT_RF 경로 : i_out_rf_load + i_out_rf_data      (신규 - 레이어 전진 시)

| Port           | Dir | Width | Description                        |
| -------------- | --- | ----- | ---------------------------------- |
| i_clk, i_rstn  | in  | 1     |                                    |
| i_w_wen        | in  | 1     | weight 쓰기 enable                   |
| i_i_wen        | in  | 1     | input 쓰기 enable                    |
| i_addr         | in  | 4     | 쓸 register 번호 (0~8)               |
| i_data         | in  | 9     | AXI에서 오는 E5M3 데이터               |
| i_out_rf_load  | in  | 1     | OUT_RF → input RF 일괄 복사 enable    |
| i_out_rf_data  | in  | 9×9  | OUT_RF 9개 값 (E5M3)                |
| o_w_data       | out | 9×9  | weight 저장                          |
| o_i_data       | out | 9×9  | input 저장                           |
*/

`timescale 1ns / 1ps

module W_I_RF (
    input            i_clk,
    input            i_rstn,
    input            i_w_wen,
    input            i_i_wen,
    input      [3:0] i_addr,
    input      [8:0] i_data,
    // OUT_RF 경로 (레이어 전진)
    input            i_out_rf_load,
    input      [8:0] i_out_rf_data [8:0],
    // outputs
    output reg [8:0] o_w_data [8:0],
    output reg [8:0] o_i_data [8:0]
);

// Weight RF: AXI 경로만 사용
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        o_w_data[0] <= 9'd0; o_w_data[1] <= 9'd0; o_w_data[2] <= 9'd0;
        o_w_data[3] <= 9'd0; o_w_data[4] <= 9'd0; o_w_data[5] <= 9'd0;
        o_w_data[6] <= 9'd0; o_w_data[7] <= 9'd0; o_w_data[8] <= 9'd0;
    end else if (i_w_wen) begin
        case (i_addr)
            4'd0: o_w_data[0] <= i_data;
            4'd1: o_w_data[1] <= i_data;
            4'd2: o_w_data[2] <= i_data;
            4'd3: o_w_data[3] <= i_data;
            4'd4: o_w_data[4] <= i_data;
            4'd5: o_w_data[5] <= i_data;
            4'd6: o_w_data[6] <= i_data;
            4'd7: o_w_data[7] <= i_data;
            4'd8: o_w_data[8] <= i_data;
            default: ;
        endcase
    end
end

// Input RF: AXI 경로 또는 OUT_RF 일괄 복사
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        o_i_data[0] <= 9'd0; o_i_data[1] <= 9'd0; o_i_data[2] <= 9'd0;
        o_i_data[3] <= 9'd0; o_i_data[4] <= 9'd0; o_i_data[5] <= 9'd0;
        o_i_data[6] <= 9'd0; o_i_data[7] <= 9'd0; o_i_data[8] <= 9'd0;
    end else if (i_out_rf_load) begin
        // OUT_RF → input RF 일괄 복사 (1사이클)
        o_i_data[0] <= i_out_rf_data[0];
        o_i_data[1] <= i_out_rf_data[1];
        o_i_data[2] <= i_out_rf_data[2];
        o_i_data[3] <= i_out_rf_data[3];
        o_i_data[4] <= i_out_rf_data[4];
        o_i_data[5] <= i_out_rf_data[5];
        o_i_data[6] <= i_out_rf_data[6];
        o_i_data[7] <= i_out_rf_data[7];
        o_i_data[8] <= i_out_rf_data[8];
    end else if (i_i_wen) begin
        // AXI 경로 (첫 레이어 입력 로드)
        case (i_addr)
            4'd0: o_i_data[0] <= i_data;
            4'd1: o_i_data[1] <= i_data;
            4'd2: o_i_data[2] <= i_data;
            4'd3: o_i_data[3] <= i_data;
            4'd4: o_i_data[4] <= i_data;
            4'd5: o_i_data[5] <= i_data;
            4'd6: o_i_data[6] <= i_data;
            4'd7: o_i_data[7] <= i_data;
            4'd8: o_i_data[8] <= i_data;
            default: ;
        endcase
    end
end

endmodule
