module controller #(parameter DATA_WIDTH = 12)(
    input [2:0] control_in, // 3 bit signal from the external uC
    //  000 - IDLE, 001 - LOAD_X, 010 - LOAD_Y, 011 - LOAD_Z (ANGLE), 100 - START, 101 - READ
    output [1:0] parser_select, // 2 bit signal to select which input to parse (01 - X, 10 - Y, 11 - Z)
    output start
);
    // Only LOAD_X, LOAD_Y and LOAD_Z may write the parser. In particular,
    // READ (101) has the same low bits as LOAD_X (001).
    assign parser_select = control_in[2] ? 2'b00 : control_in[1:0];
    assign start = (control_in == 3'b100);
endmodule
