module axis_fifo #(
    parameter DEPTH = 8,

    parameter TDATA_WIDTH = 64,
    parameter TID_WIDTH = 4,
    parameter TDEST_WIDTH = 4,
    parameter TUSER_WIDTH = 3,

    parameter TSTRB_WIDTH = TDATA_WIDTH/8,
    parameter TKEEP_WIDTH = TDATA_WIDTH/8,
    parameter TLAST_PRESENT = 1
)(
    input  logic                        aclk,
    input  logic                        areset_n,

    input  logic                        s_tvalid,
    output logic                        s_tready,
    input  logic [TDATA_WIDTH-1:0]      s_tdata,
    input  logic [TID_WIDTH-1:0]        s_tid,
    input  logic [TSTRB_WIDTH-1:0]      s_tstrb,
    input  logic [TKEEP_WIDTH-1:0]      s_tkeep,
    input  logic [TLAST_PRESENT-1:0]    s_tlast,
    input  logic [TDEST_WIDTH-1:0]      s_tdest,
    input  logic [TUSER_WIDTH-1:0]      s_tuser,

    output logic                        m_tvalid,
    input  logic                        m_tready,
    output logic [TDATA_WIDTH-1:0]      m_tdata,
    output logic [TID_WIDTH-1:0]        m_tid,
    output logic [TSTRB_WIDTH-1:0]      m_tstrb,
    output logic [TKEEP_WIDTH-1:0]      m_tkeep,
    output logic [TLAST_PRESENT-1:0]    m_tlast,
    output logic [TDEST_WIDTH-1:0]      m_tdest,
    output logic [TUSER_WIDTH-1:0]      m_tuser
);

localparam TDATA_POS = 0;
localparam TID_POS   = TDATA_POS + TDATA_WIDTH;
localparam TSTRB_POS = TID_POS   + TID_WIDTH;
localparam TKEEP_POS = TSTRB_POS + TSTRB_WIDTH;
localparam TLAST_POS = TKEEP_POS + TKEEP_WIDTH;
localparam TDEST_POS = TLAST_POS + TLAST_PRESENT;
localparam TUSER_POS = TDEST_POS + TDEST_WIDTH;
localparam TRANSFER_DATA_WIDTH = TUSER_POS + TUSER_WIDTH;

logic [TRANSFER_DATA_WIDTH-1:0] s_transfer, m_transfer;

logic full, empty;

generate
if (TDATA_WIDTH != 0) begin : gen_tdata
    assign s_transfer[TID_POS-1:TDATA_POS] = s_tdata;
    assign m_tdata = m_transfer[TID_POS-1:TDATA_POS];
end

if (TID_WIDTH != 0) begin : gen_tid
    assign s_transfer[TSTRB_POS-1:TID_POS] = s_tid;
    assign m_tid = m_transfer[TSTRB_POS-1:TID_POS];
end

if (TSTRB_WIDTH != 0) begin : gen_tstrb
    assign s_transfer[TKEEP_POS-1:TSTRB_POS] = s_tstrb;
    assign m_tstrb = m_transfer[TKEEP_POS-1:TSTRB_POS];
end

if (TKEEP_WIDTH != 0) begin : gen_tkeep
    assign s_transfer[TLAST_POS-1:TKEEP_POS] = s_tkeep;
    assign m_tkeep = m_transfer[TLAST_POS-1:TKEEP_POS];
end

if (TLAST_PRESENT == 1) begin : gen_tlast
    assign s_transfer[TDEST_POS-1:TLAST_POS] = s_tlast;
    assign m_tlast = m_transfer[TDEST_POS-1:TLAST_POS];
end

if (TDEST_WIDTH != 0) begin : gen_tdest
    assign s_transfer[TUSER_POS-1:TDEST_POS] = s_tdest;
    assign m_tdest = m_transfer[TUSER_POS-1:TDEST_POS];
end

if (TUSER_WIDTH != 0) begin : gen_tuser
    assign s_transfer[TRANSFER_DATA_WIDTH-1:TUSER_POS] = s_tuser;
    assign m_tuser = m_transfer[TRANSFER_DATA_WIDTH-1:TUSER_POS];
end
endgenerate

fifo #(
    .WIDTH(TRANSFER_DATA_WIDTH),
    .DEPTH(DEPTH)
) u_fifo (
    .clk      (aclk),
    .rst_n    (areset_n),
    .i_wr_vld (s_tvalid /*&& s_tready*/),
    .i_wr_data(s_transfer),
    .i_rd_en  (/*m_tvalid &&*/ m_tready),
    .o_rd_data(m_transfer),
    .o_full   (full),
    .o_empty  (empty)
);

assign s_tready = !full || (m_tvalid && m_tready);
assign m_tvalid = !empty;

endmodule
