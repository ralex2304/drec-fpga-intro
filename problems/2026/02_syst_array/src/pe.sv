module pe #(
    parameter WIDTH = 16
)(
    input  logic                clk,
    input  logic                rst_n,

    input  logic                i_a_vld,
    input  logic [WIDTH-1:0]    i_a,
    input  logic                i_b_we,
    input  logic                i_c_vld,
    input  logic [WIDTH-1:0]    i_c,

    output logic                o_a_vld,
    output logic                o_b_we,
    output logic [WIDTH-1:0]    o_a,
    output logic                o_c_vld,
    output logic [WIDTH-1:0]    o_c
);

logic [WIDTH-1:0] b, c, mul_res;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        o_a_vld <= 1'b0;
        o_b_we  <= 1'b0;
        o_c_vld <= 1'b0;
    end else begin
        o_a_vld <= i_a_vld;
        o_b_we  <= i_b_we;
        o_c_vld <= i_a_vld && i_c_vld;
    end
end

always_ff @(posedge clk) begin
    o_a <= i_a;
end

always_ff @(posedge clk) begin
    if (i_b_we) begin
        b <= i_a;
    end
end

localparam ELEN = (WIDTH < 64) ? (3 * $clog2(WIDTH) - 7) : (4 * $clog2(WIDTH) - 13);

fp16mul #(
    .XLEN(WIDTH),
    .ELEN(ELEN)
) u_fp16mul (
    .i_a  (i_a),
    .i_b  (b),
    .o_res(mul_res)
);

fp16add #(
    .XLEN(WIDTH),
    .ELEN(ELEN)
) u_fp16add (
    .i_a  (mul_res),
    .i_b  (i_c),
    .o_res(c)
);

always_ff @(posedge clk) begin
    o_c <= c;
end

endmodule

