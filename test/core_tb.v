`timescale 1ns / 1ps
`default_nettype none

// A separate RTL harness exposes parser conversion and core throughput
// without the byte-oriented host protocol.
module core_tb;
    reg clk, rst, start;
    reg [7:0] data_in;
    reg [1:0] select;
    wire [11:0] parsed_x, parsed_y, parsed_z;
    reg [11:0] input_x, input_y, input_z;
    wire [11:0] result_x, result_y, result_z;
    wire done;

    input_parser parser (
        .clk(clk), .rst(rst), .data_in(data_in), .select(select),
        .parsed_x(parsed_x), .parsed_y(parsed_y), .parsed_z(parsed_z)
    );

    pipeline rotator (
        .clk(clk), .rst(rst), .start(start),
        .input_x(input_x), .input_y(input_y), .input_z(input_z),
        .result_x(result_x), .result_y(result_y), .result_z(result_z),
        .done(done)
    );
endmodule

`default_nettype wire
