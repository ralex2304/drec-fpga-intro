`timescale 1ns/1ps

module sa_tb;

localparam WIDTH = 16;
localparam SIZE = 4;

localparam NUM_TESTS = 1000;

bit clk = 1'b0;

always begin
    #1; clk = !clk;
end

bit rst_n = 1'b1;

initial begin
    #1;
    @(posedge clk);
    rst_n <= 1'b0;
    @(posedge clk);
    rst_n <= 1'b1;
end

logic [WIDTH*SIZE-1:0] a_rows [NUM_TESTS*SIZE];
logic [WIDTH*SIZE-1:0] b_cols [NUM_TESTS*SIZE];
logic [WIDTH*SIZE-1:0] c_rows [NUM_TESTS*SIZE];

initial begin
    $readmemh("a.mem", a_rows);
    $readmemh("b.mem", b_cols);
    $readmemh("c.mem", c_rows);
end

logic i_b_start;
logic i_ab_vld; assign i_ab_vld = 1'b1;
logic [WIDTH*SIZE-1:0] i_ab;
logic o_c_vld;
logic [WIDTH*SIZE-1:0] o_c;

logic b_written;
logic [$clog2(NUM_TESTS*SIZE)-1:0] a_row_num, b_col_num, c_row_num;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        b_written <= 1'b0;
    end else if ((a_row_num % SIZE == 0) && (b_col_num % SIZE == 0)) begin
        b_written <= !b_written;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        a_row_num <= '0;
    end else if ((a_row_num % SIZE != 0) || (b_col_num % SIZE == 0 && b_written)) begin
        a_row_num <= a_row_num + 1;
    end
end

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        b_col_num <= '0;
    end else if (b_col_num % SIZE != 0 || (a_row_num % SIZE == 0 && !b_written)) begin
        b_col_num <= b_col_num + 1;
    end
end

assign i_b_start = (b_col_num % SIZE == 0) && (a_row_num % SIZE == 0) && !b_written;

always_comb begin
    if (i_b_start || (b_col_num % SIZE != 0)) begin
        i_ab = b_cols[b_col_num];
    end else begin
        i_ab = a_rows[a_row_num];
    end
end

sa_top #(
    .WIDTH(WIDTH),
    .SIZE (SIZE)
 ) sa_top (
    .clk      (clk),
    .rst_n    (rst_n),
    .i_b_start(i_b_start),
    .i_ab_vld (i_ab_vld),
    .i_ab     (i_ab),
    .o_c_vld  (o_c_vld),
    .o_c      (o_c)
);

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        c_row_num <= '0;
    end else if (c_row_num == NUM_TESTS*SIZE-1) begin
        $display("[PASS]");
        $finish;
    end else if (o_c_vld) begin
        c_row_num <= c_row_num + 1;
    end
end

always_ff @(posedge clk) begin
    if (o_c_vld) begin
        if (o_c !== c_rows[c_row_num]) begin
            $display("[FAIL] c_row_num = %d.", c_row_num);
            $display("Expected %h", c_rows[c_row_num]);
            $display("got      %h", o_c);
        end
    end
end

endmodule
