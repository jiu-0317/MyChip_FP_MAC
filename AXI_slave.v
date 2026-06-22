`timescale 1ns / 1ps

// AXI4-Lite Slave
// Write 0x00 : 16-bit 커맨드 패킷 → o_rx_data + o_rx_done 1-cycle 펄스 (IR에 연결)
// Read  0x04 : 8-bit 연산 결과   ← i_result (ACC_R에서)

module AXI_slave (
    input         aclk,
    input         aresetn,
    // Write address channel
    input  [3:0]  s_axi_awaddr,
    input         s_axi_awvalid,
    output reg    s_axi_awready,
    // Write data channel
    input  [31:0] s_axi_wdata,
    input  [3:0]  s_axi_wstrb,
    input         s_axi_wvalid,
    output reg    s_axi_wready,
    // Write response channel
    output [1:0]  s_axi_bresp,
    output reg    s_axi_bvalid,
    input         s_axi_bready,
    // Read address channel
    input  [3:0]  s_axi_araddr,
    input         s_axi_arvalid,
    output reg    s_axi_arready,
    // Read data channel
    output reg [31:0] s_axi_rdata,
    output [1:0]  s_axi_rresp,
    output reg    s_axi_rvalid,
    input         s_axi_rready,
    // To IR
    output reg [15:0] o_rx_data,
    output reg        o_rx_done,
    // From ACC_R
    input  [7:0]  i_result
);

assign s_axi_bresp = 2'b00;
assign s_axi_rresp = 2'b00;

wire b_handshake = s_axi_bvalid & s_axi_bready;

// ---- Write address capture ----
reg [3:0] aw_addr_r;
reg       aw_done;

always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
        s_axi_awready <= 1'b0;
        aw_addr_r     <= 4'd0;
        aw_done       <= 1'b0;
    end else begin
        s_axi_awready <= 1'b0;
        if (s_axi_awvalid && !aw_done) begin
            s_axi_awready <= 1'b1;
            aw_addr_r     <= s_axi_awaddr;
            aw_done       <= 1'b1;
        end
        if (b_handshake) aw_done <= 1'b0;
    end
end

// ---- Write data capture ----
reg [31:0] w_data_r;
reg        w_done;

always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
        s_axi_wready <= 1'b0;
        w_data_r     <= 32'd0;
        w_done       <= 1'b0;
    end else begin
        s_axi_wready <= 1'b0;
        if (s_axi_wvalid && !w_done) begin
            s_axi_wready <= 1'b1;
            w_data_r     <= s_axi_wdata;
            w_done       <= 1'b1;
        end
        if (b_handshake) w_done <= 1'b0;
    end
end

// ---- Write response + register write ----
// aw_done && w_done가 되는 순간 레지스터에 쓰고 BVALID 발생
always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
        s_axi_bvalid <= 1'b0;
        o_rx_data    <= 16'd0;
        o_rx_done    <= 1'b0;
    end else begin
        o_rx_done <= 1'b0;
        if (aw_done && w_done && !s_axi_bvalid) begin
            s_axi_bvalid <= 1'b1;
            if (aw_addr_r == 4'h0) begin
                o_rx_data <= w_data_r[15:0];
                o_rx_done <= 1'b1;
            end
        end else if (b_handshake) begin
            s_axi_bvalid <= 1'b0;
        end
    end
end

// ---- Read ----
always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
        s_axi_arready <= 1'b0;
        s_axi_rdata   <= 32'd0;
        s_axi_rvalid  <= 1'b0;
    end else begin
        s_axi_arready <= 1'b0;
        if (s_axi_arvalid && !s_axi_rvalid) begin
            s_axi_arready <= 1'b1;
            s_axi_rdata   <= (s_axi_araddr == 4'h4) ? {24'd0, i_result} : 32'd0;
            s_axi_rvalid  <= 1'b1;
        end else if (s_axi_rvalid && s_axi_rready) begin
            s_axi_rvalid  <= 1'b0;
        end
    end
end

endmodule
