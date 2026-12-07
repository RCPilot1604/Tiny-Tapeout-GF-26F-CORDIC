module output_mux #(parameter DATA_WIDTH = 12)(
    input [DATA_WIDTH-1:0] input_x,
    input [DATA_WIDTH-1:0] input_y,
    input [DATA_WIDTH-1:0] input_z,
    input [1:0] select, // 2-bit select signal to choose between x, y, z
    output reg [DATA_WIDTH-1:0] output_data
);
    always_comb begin
        case (select)
            2'b00: output_data = input_x; // Select x
            2'b01: output_data = input_y; // Select y
            2'b10: output_data = input_z; // Select z
            default: output_data = {DATA_WIDTH{1'b0}}; // Default to zero if invalid select
        endcase
    end;
endmodule