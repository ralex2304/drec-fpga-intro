module sa_axi_top #(
    parameter SIZE  = 4,
    parameter WIDTH = 16,

    parameter C_FIFO_SIZE    = 8,
    parameter A_OUTSTAND_NUM = 1023,

    parameter ADDR_WIDTH = 40,
    parameter ID_WIDTH   = 1,
    parameter DATA_WIDTH = SIZE*WIDTH
)(
    input  logic                    clk,
    input  logic                    rst_n,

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
    output logic [1:0]              s_bresp,

    output logic                    m_arvalid,
    input  logic                    m_arready,
    output logic [ADDR_WIDTH-1:0]   m_araddr,
    output logic [ID_WIDTH-1:0]     m_arid,
    output logic [1:0]              m_arburst,
    output logic [2:0]              m_arsize,
    output logic [7:0]              m_arlen,
    output logic [3:0]              m_arcache,
    output logic [2:0]              m_arprot,
    input  logic                    m_rvalid,
    output logic                    m_rready,
    input  logic [DATA_WIDTH-1:0]   m_rdata,
    input  logic [ID_WIDTH-1:0]     m_rid,
    input  logic                    m_rlast,
    input  logic [1:0]              m_rresp,
    output logic                    m_awvalid,
    input  logic                    m_awready,
    output logic [ADDR_WIDTH-1:0]   m_awaddr,
    output logic [ID_WIDTH-1:0]     m_awid,
    output logic [1:0]              m_awburst,
    output logic [2:0]              m_awsize,
    output logic [7:0]              m_awlen,
    output logic [3:0]              m_awcache,
    output logic [2:0]              m_awprot,
    output logic                    m_wvalid,
    input  logic                    m_wready,
    output logic [DATA_WIDTH-1:0]   m_wdata,
    output logic [DATA_WIDTH/8-1:0] m_wstrb,
    output logic                    m_wlast,
    input  logic                    m_bvalid,
    output logic                    m_bready,
    input  logic [ID_WIDTH-1:0]     m_bid,
    input  logic [1:0]              m_bresp
);

logic mstr_a_rdy;
logic mstr_a_start;
logic [63:0] mstr_a_addr;
logic [63:0] mstr_c_addr;

logic mstr_b_rdy;
logic mstr_b_start;
logic [63:0] mstr_b_addr;

logic mstr_c_written;

logic sa_a_rdy;
logic sa_a_vld;
logic sa_b_vld;
logic [DATA_WIDTH-1:0] sa_ab;

logic sa_c_rdy;
logic sa_c_vld;
logic [DATA_WIDTH-1:0] sa_c;

sa_flow_ctrl #(
    .OUT_FIFO_SIZE(C_FIFO_SIZE),
    .WIDTH        (WIDTH),
    .SIZE         (SIZE)
 ) sa_flow_ctrl (
    .clk    (clk),
    .rst_n  (rst_n),
    .o_a_rdy(sa_a_rdy),
    .i_a_vld(sa_a_vld),
    .i_b_vld(sa_b_vld),
    .i_ab   (sa_ab),
    .i_c_rdy(sa_c_rdy),
    .o_c_vld(sa_c_vld),
    .o_c    (sa_c)
);

sa_axil_slave #(
    .ADDR_WIDTH(ADDR_WIDTH),
    .DATA_WIDTH(64)
 ) sa_axil_slave (
    .clk        (clk),
    .rst_n      (rst_n),
    .i_a_rdy    (mstr_a_rdy),
    .o_a_start  (mstr_a_start),
    .o_a_addr   (mstr_a_addr),
    .o_c_addr   (mstr_c_addr),
    .i_b_rdy    (mstr_b_rdy),
    .o_b_start  (mstr_b_start),
    .o_b_addr   (mstr_b_addr),
    .i_c_written(mstr_c_written),
    .s_arvalid  (s_arvalid),
    .s_arready  (s_arready),
    .s_araddr   (s_araddr),
    .s_arprot   (s_arprot),
    .s_rvalid   (s_rvalid),
    .s_rready   (s_rready),
    .s_rdata    (s_rdata),
    .s_rresp    (s_rresp),
    .s_awvalid  (s_awvalid),
    .s_awready  (s_awready),
    .s_awaddr   (s_awaddr),
    .s_awprot   (s_awprot),
    .s_wvalid   (s_wvalid),
    .s_wready   (s_wready),
    .s_wdata    (s_wdata),
    .s_wstrb    (s_wstrb),
    .s_bvalid   (s_bvalid),
    .s_bready   (s_bready),
    .s_bresp    (s_bresp)
);

sa_axi_master #(
    .SIZE          (SIZE),
    .WIDTH         (WIDTH),
    .A_OUTSTAND_NUM(A_OUTSTAND_NUM),
    .ADDR_WIDTH    (ADDR_WIDTH),
    .ID_WIDTH      (ID_WIDTH),
    .DATA_WIDTH    (DATA_WIDTH)
 ) sa_axi_master (
    .clk        (clk),
    .rst_n      (rst_n),

    .o_a_rdy    (mstr_a_rdy),
    .i_a_start  (mstr_a_start),
    .i_a_addr   (mstr_a_addr[ADDR_WIDTH-1:0]),
    .i_c_addr   (mstr_c_addr[ADDR_WIDTH-1:0]),
    .o_b_rdy    (mstr_b_rdy),
    .i_b_start  (mstr_b_start),
    .i_b_addr   (mstr_b_addr[ADDR_WIDTH-1:0]),
    .o_c_written(mstr_c_written),

    .i_sa_a_rdy (sa_a_rdy),
    .o_sa_a_vld (sa_a_vld),
    .o_sa_b_vld (sa_b_vld),
    .o_sa_ab    (sa_ab),
    .o_sa_c_rdy (sa_c_rdy),
    .i_sa_c_vld (sa_c_vld),
    .i_sa_c     (sa_c),

    .m_arvalid  (m_arvalid),
    .m_arready  (m_arready),
    .m_araddr   (m_araddr),
    .m_arid     (m_arid),
    .m_arburst  (m_arburst),
    .m_arsize   (m_arsize),
    .m_arlen    (m_arlen),
    .m_arcache  (m_arcache),
    .m_arprot   (m_arprot),
    .m_rvalid   (m_rvalid),
    .m_rready   (m_rready),
    .m_rdata    (m_rdata),
    .m_rid      (m_rid),
    .m_rlast    (m_rlast),
    .m_rresp    (m_rresp),
    .m_awvalid  (m_awvalid),
    .m_awready  (m_awready),
    .m_awaddr   (m_awaddr),
    .m_awid     (m_awid),
    .m_awburst  (m_awburst),
    .m_awsize   (m_awsize),
    .m_awlen    (m_awlen),
    .m_awcache  (m_awcache),
    .m_awprot   (m_awprot),
    .m_wvalid   (m_wvalid),
    .m_wready   (m_wready),
    .m_wdata    (m_wdata),
    .m_wstrb    (m_wstrb),
    .m_wlast    (m_wlast),
    .m_bvalid   (m_bvalid),
    .m_bready   (m_bready),
    .m_bid      (m_bid),
    .m_bresp    (m_bresp)
);

endmodule
