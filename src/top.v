// SPDX-License-Identifier: Apache-2.0

`default_nettype none

module tt_um_rcpilot1604_cordic (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    localparam [2:0] READ = 3'b101;

    wire reset = ~rst_n;
    wire [2:0] command = uio_in[2:0];
    wire [1:0] decoded_load;
    wire start_command;
    wire pipeline_done;
    wire busy;
    reg result_ready;

    // The operand registers can be refilled as soon as a START consumes them.
    // Older vectors continue through their own pipeline registers.
    wire [1:0] operand_load = ena ? decoded_load : 2'b00;
    reg [2:0] loaded;
    wire launch = ena && start_command && (&loaded);

    controller command_decoder (
        .control_in(command), .parser_select(decoded_load), .start(start_command)
    );

    wire signed [11:0] x, y, z;
    input_parser operands (
        .clk(clk), .rst(reset), .data_in(ui_in), .select(operand_load),
        .parsed_x(x), .parsed_y(y), .parsed_z(z)
    );

    wire [11:0] result_x, result_y, result_z;
    pipeline rotation_pipeline (
        .clk(clk), .rst(reset), .start(launch),
        .input_x(x), .input_y(y), .input_z(z),
        .result_x(result_x), .result_y(result_y), .result_z(result_z),
        .done(pipeline_done), .busy(busy)
    );

    always @(posedge clk) begin
        if (reset) begin
            loaded <= 3'b000;
            result_ready <= 1'b0;
        end else begin
            // Remember whether readback has been initialized. DONE itself
            // follows the core valid bit on the cycle the result arrives.
            if (pipeline_done)
                result_ready <= 1'b1;

            if (launch) begin
                loaded <= 3'b000;
            end else begin
                // START with missing operands leaves both the partial loads
                // and any previous result available for the host.
                case (operand_load)
                    2'b01: loaded[0] <= 1'b1;
                    2'b10: loaded[1] <= 1'b1;
                    2'b11: loaded[2] <= 1'b1;
                    default: ;
                endcase
            end
        end
    end

    wire [7:0] result_byte;
    output_reader readback (
        .result_x(result_x), .result_y(result_y), .result_z(result_z),
        .select(ui_in[1:0]), .output_data(result_byte)
    );

    // During READ, ui_in[1:0] selects X low, X high, Y low or Y high.
    // Read all four bytes before the next DONE replaces the result.
    assign uo_out = (ena && (result_ready || pipeline_done) && (command == READ))
                    ? result_byte : 8'b0;
    assign uio_out = {2'b00, busy, pipeline_done, 4'b0000};
    assign uio_oe = 8'b0011_0000;

    wire _unused = &{uio_in[7:3], 1'b0};
endmodule

`default_nettype wire
