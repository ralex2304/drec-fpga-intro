module sr #(
    parameter WIDTH = 16,
    parameter DEPTH = 4
)(
    input  logic clk,
    input  logic rst_n,

    input  logic             i_vld,
    input  logic [WIDTH-1:0] i_data,

    output logic             o_vld,
    output logic [WIDTH-1:0] o_data
);

logic vld [DEPTH+1];
logic [WIDTH-1:0] data [DEPTH+1];

assign vld[0]  = i_vld;
assign data[0] = i_data;

generate
for (genvar i = 1; i < DEPTH + 1; i = i + 1) begin : gen_regs
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vld[i] <= 1'b0;
        end else begin
            vld[i] <= vld[i-1];
        end
    end

    always_ff @(posedge clk) begin
        data[i] <= data[i-1];
    end
end
endgenerate

assign o_vld  = vld[DEPTH];
assign o_data = data[DEPTH];

endmodule
