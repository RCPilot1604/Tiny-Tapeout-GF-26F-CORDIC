module input_parser #(parameter INPUT_WIDTH = 8, parameter OUTPUT_WIDTH = 12)(
    input clk,
    input rst,
    input [INPUT_WIDTH-1:0] data_in,
    input [1:0] select, // 01 - X, 10 - Y, 11 - Z
    output [OUTPUT_WIDTH-1:0] parsed_x,
    output [OUTPUT_WIDTH-1:0] parsed_y,
    output [OUTPUT_WIDTH-1:0] parsed_z
);
    always_comb begin
        case (select)
            2'b01: begin
                parsed_x = data_in;
            end
            2'b10: begin
                parsed_y = data_in;
            end
            2'b11: begin
                parsed_z = data_in;
            end
            default: begin
                parsed_x = 0;
                parsed_y = 0;
                parsed_z = 0;
            end
        endcase
    end
endmodule