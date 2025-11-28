`timescale 1ns/1ps
`default_nettype none

module testbench;
  reg clk = 1'b0;
  always #5 clk = ~clk;
  time t0,t1;
  reg resetn = 1'b0;

  wire        trap;
  wire [7:0]  out_byte;
  wire        out_byte_en;

  system #(
    .FAST_MEMORY(0),
    .ENABLE_PCPI(0),
    .ENABLE_MUL(1),
    .MEM_SIZE(4096)   
  ) dut (
    .clk        (clk),
    .resetn     (resetn),
    .trap       (trap),
    .out_byte   (out_byte),
    .out_byte_en(out_byte_en)
  );

  initial begin
    t0 = $time;
    resetn = 1'b0;
    repeat (20) @(posedge clk);
    resetn = 1'b1;
  end

  int unsigned cycles = 0;
  always @(posedge clk) begin
    cycles <= cycles + 1;
    if (out_byte_en) begin
      $write("%c", out_byte);
      $display("  (0x%02x @ %0t ns)", out_byte, $time);
    end
    if (trap) begin
      t1 = $time;

      $display("FIM DA SIMULAÇÃO. Tempo de execução = %0t ns. Ciclos de clock = %0d", t1-t0, cycles);
      $display("\n[TB] TRAP asserted @ %0t ns — finalizando sim.", $time);
      #50 $finish;
    end
  end

  initial begin
    #(10_000_000);
    $display("\n[TB] TIMEOUT atingido — finalizando sim.");
    $finish;
  end

  initial begin
    $dumpfile("testbench.vcd");
    $dumpvars(1, dut);
  end
endmodule

`default_nettype wire
