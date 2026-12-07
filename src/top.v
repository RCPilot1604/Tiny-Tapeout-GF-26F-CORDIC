// SPDX-License-Identifier: Apache-2.0

`default_nettype none

module tt_um_rcpilot1604_cordic (
    input  wire [7:0] ui_in, // 8 bits of input data from the host
    output wire [7:0] uo_out, // 8 bits of output data from the host, total 24 bits (12 bits for X and 12 bits for Y), split over 3 bytes
    input  wire [7:0] uio_in, // uio_in[2:0] is the command: 000 - IDLE, 001 - LOAD_X, 010 - LOAD_Y, 011 - LOAD_Z (ANGLE), 100 - START, 101 - READ
    output wire [7:0] uio_out, // uio_out[5] is busy, uio_out[4] is done, uio_out[3:0] are unused (because uio_in[2:0] is already used)
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    wire reset = ~rst_n;
    wire [2:0] command = uio_in[2:0];
    wire [1:0] decoded_load;
    wire start_command;
    wire pipeline_done;
    wire busy;

    // The operand registers can be refilled as soon as a START consumes them.
    // Older vectors continue through their own pipeline registers.
    wire [1:0] operand_load = ena ? decoded_load : 2'b00;
    reg [2:0] loaded;
    // This prevents START from launching before all the operands are loaded.
    wire launch = ena && start_command && (&loaded);

    controller command_decoder (
        .control_in(command), // command from the MCU
        .parser_select(decoded_load), // internal signal to the parser (select intermediate reg for operand storage X/Y/Z)
        .start(start_command) // start signal
    );

    wire signed [11:0] x, y, z;
    input_parser operands ( //parser is a clocked module... 1 clk needed to load each operand
        .clk(clk),
        .rst(reset),
        .data_in(ui_in),
        .select(operand_load),
        .parsed_x(x),
        .parsed_y(y),
        .parsed_z(z)
    );

    wire [11:0] result_x, result_y, result_z;
    pipeline rotation_pipeline ( // the first stage "stage[0]" of the pipeline is combinational, so the first FF is in the parser
        .clk(clk),
        .rst(reset),
        .start(launch),
        .input_x(x),
        .input_y(y),
        .input_z(z),
        .result_x(result_x),
        .result_y(result_y),
        .result_z(result_z),
        .done(pipeline_done),
        .busy(busy)
    );

    always @(posedge clk) begin
        if (reset) begin
            loaded <= 3'b000;
        end else begin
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
        .result_x(result_x),
        .result_y(result_y),
        .select(ui_in[1:0]),
        .output_data(result_byte)
    );

    // ui_in[1:0] continuously selects a byte of {Y[11:0], X[11:0]}.
    // Read after DONE and finish all three bytes before the next result.
    assign uo_out = result_byte;
    assign uio_out = {2'b00, busy, pipeline_done, 4'b0000};
    assign uio_oe = 8'b0011_0000;

    wire _unused = &{uio_in[7:3], result_z, 1'b0};
endmodule

`default_nettype wire
