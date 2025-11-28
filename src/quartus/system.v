`timescale 1ns/1ps

module system (
    input  wire        clk,
    input  wire        resetn,
    input  wire        op_trigger,      
    output wire        op_busy,
    output wire        op_done,
    output wire        op_booting,

    output wire [31:0] avm_address,
    output wire [31:0] avm_writedata,
    output wire        avm_write,
    input  wire        avm_waitrequest,
    output wire        avm_read,
    input  wire [31:0] avm_readdata,
    output reg  [63:0] cycle_counter

);

    reg wr_in_tx, rd_in_tx; 
    reg mem_ready;
    reg [31:0] mem_rdata;
	wire [31:0] mem_addr, mem_la_addr, mem_la_wdata, mem_wdata;
	wire [3:0] mem_wstrb, mem_la_wstrb;
	wire trap, mem_valid, mem_instr, mem_la_read, mem_la_write;
    reg trap_r;
    
    wire        pcpi_valid, pcpi_wr, pcpi_wait, pcpi_ready;
    wire [31:0] pcpi_insn, pcpi_rs1, pcpi_rs2, pcpi_rd;  


    wire has_write = |mem_wstrb; 

    wire cpu_resetn;
    

    reg        writing;
    reg [9:0]  idx;
    reg [31:0] avm_writedata_reg;
    reg [31:0] avm_address_reg;
    reg        avm_write_reg;

    wire [31:0] ram_rdata;

    assign avm_writedata = op_booting ? avm_writedata_reg : mem_wdata;
    assign avm_address   = op_booting ? avm_address_reg   : mem_addr;
    assign avm_write     = op_booting ? avm_write_reg     : op_busy && mem_valid && has_write;
    assign avm_read      = op_busy && mem_valid && !has_write;


    assign cpu_resetn = resetn & op_busy;

    wire op_trigger_comb;

    
    reg task_finished_reg;

    assign op_trigger_comb = (op_trigger && !(op_booting && op_busy)) || task_finished_reg;   


    op_fsm_avm_writer fsm_inst (
        .clk            (clk),
        .resetn         (resetn),
        .op_trigger     (op_trigger_comb),
        .op_busy        (op_busy),
        .op_done        (op_done),
        .op_booting     (op_booting)
    );

    // ------------------------------------------------------------
    // 3. PicoRV32
    // ------------------------------------------------------------
    // picorv32 #(
    //     .ENABLE_PCPI(0),
    //     .ENABLE_MUL(1),
    //     .ENABLE_FAST_MUL(0),
    //     .ENABLE_DIV(0),
    //     .PROGADDR_RESET(32'h 0000_0000)
    // ) cpu (
	// 	.clk         (clk         ),
	// 	.resetn      (cpu_resetn  ),
	// 	.trap        (trap        ),
	// 	.mem_valid   (mem_valid   ),
	// 	.mem_instr   (mem_instr   ),
	// 	.mem_ready   (mem_ready),
	// 	.mem_addr    (mem_addr    ),
	// 	.mem_wdata   (mem_wdata   ),
	// 	.mem_wstrb   (mem_wstrb   ),
	// 	.mem_rdata   (mem_rdata   ),
	// 	.mem_la_read (mem_la_read ),
	// 	.mem_la_write(mem_la_write),
	// 	.mem_la_addr (mem_la_addr ),
	// 	.mem_la_wdata(mem_la_wdata),
	// 	.mem_la_wstrb(mem_la_wstrb),
    //     .irq(32'b0),
    //     .eoi()
    // );

    picorv32 #(
        .ENABLE_PCPI(1),
        .ENABLE_MUL(0),
        .ENABLE_FAST_MUL(0),
        .ENABLE_DIV(0),
        .PROGADDR_RESET(32'h 0000_0000)
    ) cpu (
		.clk         (clk         ),
		.resetn      (cpu_resetn  ),
		.trap        (trap        ),
		.mem_valid   (mem_valid   ),
		.mem_instr   (mem_instr   ),
		.mem_ready   (mem_ready),
		.mem_addr    (mem_addr    ),
		.mem_wdata   (mem_wdata   ),
		.mem_wstrb   (mem_wstrb   ),
		.mem_rdata   (mem_rdata   ),
		.mem_la_read (mem_la_read ),
		.mem_la_write(mem_la_write),
		.mem_la_addr (mem_la_addr ),
		.mem_la_wdata(mem_la_wdata),
		.mem_la_wstrb(mem_la_wstrb),
        .pcpi_valid(pcpi_valid),
        .pcpi_insn(pcpi_insn),
        .pcpi_rs1 (pcpi_rs1),
        .pcpi_rs2 (pcpi_rs2),
        .pcpi_wr  (pcpi_wr),
        .pcpi_rd  (pcpi_rd),
        .pcpi_wait(pcpi_wait),
        .pcpi_ready(pcpi_ready),
        .irq(32'b0),
        .eoi()
    );

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            mem_ready   <= 1'b0;
            mem_rdata   <= 32'b0;
            wr_in_tx     <= 1'b0;
            rd_in_tx     <= 1'b0;
        end else if (op_busy) begin
            mem_ready <= 1'b0;
            if (avm_write)begin
                if (!wr_in_tx) wr_in_tx <= 1'b1;
                if (wr_in_tx && !avm_waitrequest) begin
                    mem_ready <= 1'b1;
                    wr_in_tx  <= 1'b0; 
                end
            end else begin
                wr_in_tx <= 1'b0;
            end

            if (avm_read) begin
                if (!rd_in_tx) rd_in_tx <= 1'b1;

                if (rd_in_tx && !avm_waitrequest) begin
                    mem_rdata  <= avm_readdata; 
                    mem_ready  <= 1'b1;        
                    rd_in_tx     <= 1'b0; 
                end
            end 
        end else begin
            mem_ready   <= 1'b0;

            wr_in_tx <= 1'b0;
            rd_in_tx <= 1'b0;
        end
    end

    picorv32_pcpi_crypto crypto (
        .clk(clk),
        .resetn(resetn),
        .pcpi_valid(pcpi_valid),
        .pcpi_insn(pcpi_insn),
        .pcpi_rs1(pcpi_rs1),
        .pcpi_rs2(pcpi_rs2),
        .pcpi_wr(pcpi_wr),
        .pcpi_rd(pcpi_rd),
        .pcpi_wait(pcpi_wait),
        .pcpi_ready(pcpi_ready)
    );

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            cycle_counter <= 64'd0;
        end
        else if (!op_busy && !op_done) begin
            cycle_counter <= 64'd0;
        end
        else if (op_busy) begin
            cycle_counter <= cycle_counter + 64'd1;
        end
    end


	always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            avm_write_reg <= 1'b0;
            avm_address_reg <= 32'b0;
            avm_writedata_reg   <= 32'b0;
            idx <= 10'b0;
            trap_r <= 1'b0;
            writing <= 1'b0;
            task_finished_reg <= 1'b0;

        end else if(op_busy && trap && !trap_r) begin
            task_finished_reg <= 1'b1;
            trap_r <= trap;

        end else if (op_booting) begin
            task_finished_reg <= 0;
            if (!writing) begin
                if(idx == 10'd1023) begin 
                    task_finished_reg <= 1; 
                end
                avm_write_reg     <= 1'b1;
                avm_writedata_reg <= ram_rdata;
                writing           <= 1'b1;
                idx               <= idx + 10'd1;
            end else if (!avm_waitrequest) begin
                avm_write_reg     <= 1'b0;
                writing           <= 1'b0;
                avm_address_reg   <= avm_address_reg + 32'd4;
            end
        end else begin
            task_finished_reg <= 1'b0;
            writing           <= 1'b0;
            avm_address_reg   <= 32'd0;
            avm_write_reg     <= 1'b0;
            idx               <= 10'd0;
            if(!trap && trap_r) begin trap_r <= 1'b0; end
        end
    end

    
    ram pico_memory(
    .rdata(ram_rdata),
    .wdata(),
    .write_address(12'b0), 
    .read_address(idx),
    .we(1'b0),
    .clk(clk)
    );


endmodule
