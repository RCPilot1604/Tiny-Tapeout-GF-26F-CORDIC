module pipeline #(parameter STAGES = 8, parameter DATA_WIDTH = 12)(
    input clk,
    input rst,
    input start,
    input [11:0] input_x,
    input [11:0] input_y,
    input [11:0] input_z,
    output [11:0] result_x,
    output [11:0] result_y,
    output [11:0] result_z,
    output reg done
);
    // intermediate register stages for x, y, z
    wire [11:0] stage_x [0:STAGES-1];
    wire [11:0] stage_y [0:STAGES-1];
    wire [11:0] stage_z [0:STAGES-1];
    // control logic register stages (done signal)
    wire [STAGES-1:0] stage_done;

    function signed [11:0] arctan_lut;
        input [2:0] stage;
        begin
            case (stage)
                3'd0: arctan_lut = 12'sd1024;
                3'd1: arctan_lut = 12'sd605;
                3'd2: arctan_lut = 12'sd319;
                3'd3: arctan_lut = 12'sd162;
                3'd4: arctan_lut = 12'sd81;
                3'd5: arctan_lut = 12'sd41;
                3'd6: arctan_lut = 12'sd20;
                3'd7: arctan_lut = 12'sd10;
                default: arctan_lut = 12'sd0;
            endcase
        end
    endfunction

    // Stage 0: Load inputs
    assign stage_x[0] = input_x;
    assign stage_y[0] = input_y;
    assign stage_z[0] = input_z;
    // Stage 1 to STAGES-1: Perform CORDIC iterations
    for (genvar i = 1; i < STAGES; i = i + 1) begin : pipeline_stages
        always @(posedge clk or posedge rst) begin
            stage_alu pipeline_alu_x (
                .select(stage_z[i-1][DATA_WIDTH-1]), // Use the MSB of stage_z as the select signal (isNegative)
                .input_a(stage_x[i-1]),
                .input_b(stage_y[i-1]),
                .result(stage_x[i])
            );
            stage_alu pipeline_alu_y (
                .select(~stage_z[i-1][DATA_WIDTH-1]), // Use the inverted MSB of stage_z as the select signal (isNegative)
                .input_a(stage_y[i-1]),
                .input_b(stage_x[i-1]),
                .result(stage_y[i])
            );
            stage_alu pipeline_alu_z (
                .select(stage_z[i-1][DATA_WIDTH-1]), // Use the MSB of stage_z as the select signal (isNegative)
                .input_a(stage_z[i-1]),
                .input_b(arctan_lut(i-1)), // Use the arctan LUT for the  previous stage
                .result(stage_z[i])
            );
        end
    end
    // stages done signal
    assign stage_done[0] = start;
    for (genvar i = 1; i < STAGES; i = i + 1) begin : done_stages
        always @(posedge clk or posedge rst) begin
            if (rst) begin
                stage_done[i] <= 1'b0;
            end else begin
                stage_done[i] <= stage_done[i-1];
            end
        end
    end
    // Finally, assign the results to the output registers
    assign result_x = stage_x[STAGES-1];
    assign result_y = stage_y[STAGES-1];
    assign result_z = stage_z[STAGES-1];
endmodule