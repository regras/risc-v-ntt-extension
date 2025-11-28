`timescale 1 ns / 1 ps

module system (
	input            clk,
	input            resetn,
	output           trap,
	output reg [7:0] out_byte,
	output reg       out_byte_en
);
    initial begin
        mem_ready   = 0;
        out_byte_en = 0;
        out_byte    = 8'd0;
        m_read_en   = 0;
        m_read_data = 32'd0;
    end
	parameter FAST_MEMORY = 0;
	parameter ENABLE_PCPI = 1;
	parameter ENABLE_MUL = 0;
	parameter MEM_SIZE = 4096;

	wire mem_valid;
	wire mem_instr;
	reg mem_ready;
	wire [31:0] mem_addr;
	wire [31:0] mem_wdata;
	wire [3:0] mem_wstrb;
	reg [31:0] mem_rdata;

	wire mem_la_read;
	wire mem_la_write;

	wire [31:0] mem_la_addr;
	wire [31:0] mem_la_wdata;
	wire [3:0] mem_la_wstrb;
    wire        pcpi_valid;
    wire [31:0] pcpi_insn;
    wire [31:0] pcpi_rs1;
    wire [31:0] pcpi_rs2;
    wire        pcpi_wr;
    wire [31:0] pcpi_rd;
    wire        pcpi_wait;
    wire        pcpi_ready;

	picorv32 #(
        .ENABLE_PCPI(ENABLE_PCPI),
        .ENABLE_MUL(ENABLE_MUL),
        .ENABLE_FAST_MUL(0),
        .ENABLE_DIV(0)
    ) picorv32_core (
		.clk         (clk         ),
		.resetn      (resetn      ),
		.trap        (trap        ),
		.mem_valid   (mem_valid   ),
		.mem_instr   (mem_instr   ),
		.mem_ready   (mem_ready   ),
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

	reg [31:0] memory [0:MEM_SIZE-1];
	initial $readmemh("firmware.hex", memory);

	reg [31:0] m_read_data;
	reg m_read_en;

	generate if (FAST_MEMORY) begin
		always @(posedge clk) begin
		  mem_ready  <= 1;
		  out_byte_en <= 0;
		  mem_rdata  <= memory[mem_la_addr >> 2];

		  if(trap) begin
				$display("[DBG] Trap acionada %0t ", $time);
		  end
		  
		  if (mem_la_write) begin
		    $display("[DBG] WRITE la_addr=%h la_wdata=0x%h la_wdata=%d la_wstrb=%b @ %0t",
			     mem_la_addr, mem_la_wdata, mem_la_wdata ,mem_la_wstrb, $time);
		  end


		  if (mem_la_write && (mem_la_addr >> 2) < MEM_SIZE) begin
		    if (mem_la_wstrb[0]) memory[mem_la_addr >> 2][ 7: 0] <= mem_la_wdata[ 7: 0];
		    if (mem_la_wstrb[1]) memory[mem_la_addr >> 2][15: 8] <= mem_la_wdata[15: 8];
		    if (mem_la_wstrb[2]) memory[mem_la_addr >> 2][23:16] <= mem_la_wdata[23:16];
		    if (mem_la_wstrb[3]) memory[mem_la_addr >> 2][31:24] <= mem_la_wdata[31:24];
		  end
		  else if (mem_la_write && mem_la_addr == 32'h1000_0000) begin
		    out_byte_en <= 1'b1;
		    out_byte    <= mem_la_wdata[7:0];
		    $display("[UART] %c (0x%02x) @ %0t", mem_la_wdata[7:0], mem_la_wdata[7:0], $time);
		  end
		end
	end else begin
		always @(posedge clk) begin
			if (mem_valid && |mem_wstrb) begin
				$display("[DBG-SLOW] WRITE addr=%h wdata=0x%h wdata=%d wstrb=%b @ %0t",
						mem_addr, mem_wdata, mem_wdata, mem_wstrb, $time);
			end
			m_read_en <= 0;
			mem_ready <= mem_valid && !mem_ready && m_read_en;

			m_read_data <= memory[mem_addr >> 2];
			mem_rdata <= m_read_data;

			out_byte_en <= 0;

			(* parallel_case *)
			case (1)
				mem_valid && !mem_ready && !mem_wstrb && (mem_addr >> 2) < MEM_SIZE: begin
					m_read_en <= 1;
				end
				mem_valid && !mem_ready && |mem_wstrb && (mem_addr >> 2) < MEM_SIZE: begin
					if (mem_wstrb[0]) memory[mem_addr >> 2][ 7: 0] <= mem_wdata[ 7: 0];
					if (mem_wstrb[1]) memory[mem_addr >> 2][15: 8] <= mem_wdata[15: 8];
					if (mem_wstrb[2]) memory[mem_addr >> 2][23:16] <= mem_wdata[23:16];
					if (mem_wstrb[3]) memory[mem_addr >> 2][31:24] <= mem_wdata[31:24];
					mem_ready <= 1;
				end
				mem_valid && !mem_ready && |mem_wstrb && mem_addr == 32'h1000_0000: begin
					out_byte_en <= 1;
					out_byte <= mem_wdata[31:0];
					mem_ready <= 1;
				end
			endcase
		end
	end endgenerate
endmodule
