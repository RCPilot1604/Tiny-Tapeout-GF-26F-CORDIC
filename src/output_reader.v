module output_mux #(parameter DATA_WIDTH = 12, parameter OUTPUT_WIDTH = 8)(
    input [DATA_WIDTH-1:0] result_x,
    input [DATA_WIDTH-1:0] result_y,
    input [DATA_WIDTH-1:0] result_z,
    input [1:0] select,
    output reg [OUTPUT_WIDTH-1:0] output_data
);
    wire [DATA_WIDTH*3-1:0] concatenated_data;
    assign concatenated_data = {result_x, result_y, result_z}; // Concatenate
    always_comb begin
        case (select)
            2'b00: output_data = concatenated_data[OUTPUT_WIDTH-1:0]; // Select first byte
            2'b01: output_data = concatenated_data[2*OUTPUT_WIDTH-1:OUTPUT_WIDTH]; // Select second byte
            2'b10: output_data = concatenated_data[3*OUTPUT_WIDTH-1:2*OUTPUT_WIDTH]; // Select third byte
            default: output_data = {OUTPUT_WIDTH{1'b0}}; // Default to zero if invalid select
        endcase
    end;
endmodule