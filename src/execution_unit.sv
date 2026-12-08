`include "type_pkg.vh"
import type_pkg::*;

module execution_unit #(
  parameter ROB_DEPTH = 32,
  parameter NUM_REGISTERS = 64,
  parameter ROB_WIDTH = $clog2(ROB_DEPTH),
  parameter REGISTER_WIDTH = $clog2(NUM_REGISTERS)
) (
  input logic clk, nRST,

  input logic flush,

  //scheduler
  input logic scheduler_valid,
  input dispatched_instruction_t in,
  output logic scheduler_ready,

  //register file
  output logic ren1, ren2, wen,
  output logic [REGISTER_WIDTH - 1:0] pd, ps1, ps2,
  output logic [31:0] wdata,
  input logic done_w, done_r1, done_r2,
  input logic [31:0] rdata1, rdata2,

  //register map
  output logic [REGISTER_WIDTH - 1:0] broadcast_reg,
  output logic broadcast_valid,

  //rob
  output logic [ROB_WIDTH - 1:0] complete_idx,
  output logic complete_valid, mispredict, taken,
  output logic [31:0] resolved_target // Actual next PC when complete_valid is high.
);

  logic stall_wb, stall_ex, stall_rd;
  logic nop_rd, nop_ex;

  //RD to EX
  logic regwrite_rd, alusrc_rd, jal_rd, jalr_rd, branch_rd, lui_rd, auipc_rd;
  aluop_t aluop_rd;
  branch_t btype_rd;
  logic [31:0] pc_rd, pc_next_rd, imm_rd, rdata1_rd, rdata2_rd;
  logic [ROB_WIDTH - 1:0] rob_idx_rd;
  logic [REGISTER_WIDTH - 1:0] pd_rd;

  //EX to WB
  logic regwrite_ex, mispredict_ex, taken_ex;
  logic [31:0] result_ex, resolved_target_ex;
  logic [ROB_WIDTH - 1:0] rob_idx_ex;
  logic [REGISTER_WIDTH - 1:0] pd_ex;

  assign stall_ex = !nop_ex && stall_wb;
  assign stall_rd = stall_ex;
  assign broadcast_reg = pd;
  assign broadcast_valid = complete_valid && wen && (pd != '0);

  ex_rd #(
    .NUM_REGISTERS(NUM_REGISTERS),
    .ROB_DEPTH(ROB_DEPTH)
  ) rd (
    .clk(clk),
    .nRST(nRST),
    .scheduler_valid(scheduler_valid),
    .scheduler_ready(scheduler_ready),
    .in(in),
    .stall(stall_rd),
    .flush(flush),
    .ps1(ps1),
    .ps2(ps2),
    .ren1(ren1),
    .ren2(ren2),
    .done1(done_r1),
    .done2(done_r2),
    .rdata1(rdata1),
    .rdata2(rdata2),
    .regwrite(regwrite_rd),
    .alusrc(alusrc_rd),
    .jal(jal_rd),
    .jalr(jalr_rd),
    .branch(branch_rd),
    .lui(lui_rd),
    .auipc(auipc_rd),
    .aluop(aluop_rd),
    .pc(pc_rd),
    .pc_next(pc_next_rd),
    .imm(imm_rd),
    .btype(btype_rd),
    .rdata1_f(rdata1_rd),
    .rdata2_f(rdata2_rd),
    .rob_idx(rob_idx_rd),
    .pd(pd_rd),
    .nop(nop_rd)
  );

  ex_ex #(
    .ROB_DEPTH(ROB_DEPTH),
    .NUM_REGISTERS(NUM_REGISTERS),
    .ROB_WIDTH(ROB_WIDTH),
    .REGISTER_WIDTH(REGISTER_WIDTH)
  ) ex (
    .clk(clk),
    .nRST(nRST),
    .stall(stall_ex),
    .flush(flush),
    .nop(nop_ex),
    .regwrite_rd(regwrite_rd),
    .alusrc_rd(alusrc_rd),
    .jal_rd(jal_rd),
    .jalr_rd(jalr_rd),
    .branch_rd(branch_rd),
    .lui_rd(lui_rd),
    .auipc_rd(auipc_rd),
    .aluop_rd(aluop_rd),
    .pc_rd(pc_rd),
    .pc_next_rd(pc_next_rd),
    .imm_rd(imm_rd),
    .btype_rd(btype_rd),
    .rdata1_rd(rdata1_rd),
    .rdata2_rd(rdata2_rd),
    .rob_idx_rd(rob_idx_rd),
    .pd_rd(pd_rd),
    .nop_rd(nop_rd),
    .regwrite_wb(regwrite_ex),
    .mispredict_wb(mispredict_ex),
    .taken_wb(taken_ex),
    .rob_idx_wb(rob_idx_ex),
    .result_wb(result_ex),
    .resolved_target_wb(resolved_target_ex),
    .pd_wb(pd_ex)
  );

  ex_wb #(
    .ROB_DEPTH(ROB_DEPTH),
    .NUM_REGISTERS(NUM_REGISTERS),
    .ROB_WIDTH(ROB_WIDTH),
    .REGISTER_WIDTH(REGISTER_WIDTH)
  ) wb (
    .clk(clk),
    .nRST(nRST),
    .stall(stall_wb),
    .flush(flush),
    .nop_ex(nop_ex),
    .regwrite_ex(regwrite_ex),
    .mispredict_ex(mispredict_ex),
    .taken_ex(taken_ex),
    .rob_idx_ex(rob_idx_ex),
    .result_ex(result_ex),
    .resolved_target_ex(resolved_target_ex),
    .pd_ex(pd_ex),
    .pd(pd),
    .wen(wen),
    .wdata(wdata),
    .done(done_w),
    .complete(complete_valid),
    .mispredict(mispredict),
    .taken(taken),
    .resolved_target(resolved_target),
    .rob_idx(complete_idx)
  );

endmodule
