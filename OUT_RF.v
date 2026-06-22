/*
ACC 결과(E5M7, 13-bit)를 E5M3(9-bit)으로 변환해 9개 저장.
저장된 값은 다음 레이어의 input으로 W_I_RF에 직접 전달.

변환: bias/exp 동일 (E5, bias=15), mantissa 상위 3bit 취득 (truncate)

| Port         | Dir | Width | Description                     |
| ------------ | --- | ----- | ------------------------------- |
| i_clk        | in  | 1     |                                 |
| i_rstn       | in  | 1     |                                 |
| i_wen        | in  | 1     | 쓰기 enable (= acc_done)          |
| i_cnt_reset  | in  | 1     | 쓰기 포인터 리셋 (= layer_adv)        |
| i_data       | in  | 13    | E5M7 누산 결과 (ACC에서)             |
| o_data       | out | 9×9   | E5M3 변환 결과 9개 (W_I_RF input으로) |
*/

`timescale 1ns / 1ps

module OUT_RF (
    input         i_clk,
    input         i_rstn,
    input         i_wen,        // acc_done에 직결
    input         i_cnt_reset,  // layer_adv 시 카운터 리셋
    input  [12:0] i_data,       // E5M7 from ACC
    output [8:0]  o_data [8:0]  // E5M3 × 9 → W_I_RF로
);

// 자동 증가 쓰기 포인터
reg [3:0] cnt;

always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn)      cnt <= 4'd0;
    else if (i_cnt_reset) cnt <= 4'd0;
    else if (i_wen)   cnt <= (cnt == 4'd8) ? 4'd0 : cnt + 4'd1;
end

// E5M7 → E5M3 변환 (bias 동일, exp 동일, mant 상위 3bit)
wire        sign_ = i_data[12];
wire [4:0]  exp_  = i_data[11:7];
wire [6:0]  mant_ = i_data[6:0];

wire is_nan  = (exp_ == 5'b11111) && (mant_ != 7'd0);
wire is_inf  = (exp_ == 5'b11111) && (mant_ == 7'd0);
wire is_zero = (exp_ == 5'b00000) && (mant_ == 7'd0);

wire [8:0] converted =
    is_nan  ? {sign_, 5'b11111, 3'b001} :
    is_inf  ? {sign_, 5'b11111, 3'b000} :
    is_zero ? 9'd0                       :
              {sign_, exp_, mant_[6:4]};

// 9-entry 레지스터 파일
reg [8:0] out_reg [8:0];

integer k;
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        for (k = 0; k < 9; k = k + 1) out_reg[k] <= 9'd0;
    end else if (i_wen) begin
        out_reg[cnt] <= converted;
    end
end

genvar gi;
generate
    for (gi = 0; gi < 9; gi = gi + 1)
        assign o_data[gi] = out_reg[gi];
endgenerate

endmodule
