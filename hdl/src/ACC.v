`timescale 1ns / 1ps

module ACC (
    input             i_clk,
    input             i_rstn,
    input             i_start,

    input      [8:0]  i_data0,
    input      [8:0]  i_data1,
    input      [8:0]  i_data2,
    input      [8:0]  i_data3,
    input      [8:0]  i_data4,
    input      [8:0]  i_data5,
    input      [8:0]  i_data6,
    input      [8:0]  i_data7,
    input      [8:0]  i_data8,

    output     [12:0] o_result,
    output reg        o_done
);

// E5M3에서 E5M7로 확장
wire [12:0] data0_ext = {i_data0, 4'b0000};
wire [12:0] data1_ext = {i_data1, 4'b0000};
wire [12:0] data2_ext = {i_data2, 4'b0000};
wire [12:0] data3_ext = {i_data3, 4'b0000};
wire [12:0] data4_ext = {i_data4, 4'b0000};
wire [12:0] data5_ext = {i_data5, 4'b0000};
wire [12:0] data6_ext = {i_data6, 4'b0000};
wire [12:0] data7_ext = {i_data7, 4'b0000};
wire [12:0] data8_ext = {i_data8, 4'b0000};

// ============================================================
// Level 1: 9개 → 5개
// ============================================================
wire [12:0] l1_sum0;
wire [12:0] l1_sum1;
wire [12:0] l1_sum2;
wire [12:0] l1_sum3;

ACC_adder u_l1_add0 (
    .i_a      (data0_ext),
    .i_b      (data1_ext),
    .o_result (l1_sum0)
);

ACC_adder u_l1_add1 (
    .i_a      (data2_ext),
    .i_b      (data3_ext),
    .o_result (l1_sum1)
);

ACC_adder u_l1_add2 (
    .i_a      (data4_ext),
    .i_b      (data5_ext),
    .o_result (l1_sum2)
);

ACC_adder u_l1_add3 (
    .i_a      (data6_ext),
    .i_b      (data7_ext),
    .o_result (l1_sum3)
);

// ============================================================
// Level 2: 5개 → 3개
// ============================================================
wire [12:0] l2_sum0;
wire [12:0] l2_sum1;

ACC_adder u_l2_add0 (
    .i_a      (l1_sum0),
    .i_b      (l1_sum1),
    .o_result (l2_sum0)
);

ACC_adder u_l2_add1 (
    .i_a      (l1_sum2),
    .i_b      (l1_sum3),
    .o_result (l2_sum1)
);

// ============================================================
// Level 3: 3개 → 2개
// ============================================================
wire [12:0] l3_sum0;

ACC_adder u_l3_add0 (
    .i_a      (l2_sum0),
    .i_b      (l2_sum1),
    .o_result (l3_sum0)
);

// ============================================================
// Level 4: 2개 → 1개
// ============================================================
wire [12:0] tree_result;

ACC_adder u_l4_add0 (
    .i_a      (l3_sum0),
    .i_b      (data8_ext),
    .o_result (tree_result)
);

reg [12:0] result_reg;

assign o_result = result_reg;

always @(posedge i_clk or negedge i_rstn) begin
    if (!i_rstn) begin
        result_reg <= 13'd0;
        o_done     <= 1'b0;
    end else begin
        o_done <= 1'b0;

        if (i_start) begin
            result_reg <= tree_result;
            o_done     <= 1'b1;
        end
    end
end

endmodule
