module output_reader #(parameter DATA_WIDTH = 12, parameter OUTPUT_WIDTH = 8)(
    input [DATA_WIDTH-1:0] result_x,
    input [DATA_WIDTH-1:0] result_y,
    input [DATA_WIDTH-1:0] result_z,
    input [1:0] select,
    output [OUTPUT_WIDTH-1:0] output_data
);
    wire [DATA_WIDTH-1:0] coordinate;
    wire signed [2*OUTPUT_WIDTH-1:0] readback = $signed(coordinate);

    // The upper selector bit chooses X or Y. The lower bit chooses the
    // byte within that coordinate. Assignment to readback extends its sign.
    output_mux #(.DATA_WIDTH(DATA_WIDTH)) coordinate_mux (
        .input_x(result_x), .input_y(result_y), .input_z(result_z),
        .select({1'b0, select[1]}), .output_data(coordinate)
    );

    assign output_data = select[0] ? readback[2*OUTPUT_WIDTH-1:OUTPUT_WIDTH]
                                   : readback[OUTPUT_WIDTH-1:0];
endmodule
