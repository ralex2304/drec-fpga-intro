module sa_core #(
    parameter WIDTH = 16,
    parameter SIZE  = 4
)(
    input  logic              clk,
    input  logic              rst_n,

    input  logic              i_a_vld   [SIZE],
    input  logic [SIZE-1:0]   i_b_we,
    input  logic [WIDTH-1:0]  i_ab      [SIZE],

    output logic              o_c_vld   [SIZE],
    output logic [WIDTH-1:0]  o_c       [SIZE]
);

logic a_vld [SIZE][SIZE+1];
logic b_we  [SIZE+1][SIZE];
logic c_vld [SIZE+1][SIZE];

logic [WIDTH-1:0] ab [SIZE][SIZE+1];
logic [WIDTH-1:0] c  [SIZE+1][SIZE];

generate
for (genvar i = 0; i < SIZE; i = i + 1) begin : gen_left_inputs
    assign a_vld[i][0] = i_a_vld[i];
    assign ab   [i][0] = i_ab    [i];
end
endgenerate

generate
for (genvar j = 0; j < SIZE; j = j + 1) begin : gen_top_inputs
    assign c    [0][j] = {WIDTH{1'b0}};
    assign b_we [0][j] = i_b_we [j];
end
endgenerate

assign c_vld[0][0] = i_a_vld[0];

generate
for (genvar j = 1; j < SIZE; j = j + 1) begin : gen_top_c_valids
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            c_vld[0][j] <= 1'b0;
        end else begin
            c_vld[0][j] <= c_vld[0][j-1];
        end
    end
end
endgenerate

generate
for (genvar i = 0; i < SIZE; i = i + 1) begin : gen_sa_horizontal
    for (genvar j = 0; j < SIZE; j = j + 1) begin : gen_sa_vertical
        pe #(
            .WIDTH(WIDTH)
         ) u_pe (
            .clk    (clk),
            .rst_n  (rst_n),

            .i_a_vld(a_vld  [i][j]),
            .i_a    (ab     [i][j]),
            .i_b_we (b_we   [i][j]),
            .i_c_vld(c_vld  [i][j]),
            .i_c    (c      [i][j]),

            .o_a_vld(a_vld  [i]  [j+1]),
            .o_b_we (b_we   [i+1][j]),
            .o_a    (ab     [i]  [j+1]),
            .o_c_vld(c_vld  [i+1][j]),
            .o_c    (c      [i+1][j])
        );
    end
end
endgenerate

generate
for (genvar j = 0; j < SIZE; j = j + 1) begin : gen_bottom_outputs
    assign o_c_vld[j] = c_vld[SIZE][j];
    assign o_c    [j] = c    [SIZE][j];
end
endgenerate

endmodule
