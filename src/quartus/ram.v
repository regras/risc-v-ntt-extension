module ram(
   output reg [31:0] rdata,
   input [31:0] wdata,
   input [11:0] write_address, read_address,
   input we, clk
);
   reg [31:0] mem [0:4095];

   initial begin
	    $readmemh("firmware.hex", mem);
    end

   always @ (posedge clk) begin
      if (we)
         mem[write_address] <= wdata;
      rdata <= mem[read_address];
   end
endmodule