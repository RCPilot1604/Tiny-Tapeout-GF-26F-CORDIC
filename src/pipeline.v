module pipeline #(parameter STAGES = 8, parameter DATA_WIDTH = 12)(
    input clk,
    input rst,
    input start,
    input [DATA_WIDTH-1:0] input_x,
    input [DATA_WIDTH-1:0] input_y,
    input [DATA_WIDTH-1:0] input_z,
    output [DATA_WIDTH-1:0] result_x,
    output [DATA_WIDTH-1:0] result_y,
    output [DATA_WIDTH-1:0] result_z,
    output done,
    output busy
);
    // Index zero is the input. Each iteration advances to a new register.
    wire signed [DATA_WIDTH-1:0] stage_x [0:STAGES];
    wire signed [DATA_WIDTH-1:0] stage_y [0:STAGES];
    wire signed [DATA_WIDTH-1:0] stage_z [0:STAGES];
    wire [STAGES:0] stage_valid;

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
    // First stage is directly assigned (combinationally) the inputs. The remaining stages are registered.
    // This means stage_?[0] will not be elaborated to a register, but stage_?[1] through stage_?[STAGES] will be.
    assign stage_x[0] = input_x;
    assign stage_y[0] = input_y;
    assign stage_z[0] = input_z;
    assign stage_valid[0] = start; //this is our done flag that propagates through the pipeline

    genvar i;
    generate
        for (i = 0; i < STAGES; i = i + 1) begin : pipeline_stages
            localparam [DATA_WIDTH-1:0] ANGLE = arctan_lut(i);
            wire negative_z = stage_z[i][DATA_WIDTH-1]; // bit to denote if the angle is negative
            // These signed, constant shifts implement multiplication by 2**(-i).
            wire signed [DATA_WIDTH-1:0] x_shift = $signed(stage_x[i]) >>> i;
            wire signed [DATA_WIDTH-1:0] y_shift = $signed(stage_y[i]) >>> i;
            wire [DATA_WIDTH-1:0] next_x, next_y, next_z;
            reg [DATA_WIDTH-1:0] x, y, z;
            reg valid;

            pipeline_alu #(.DATA_WIDTH(DATA_WIDTH)) alu_x (
                .select(negative_z),
                .input_a(stage_x[i]),
                .input_b(y_shift),
                .result(next_x)
            );
            pipeline_alu #(.DATA_WIDTH(DATA_WIDTH)) alu_y (
                .select(~negative_z),
                .input_a(stage_y[i]),
                .input_b(x_shift),
                .result(next_y)
            );
            pipeline_alu #(.DATA_WIDTH(DATA_WIDTH)) alu_z (
                .select(negative_z),
                .input_a(stage_z[i]),
                .input_b(ANGLE),
                .result(next_z)
            );

            always @(posedge clk) begin
                // The final register holds its result across idle cycles so the
                // host can read all three bytes. Earlier stages can free-run.
                if ((i != STAGES - 1) || stage_valid[i]) begin
                    x <= next_x;
                    y <= next_y;
                    z <= next_z;
                end
            end

            // Reset validity. Data in an invalid stage is ignored.
            always @(posedge clk) begin
                if (rst)
                    valid <= 1'b0;
                else
                    valid <= stage_valid[i];
            end

            assign stage_x[i+1] = x;
            assign stage_y[i+1] = y;
            assign stage_z[i+1] = z;
            assign stage_valid[i+1] = valid;
        end

        // A valid input is in flight after its first edge and before DONE.
        if (STAGES > 1) begin : busy_stages
            assign busy = |stage_valid[STAGES-1:1];
        end else begin : single_stage
            assign busy = 1'b0;
        end
    endgenerate

    assign result_x = stage_x[STAGES];
    assign result_y = stage_y[STAGES];
    assign result_z = stage_z[STAGES];
    assign done = stage_valid[STAGES];
endmodule
