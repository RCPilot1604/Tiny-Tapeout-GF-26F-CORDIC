module input_parser #(parameter INPUT_WIDTH = 8, parameter OUTPUT_WIDTH = 12)(
    input clk,
    input rst,
    input [INPUT_WIDTH-1:0] data_in,
    input [1:0] select, // 01 - X, 10 - Y, 11 - Z
    output reg signed [OUTPUT_WIDTH-1:0] parsed_x,
    output reg signed [OUTPUT_WIDTH-1:0] parsed_y,
    output reg signed [OUTPUT_WIDTH-1:0] parsed_z
);
    // The bus carries raw bits. Interpret bit 7 as the two's-complement sign
    // and extend it to the register width before shifting. Extending first
    // keeps the shift from discarding high bits in an 8-bit expression.
    wire signed [OUTPUT_WIDTH-1:0] signed_data = $signed(data_in);

    // The coordinate byte is n/64 and the pipeline coordinate is m/512.
    // Setting m = 8*n preserves the coordinate and gives the CORDIC more
    // fractional precision for its intermediate shifts. +1 maps from 64
    // to 512 and -1 maps from -64 to -512.
    wire signed [OUTPUT_WIDTH-1:0] scaled_coordinate = signed_data <<< 3;

    // The angle byte is n/512 turns and the pipeline angle is m/8192 turns.
    // Setting m = 16*n preserves the angle. +45 degrees maps from 64 to
    // 1024, and -90 degrees maps from -128 to -2048.
    wire signed [OUTPUT_WIDTH-1:0] scaled_angle = signed_data <<< 4;

    // Each load updates one operand. Holding the other two registers lets
    // the host assemble a complete vector and angle over three bus cycles.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            parsed_x <= 0;
            parsed_y <= 0;
            parsed_z <= 0;
        end else begin
            case (select)
                2'b01: parsed_x <= scaled_coordinate;
                2'b10: parsed_y <= scaled_coordinate;
                2'b11: parsed_z <= scaled_angle;
                default: ; // No load this cycle.
            endcase
        end
    end
endmodule
