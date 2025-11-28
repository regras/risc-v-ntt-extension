// testSlave.v

`timescale 1 ps / 1 ps

module testSlave (
		input  [7:0]  avs_address,     
		input         avs_read,      
		output [31:0] avs_readdata,   
		input         avs_write,     
		input  [31:0] avs_writedata,   
		output        avs_waitrequest, 
		input         clk,       
		input         resetn,      

		output		  op_trigger,
		input		  op_busy,
		input		  op_done,
		input		  op_booting,
		input [63:0]  cycle_counter
	);

	

	reg 				trigger;	
	reg 	[31:0] 		avs_readdata_reg;
	reg              	waitRequest;
		
	assign avs_readdata    = avs_readdata_reg;
	assign avs_waitrequest = avs_read & waitRequest;
	assign op_trigger = trigger;
		
	
	always @(posedge clk or negedge resetn)
	
	begin 
	
		if(!resetn)
		begin
			trigger <= 0;	
		end
		
		else if(avs_write)
		begin
			trigger <= 1'b1;
		end
		else if(trigger)
		begin
			trigger <= 1'b0;
		end
	end
		
		
	always @(posedge clk or negedge resetn)
	
	begin
		if (!resetn)
		begin
			avs_readdata_reg <= 0;
			waitRequest      <= 1;
		end
		

		else if(avs_read == 1)
		begin	
			waitRequest <= 0;
		
			case(avs_address)
				8'd0: begin 
					avs_readdata_reg <= {29'b0 , op_done , op_busy, op_booting}; 
				end
				8'd1: begin 
					avs_readdata_reg <= cycle_counter[31:0]; 
				end
				8'd2: begin 
					avs_readdata_reg <= cycle_counter[63:32]; 
				end
				default: begin 
					avs_readdata_reg <= 32'b0;    
				end
			endcase
		end

		else if(!avs_read)
		begin
			waitRequest <= 1;
		end
		
	end
		
		
		
	endmodule