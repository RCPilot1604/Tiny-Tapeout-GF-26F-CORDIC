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
    reg running;
    reg result_ready;

    // The core can accept a vector each clock. The byte-oriented host
    // interface keeps one transaction in flight and one readable result.
    wire busy = running && !pipeline_done;
    wire done = result_ready || pipeline_done;
    wire accept_command = ena && !busy;
    wire [1:0] operand_load = accept_command ? decoded_load : 2'b00;
    reg [2:0] loaded;
    wire launch = accept_command && start_command && (&loaded);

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
        .done(pipeline_done)
    );

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            loaded <= 3'b000;
            running <= 1'b0;
            result_ready <= 1'b0;
        end else begin
            // The core's final stage holds its data. Preserve the one-cycle
            // valid pulse as a sticky status for a host that polls slowly.
            if (pipeline_done) begin
                running <= 1'b0;
                result_ready <= 1'b1;
            end

            if (launch) begin
                loaded <= 3'b000;
                running <= 1'b1;
                result_ready <= 1'b0;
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
    // Readback is combinational and the bytes stay valid until another START.
    assign uo_out = (ena && done && (command == READ)) ? result_byte : 8'b0;
    assign uio_out = {2'b00, busy, done, 4'b0000};
    assign uio_oe = 8'b0011_0000;

    wire _unused = &{uio_in[7:3], 1'b0};
endmodule

`default_nettype wire
