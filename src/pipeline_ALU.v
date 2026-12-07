module pipeline_alu #(parameter DATA_WIDTH = 12)(
    input select,
    input [DATA_WIDTH-1:0] input_a,
    input [DATA_WIDTH-1:0] input_b,
    output reg [DATA_WIDTH-1:0] result
);
    always_comb begin
        if (select) begin
            result = input_a + input_b; // Addition operation
        end else begin
            result = input_a - input_b; // Subtraction operation
        end
    end;
endmodule;

    