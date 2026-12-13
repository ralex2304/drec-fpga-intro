module sa_axi_master #(
    parameter SIZE  = 4,
    parameter WIDTH = 16,

    parameter A_OUTSTAND_NUM = 1023,

    parameter ADDR_WIDTH = 40,
    parameter ID_WIDTH   = 1,
    parameter DATA_WIDTH = SIZE*WIDTH
)(
    input  logic                    clk,
    input  logic                    rst_n,

    output logic                    o_a_rdy,
    input  logic                    i_a_start,
    input  logic [ADDR_WIDTH-1:0]   i_a_addr,
    input  logic [ADDR_WIDTH-1:0]   i_c_addr,

    output logic                    o_b_rdy,
    input  logic                    i_b_start,
    input  logic [ADDR_WIDTH-1:0]   i_b_addr,

    output logic                    o_c_written,

    input  logic                    i_sa_a_rdy,
    output logic                    o_sa_a_vld,
    output logic                    o_sa_b_vld,
    output logic [DATA_WIDTH-1:0]   o_sa_ab,
    output logic                    o_sa_c_rdy,
    input  logic                    i_sa_c_vld,
    input  logic [DATA_WIDTH-1:0]   i_sa_c,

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

localparam [1:0] BURST_INCR = 2'b01;
localparam [3:0] ARCACHE_NORMAL_NON_CACHEABLE_BUFFERABLE     = 4'b0011;
localparam [3:0] AWCACHE_NORMAL_NON_CACHEABLE_NON_BUFFERABLE = 4'b0010;
localparam [2:0] PROT_DATA_NON_SECURE_UNPRIVELEGED = 3'b010;

logic [ADDR_WIDTH-1:0] a_addr, b_addr, c_addr;
logic a_vld, b_vld, c_vld;
logic a_fire, b_fire;

logic outstanding_b;
logic outstanding_r_overflow;
logic [$clog2(A_OUTSTAND_NUM+1)-1:0] outstanding_a_r, outstanding_a_r_next;
logic [$clog2(A_OUTSTAND_NUM+1)-1:0] outstanding_a_before_b;

logic ar_axi_fire, aw_axi_fire, a_ar_axi_fire, b_ar_axi_fire, r_axi_fire, w_axi_fire;
logic r_incoming_b;

logic [$clog2(SIZE)-1:0] wburst_counter;

/// AXI channels {{{

assign m_arsize    = $clog2(DATA_WIDTH/8);
assign m_arlen     = SIZE-1;
assign m_arburst   = BURST_INCR;
assign m_arcache   = ARCACHE_NORMAL_NON_CACHEABLE_BUFFERABLE;
assign m_arprot    = PROT_DATA_NON_SECURE_UNPRIVELEGED;
assign m_araddr    = b_fire ? i_b_addr : (b_vld ? b_addr : (a_vld ? a_addr : i_a_addr));
assign m_arvalid   = b_fire || b_vld || a_fire || a_vld;
assign m_arid      = '0;
assign ar_axi_fire = m_arvalid && m_arready;

assign m_rready   = i_sa_a_rdy || r_incoming_b;
assign o_sa_ab    = m_rdata;
assign o_sa_a_vld = m_rvalid && !r_incoming_b;
assign o_sa_b_vld = m_rvalid && r_incoming_b;
assign r_axi_fire = m_rvalid && m_rready;

assign m_awsize    = $clog2(DATA_WIDTH/8);
assign m_awlen     = SIZE-1;
assign m_awburst   = BURST_INCR;
assign m_awcache   = AWCACHE_NORMAL_NON_CACHEABLE_NON_BUFFERABLE;
assign m_awprot    = PROT_DATA_NON_SECURE_UNPRIVELEGED;
assign m_awaddr    = c_vld ? c_addr : i_c_addr;
assign m_awvalid   = a_fire || c_vld;
assign m_awid      = '0;
assign aw_axi_fire = m_awvalid && m_awready;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        wburst_counter <= 0;
    end else if (w_axi_fire) begin
        wburst_counter <= m_wlast ? 0 : (wburst_counter + 1);
    end
end

assign m_wdata    = i_sa_c;
assign m_wvalid   = i_sa_c_vld;
assign m_wstrb    = {DATA_WIDTH/8{1'b1}};
assign m_wlast    = (wburst_counter == SIZE-1);
assign o_sa_c_rdy = m_wready;
assign w_axi_fire = m_wvalid && m_wready;

assign m_bready    = 1'b1;
assign o_c_written = m_bvalid;

/// }}} AXI channels

/// a, b, c buffers {{{

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        a_vld  <= 1'b0;
    end else if (a_fire && !m_arready) begin
        a_vld  <= 1'b1;
        a_addr <= i_a_addr;
    end else if (ar_axi_fire) begin
        a_vld  <= 1'b0;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        b_vld  <= 1'b0;
    end else if (b_fire && !m_arready) begin
        b_vld  <= 1'b1;
        b_addr <= i_b_addr;
    end else if (ar_axi_fire) begin
        b_vld  <= 1'b0;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        c_vld  <= 1'b0;
    end else if (a_fire && !m_awready) begin
        c_vld  <= 1'b1;
        c_addr <= i_c_addr;
    end else if (aw_axi_fire) begin
        c_vld  <= 1'b0;
    end
end

assign a_ar_axi_fire = ar_axi_fire && (a_fire || a_vld);
assign b_ar_axi_fire = ar_axi_fire && (b_fire || b_vld);

assign o_a_rdy = !outstanding_r_overflow && !a_vld && !b_vld && !c_vld;
assign o_b_rdy = !outstanding_r_overflow && !a_vld && !b_vld && !c_vld && !outstanding_b;

assign a_fire = i_a_start && o_a_rdy;
assign b_fire = i_b_start && o_b_rdy;

/// }}} a, b, c buffers

/// outstanding counting {{{

always_comb begin
    if (a_ar_axi_fire && !r_incoming_b && r_axi_fire && m_rlast) begin
        outstanding_a_r_next = outstanding_a_r;
    end else if (a_ar_axi_fire) begin
        outstanding_a_r_next = outstanding_a_r + 1;
    end else if (!r_incoming_b && r_axi_fire && m_rlast) begin
        outstanding_a_r_next = outstanding_a_r - 1;
    end else begin
        outstanding_a_r_next = outstanding_a_r;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        outstanding_a_r <= 0;
    end else begin
        outstanding_a_r <= outstanding_a_r_next;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        outstanding_b <= 1'b0;
    end else if (b_ar_axi_fire) begin
        outstanding_b <= 1'b1;
    end else if (r_axi_fire && m_rlast && r_incoming_b) begin
        outstanding_b <= 1'b0;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        outstanding_a_before_b <= '0;
    end else if (b_ar_axi_fire) begin
        outstanding_a_before_b <= outstanding_a_r_next;
    end else if (r_axi_fire && m_rlast) begin
        outstanding_a_before_b <= outstanding_a_before_b - 1;
    end
end

assign outstanding_r_overflow = (outstanding_a_r == A_OUTSTAND_NUM) &&
                                !(r_axi_fire && m_rlast && !r_incoming_b);

assign r_incoming_b = (outstanding_a_before_b == 0) && outstanding_b;

/// }}} outstanding counting

endmodule
