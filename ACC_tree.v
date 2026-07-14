/*
[테스트 전용 골든모델] 병렬 adder tree: 9개 FPU 결과를 1클럭에 누산.
실제 칩(ACC.v)은 FPU 3개 + adder 1개로 9사이클 순차 누산하지만,
결과는 이 모듈과 bit-identical해야 한다 (검증 기준).

  Level1: (0,1),(2,3),(4,5),(6,7)  → 4개 ACC_adder
  Level2: (l1_0,l1_1),(l1_2,l1_3) → 2개 ACC_adder
  Level3: (l2_0,l2_1)             → 1개 ACC_adder
  Level4: (l3, prod[8])           → 1개 ACC_adder
  i_start 다음 사이클에 o_result 확정, o_done 1-cycle 펄스

| Port     | Dir | Width | Description                |
| -------- | --- | ----- | -------------------------- |
| i_clk    | in  | 1     |                             |
| i_rstn   | in  | 1     |                             |
| i_start  | in  | 1     | CONTROL에서 보내는 시작 신호     |
| i_data   | in  | 9x9   | 9개 FPU 곱셈 결과 (언패킹 배열)  |
| o_result | out | 13    | 누산 결과 (E5M7)               |
| o_done   | out | 1     | 완료 신호 → CONTROL           |
*/

`timescale 1ns / 1ps

module ACC_tree (
    input             i_clk,
    input             i_rstn,
    input             i_start,
    input      [8:0]  i_data [8:0],   // 9개 FPU 결과 (E5M3)
    output reg [12:0] o_result,
    output reg        o_done
);

// E5M3(9bit) → E5M7(13bit): mantissa 하위 4bit 0-패딩
wire [12:0] prod [8:0];
genvar gi;
generate
    for (gi = 0; gi < 9; gi = gi + 1) begin : gen_pad
        assign prod[gi] = {i_data[gi], 4'b0000};
    end
endgenerate

// Level 1: 4 adders
wire [12:0] l1 [3:0];
ACC_adder u_l1_0 (.i_a(prod[0]), .i_b(prod[1]), .o_result(l1[0]));
ACC_adder u_l1_1 (.i_a(prod[2]), .i_b(prod[3]), .o_result(l1[1]));
ACC_adder u_l1_2 (.i_a(prod[4]), .i_b(prod[5]), .o_result(l1[2]));
ACC_adder u_l1_3 (.i_a(prod[6]), .i_b(prod[7]), .o_result(l1[3]));

// Level 2: 2 adders
wire [12:0] l2 [1:0];
ACC_adder u_l2_0 (.i_a(l1[0]), .i_b(l1[1]), .o_result(l2[0]));
ACC_adder u_l2_1 (.i_a(l1[2]), .i_b(l1[3]), .o_result(l2[1]));

// Level 3: 1 adder
wire [12:0] l3;
ACC_adder u_l3_0 (.i_a(l2[0]), .i_b(l2[1]), .o_result(l3));

// Level 4: 1 adder (나머지 prod[8] 합산)
wire [12:0] tree_result;
ACC_adder u_l4_0 (.i_a(l3), .i_b(prod[8]), .o_result(tree_result));

// i_start 다음 사이클에 결과 확정
always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        o_result <= 13'd0;
        o_done   <= 1'b0;
    end else if (i_start) begin
        o_result <= tree_result;
        o_done   <= 1'b1;
    end else begin
        o_done   <= 1'b0;
    end
end

endmodule
