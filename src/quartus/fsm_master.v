module op_fsm_avm_writer (
    input         clk,
    input         resetn,

    input         op_trigger,
    output        op_busy,
    output        op_done,
    output        op_booting
);

    parameter BOOTING = 2'b00;
    parameter IDLE    = 2'b01;
    parameter BUSY    = 2'b10;
    parameter DONE    = 2'b11;

    reg [1:0] state, next_state;

    always @(*) begin
        next_state = state;
        case (state)
            BOOTING: if (op_trigger) next_state = IDLE;
            IDLE:    if (op_trigger) next_state = BUSY;
            BUSY:    if (op_trigger) next_state = DONE;
            DONE:    if (op_trigger) next_state = IDLE;
        endcase
    end

    always @(posedge clk or negedge resetn) begin
        if (!resetn)
            state <= BOOTING;
        else
            state <= next_state;
    end

    assign op_booting = (state == BOOTING);
    assign op_busy    = (state == BUSY);
    assign op_done    = (state == DONE);

endmodule