module output_reader #(parameter DATA_WIDTH = 12, parameter OUTPUT_WIDTH = 8)(
    input [DATA_WIDTH-1:0] result_x,
    input [DATA_WIDTH-1:0] result_y,
    input [1:0] select,
    output [OUTPUT_WIDTH-1:0] output_data
);
    // Send both two's-complement coordinates in a single little-endian word.
    // At 12 bits per coordinate, the middle byte spans both X and Y.
    wire [3*OUTPUT_WIDTH-1:0] packed_result = {result_y, result_x};

    output_mux #(.DATA_WIDTH(OUTPUT_WIDTH)) byte_mux (
        .input_x(packed_result[OUTPUT_WIDTH-1:0]),
        .input_y(packed_result[2*OUTPUT_WIDTH-1:OUTPUT_WIDTH]),
        .input_z(packed_result[3*OUTPUT_WIDTH-1:2*OUTPUT_WIDTH]),
        .select(select), .output_data(output_data)
    );
endmodule
