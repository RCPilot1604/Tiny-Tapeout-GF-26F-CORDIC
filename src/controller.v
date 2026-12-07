module controller #(parameter DATA_WIDTH = 12)(
    input [2:0] control_in, // 3 bit signal from the external uC
    //  000 - IDLE, 001 - LOAD_X, 010 - LOAD_Y, 011 - LOAD_Z (ANGLE), 100 - START, 101 - READ
    output [1:0] parser_select, // 2 bit signal to select which input to parse (01 - X, 10 - Y, 11 - Z)
    output start
);
    assign parser_select = control_in[1:0]; // Use the lower 2 bits of control_in to select the parser input
    assign start = (control_in == 3'b100) ? 1'b1 : 1'b0; // Start signal is high when control_in is 100 (START)
endmodule