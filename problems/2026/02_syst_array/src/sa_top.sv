module sa_top #(
    parameter WIDTH = 16,
    parameter SIZE  = 4
)(
    input  logic clk,
    input  logic rst_n,

    input  logic                        i_b_start,

    input  logic                        i_ab_vld,
    input  logic [SIZE-1:0][WIDTH-1:0]  i_ab,

    output logic                        o_c_vld,
    output logic [SIZE-1:0][WIDTH-1:0]  o_c
);

logic             sa_a_vld [SIZE];
logic [WIDTH-1:0] sa_ab    [SIZE];

logic [SIZE-1:0] b_column_we;
logic [SIZE-1:0] sa_b_we;

logic             sa_c_vld [SIZE];
logic [WIDTH-1:0] sa_c     [SIZE];

assign b_column_we[0] = i_b_start;

generate
for (genvar i = 1; i < SIZE; i = i + 1) begin : gen_b_column_we_reg
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            b_column_we[i] <= 1'b0;
        end else if (i_ab_vld) begin
            b_column_we[i] <= b_column_we[i-1];
        end
    end
end
endgenerate

logic a_vld;
assign a_vld = i_ab_vld && !(|b_column_we);

generate
for (genvar i = 0; i < SIZE; i = i + 1) begin : gen_in_regs
    sr #(
        .WIDTH(WIDTH),
        .DEPTH(i)
     ) u_sr_input (
        .clk   (clk),
        .rst_n (rst_n),
        .i_vld (a_vld),
        .i_data(i_ab[i]),
        .o_vld (sa_a_vld[i]),
        .o_data(sa_ab[i])
    );
end
endgenerate

generate
for (genvar i = 0; i < SIZE; i = i + 1) begin : gen_b_we_regs
    sr #(
        .WIDTH(0),
        .DEPTH(i)
     ) u_sr_b_we (
        .clk   (clk),
        .rst_n (rst_n),
        .i_vld (i_ab_vld && b_column_we[SIZE-i-1]),
        .i_data(),
        .o_vld (sa_b_we[i]),
        .o_data()
    );
end
endgenerate

sa_core #(
    .WIDTH(WIDTH),
    .SIZE (SIZE)
 ) sa_core (
    .clk    (clk),
    .rst_n  (rst_n),
    .i_a_vld(sa_a_vld),
    .i_ab   (sa_ab),
    .i_b_we (sa_b_we),
    .o_c_vld(sa_c_vld),
    .o_c    (sa_c)
);

generate
for (genvar i = 0; i < SIZE; i = i + 1) begin : gen_out_regs
    sr #(
        .WIDTH(WIDTH),
        .DEPTH(SIZE-i-1)
     ) u_sr_input (
        .clk   (clk),
        .rst_n (rst_n),
        .i_vld (),
        .i_data(sa_c[i]),
        .o_vld (),
        .o_data(o_c[i])
    );
end
endgenerate

assign o_c_vld = sa_c_vld[SIZE-1];

endmodule
