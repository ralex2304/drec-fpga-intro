module sa_flow_ctrl #(
    parameter OUT_FIFO_SIZE = 8,
    parameter WIDTH = 16,
    parameter SIZE  = 4
)(
    input  logic clk,
    input  logic rst_n,

    output logic                        o_a_rdy,
    input  logic                        i_a_vld,
    input  logic                        i_b_vld,
    input  logic [SIZE-1:0][WIDTH-1:0]  i_ab,

    input  logic                        i_c_rdy,
    output logic                        o_c_vld,
    output logic [SIZE-1:0][WIDTH-1:0]  o_c
);

logic [$clog2(OUT_FIFO_SIZE+1)-1:0] credit_counter;

logic a_fire;
logic c_fire;

logic sa_c_vld;
logic [WIDTH*SIZE-1:0] sa_c;
logic fifo_empty;

assign a_fire = i_a_vld && o_a_rdy;
assign c_fire = o_c_vld && i_c_rdy;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        credit_counter <= OUT_FIFO_SIZE;
    end else if (a_fire && c_fire) begin
        credit_counter <= credit_counter;
    end else if (a_fire) begin
        credit_counter <= credit_counter - 1;
    end else if (c_fire) begin
        credit_counter <= credit_counter + 1;
    end
end

assign o_a_rdy = (credit_counter != 0) || (credit_counter == 0 && c_fire);

sa_top #(
    .WIDTH(WIDTH),
    .SIZE (SIZE)
) u_sa_top (
    .clk    (clk),
    .rst_n  (rst_n),

    .i_a_vld(a_fire),
    .i_b_vld(i_b_vld),

    .i_ab   (i_ab),

    .o_c_vld(sa_c_vld),
    .o_c    (sa_c)
);

fifo #(
    .WIDTH(WIDTH*SIZE),
    .DEPTH(OUT_FIFO_SIZE)
 ) fifo (
    .clk      (clk),
    .rst_n    (rst_n),
    .i_wr_vld (sa_c_vld),
    .i_wr_data(sa_c),

    .i_rd_en  (c_fire),
    .o_rd_data(o_c),

    .o_full   (),
    .o_empty  (fifo_empty)
);

assign o_c_vld = !fifo_empty;

endmodule
