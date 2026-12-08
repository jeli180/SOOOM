`include "type_pkg.vh"
import type_pkg::*;

module ex_wb #(
  parameter ROB_DEPTH = 32,
  parameter NUM_REGISTERS = 64,
  parameter ROB_WIDTH = $clog2(ROB_DEPTH),
  parameter REGISTER_WIDTH = $clog2(NUM_REGISTERS)
) (
  input logic clk, nRST,

  //haz
  output logic stall,
  input logic flush, nop_ex,

  //from ex
  input logic regwrite_ex, mispredict_ex, taken_ex,
  input logic [ROB_WIDTH - 1:0] rob_idx_ex,
  input logic [31:0] result_ex, resolved_target_ex,
  input logic [REGISTER_WIDTH - 1:0] pd_ex,

  //regfile
  output logic [REGISTER_WIDTH - 1:0] pd,
  output logic wen,
  output logic [31:0] wdata,
  input logic done,

  //broadcast
  output logic complete,
  output logic mispredict, taken,
  output logic [31:0] resolved_target,
  output logic [ROB_WIDTH - 1:0] rob_idx
); 

  logic nop;
  logic regwrite;
  logic [31:0] result;
  assign stall = !done;
  assign complete = !nop && done && !flush;
  assign wen = regwrite && !nop && !flush;
  assign wdata = result;

  always_ff @(posedge clk, negedge nRST) begin
    if (!nRST) begin
      nop <= 1;
      regwrite <= 0;
      mispredict <= 0;
      taken <= 0;
      rob_idx <= '0;
      result <= '0;
      resolved_target <= '0;
      pd <= '0;
    end else begin
      if (flush) begin
        nop <= 1;
        regwrite <= 0;
        mispredict <= 0;
        taken <= 0;
        rob_idx <= '0;
        result <= '0;
        resolved_target <= '0;
        pd <= '0;
      end else if (done) begin
        nop <= nop_ex;
        regwrite <= regwrite_ex;
        mispredict <= mispredict_ex;
        taken <= taken_ex;
        rob_idx <= rob_idx_ex;
        result <= result_ex;
        resolved_target <= resolved_target_ex;
        pd <= pd_ex;
      end
    end
  end

endmodule

