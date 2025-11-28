(* altera_attribute = "-name DSP_BLOCK_BALANCING LOGIC_ELEMENTS; -name AUTO_DSP_RECOGNITION OFF" *)
module picorv32_pcpi_crypto (
    input clk, resetn,

    input               pcpi_valid,
    input        [31:0] pcpi_insn,
    input        [31:0] pcpi_rs1,
    input        [31:0] pcpi_rs2,
    output reg          pcpi_wr,
    output reg   [31:0] pcpi_rd,
    output reg          pcpi_wait,
    output reg          pcpi_ready
);
    wire [11:0] pcpi_rs1_12 = pcpi_rs1[11:0];
    wire [11:0] pcpi_rs2_12 = pcpi_rs2[11:0];

    localparam [11:0] prime = 12'd3329;
    wire [12:0] Q13 = {1'b0, prime};
    localparam [11:0] inverse_negative_prime = 12'd3327;

    wire [6:0] opcode = pcpi_insn[6:0];
    wire [2:0] funct3 = pcpi_insn[14:12];
    wire [6:0] funct7 = pcpi_insn[31:25];

    localparam [6:0] OPC_CUSTOM0 = 7'b0001011;
    localparam [6:0] F7_MODQ = 7'b0000010;

    localparam [2:0] F3_XADDQ = 3'b100;
    localparam [2:0] F3_XSUBQ = 3'b101;
    localparam [2:0] F3_XMULQ = 3'b110;
    

    wire dec_hit =  pcpi_valid && (opcode == OPC_CUSTOM0) && (funct7 == F7_MODQ);
    reg running_insn;

    wire is_xaddq =  (funct3 == F3_XADDQ);
    wire is_xsubq =  (funct3 == F3_XSUBQ);
    wire is_xmulq =  (funct3 == F3_XMULQ);
    wire is_valid_insn = dec_hit && (is_xaddq || is_xsubq || is_xmulq);
    

    wire [12:0] sum = pcpi_rs1_12 + pcpi_rs2_12;
    wire [12:0] sum_minus_prime = sum - Q13;
    wire [11:0] xaddq_result = sum_minus_prime + ({13{sum_minus_prime[12]}} & Q13);

    wire [12:0] diff = pcpi_rs1_12 - pcpi_rs2_12;
    wire [11:0] xsubq_result = diff + ({13{diff[12]}} & Q13);


    (* multstyle = "logic" *) wire [23:0] t = pcpi_rs1_12 * pcpi_rs2_12;
    wire [23:0] t = pcpi_rs1_12 * pcpi_rs2_12;
    (* multstyle = "logic" *) wire [27:0] m_full = ( ({12'd0, t[15:0]} * inverse_negative_prime) );
    wire [27:0] m_full = ( ({12'd0, t[15:0]} * inverse_negative_prime) );
    wire [15:0] m = m_full[15:0];
    (* multstyle = "logic" *) wire [27:0] mq = {12'd0, m} * prime;
    wire [27:0] mq = {12'd0, m} * prime;
    wire [28:0] sum_w = {5'd0, t} + {1'b0, mq};
    wire [12:0] u = sum_w[28:16];
    wire [12:0] u_minus_q = u-Q13;
    wire [11:0] xmulq_result = u_minus_q + ({13{u_minus_q[12]}} & Q13);

    wire [11:0] result = is_xaddq ? xaddq_result         : 
                         is_xsubq ? xsubq_result         : 
                         is_xmulq ? xmulq_result         :
                         11'b0;


    always @(posedge clk or negedge resetn) begin
        
        if (!resetn) begin
        running_insn <= 1'b0;
        pcpi_wait    <= 1'b0;
        pcpi_ready   <= 1'b0;
        pcpi_wr      <= 1'b0;
        pcpi_rd      <= 32'b0;
        end else begin
            pcpi_wait  <= 1'b0;
            pcpi_ready <= 1'b0;
            pcpi_wr    <= 1'b0;

            if(pcpi_valid && is_valid_insn && !running_insn) begin
                running_insn <= 1;
                pcpi_rd    <= result;
                pcpi_ready <= 1'b1;
                pcpi_wr    <= 1'b1;       
            end 
            if(!pcpi_valid) begin
                running_insn <= 1'b0;
            end
        end
    end

endmodule

