module sa_axil_slave #(
    parameter ADDR_WIDTH = 40,
    parameter DATA_WIDTH = 64
)(
    input  logic                    clk,
    input  logic                    rst_n,

    input  logic                    i_a_rdy,
    output logic                    o_a_start,
    output logic [DATA_WIDTH-1:0]   o_a_addr,
    output logic [DATA_WIDTH-1:0]   o_c_addr,

    input  logic                    i_b_rdy,
    output logic                    o_b_start,
    output logic [DATA_WIDTH-1:0]   o_b_addr,

    input  logic                    i_c_written,

    input  logic                    s_arvalid,
    output logic                    s_arready,
    input  logic [ADDR_WIDTH-1:0]   s_araddr,
    input  logic [2:0]              s_arprot,

    output logic                    s_rvalid,
    input  logic                    s_rready,
    output logic [DATA_WIDTH-1:0]   s_rdata,
    output logic [1:0]              s_rresp,

    input  logic                    s_awvalid,
    output logic                    s_awready,
    input  logic [ADDR_WIDTH-1:0]   s_awaddr,
    input  logic [2:0]              s_awprot,

    input  logic                    s_wvalid,
    output logic                    s_wready,
    input  logic [DATA_WIDTH-1:0]   s_wdata,
    input  logic [DATA_WIDTH/8-1:0] s_wstrb,

    output logic                    s_bvalid,
    input  logic                    s_bready,
    output logic [1:0]              s_bresp
);

/*
 * 0x00 - RW - ctrl reg
 * 0x08 - RW - a address
 * 0x10 - RW - b address
 * 0x18 - RW - c address
 * 0x20 - RO - completed count
 */

localparam REG_COUNT = 5;

logic [DATA_WIDTH-1:0] rd_regs [REG_COUNT];

logic a_start_reg, a_start_next;
logic b_start_reg, b_start_next;

logic [DATA_WIDTH-1:0] addr_regs [3];

logic [DATA_WIDTH-1:0] c_completed_counter;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        c_completed_counter <= '0;
    end else if (i_c_written) begin
        c_completed_counter <= c_completed_counter + 1;
    end
end

assign o_a_start = a_start_reg;
assign o_b_start = b_start_reg;

assign o_a_addr = addr_regs[0];
assign o_b_addr = addr_regs[1];
assign o_c_addr = addr_regs[2];

always_comb begin
    rd_regs[0]     = '0;
    rd_regs[0][0]  = i_a_rdy;
    rd_regs[0][8]  = a_start_reg;
    rd_regs[0][16] = i_b_rdy;
    rd_regs[0][24] = b_start_reg;

    for (integer i = 0; i < 3; i = i + 1) begin
        rd_regs[1 + i] = addr_regs[i];
    end

    rd_regs[4] = c_completed_counter;
end

logic a_start_stall, b_start_stall, start_stall;

logic [2:0] ar_sel, ar_reg_sel;
logic ar_reg_vld;
logic ar_reg_correct;

logic [2:0] aw_sel;
logic aw_correct;
logic aw_w_reg_vld;
logic aw_reg_correct;

logic ar_fire, r_fire, aw_w_fire, b_fire;

assign s_arready = !ar_reg_vld || r_fire;
assign ar_sel    = s_araddr[$clog2(DATA_WIDTH/8)+:$clog2(REG_COUNT)];
assign ar_fire   = s_arvalid && s_arready;

assign s_rvalid = ar_reg_vld;
assign s_rresp  = ar_reg_correct ? 2'b00 : 2'b10;
assign s_rdata  = rd_regs[ar_reg_sel];
assign r_fire   = s_rvalid && s_rready;

assign s_awready  = (!aw_w_reg_vld || b_fire) && !start_stall && s_wvalid;
assign aw_sel     = s_awaddr[$clog2(DATA_WIDTH/8)+:$clog2(REG_COUNT)];
assign aw_correct = !(|s_awaddr[$clog2(DATA_WIDTH/8)-1:0]) && (aw_sel < REG_COUNT);

assign s_wready  = (!aw_w_reg_vld || b_fire) && !start_stall && s_awvalid;

assign aw_w_fire = s_awvalid && s_awready && s_wvalid && s_wready;

assign s_bresp  = aw_reg_correct ? 2'b00 : 2'b10;
assign s_bvalid = aw_w_reg_vld;
assign b_fire   = s_bvalid && s_bready;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ar_reg_vld <= 1'b0;
    end else if (ar_fire) begin
        ar_reg_vld     <= 1'b1;
        ar_reg_sel     <= ar_sel;
        ar_reg_correct <= !(|s_araddr[$clog2(DATA_WIDTH/8)-1:0]) && (ar_sel < REG_COUNT);
    end else if (r_fire) begin
        ar_reg_vld <= 1'b0;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        aw_w_reg_vld   <= 1'b0;
    end else if (aw_w_fire) begin
        aw_w_reg_vld   <= 1'b1;
        aw_reg_correct <= aw_correct;
    end else if (b_fire) begin
        aw_w_reg_vld   <= 1'b0;
    end
end

assign a_start_next = (a_start_reg && !i_a_rdy);
assign b_start_next = (b_start_reg && !i_b_rdy);

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        a_start_reg <= 1'b0;
        b_start_reg <= 1'b0;
    end else if (aw_w_fire && aw_correct && (aw_sel == 0)) begin
        a_start_reg <= s_wstrb[1] ? s_wdata[8]  : a_start_next;
        b_start_reg <= s_wstrb[3] ? s_wdata[24] : b_start_next;
    end else begin
        a_start_reg <= a_start_next;
        b_start_reg <= b_start_next;
    end
end

assign a_start_stall = s_awvalid && s_wvalid && aw_correct && (aw_sel == 0) && (s_wstrb[1] && s_wdata[8]  && a_start_next == 1'b1);
assign b_start_stall = s_awvalid && s_wvalid && aw_correct && (aw_sel == 0) && (s_wstrb[3] && s_wdata[14] && b_start_next == 1'b1);
assign start_stall   = a_start_stall || b_start_stall;

always_ff @(posedge clk) begin
    if (aw_w_fire && aw_correct && (1 <= aw_sel && aw_sel <= 3)) begin
        for (integer i = 0; i < DATA_WIDTH/8; i = i + 1) begin
            if (s_wstrb[i]) begin
                addr_regs[aw_sel - 1][i*8+:8] <= s_wdata[i*8+:8];
            end
        end
    end
end

endmodule
