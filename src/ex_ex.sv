`include "type_pkg.vh"
import type_pkg::*;

module ex_ex #(
  parameter ROB_DEPTH = 32,
  parameter NUM_REGISTERS = 64,
  parameter ROB_WIDTH = $clog2(ROB_DEPTH),
  parameter REGISTER_WIDTH = $clog2(NUM_REGISTERS)
) (
  input logic clk, nRST,

  //control
  input logic stall, flush,
  output logic nop,

  //from ex_rd
  input logic regwrite_rd, alusrc_rd, jal_rd, jalr_rd, branch_rd, lui_rd, auipc_rd,
  input aluop_t aluop_rd,
  input logic [31:0] pc_rd, pc_next_rd, imm_rd,
  input branch_t btype_rd,
  input logic [31:0] rdata1_rd, rdata2_rd,
  input logic [ROB_WIDTH - 1:0] rob_idx_rd,
  input logic [REGISTER_WIDTH - 1:0] pd_rd,
  input logic nop_rd,

  //to ex_wb
  output logic regwrite_wb, mispredict_wb, taken_wb,
  output logic [ROB_WIDTH - 1:0] rob_idx_wb,
  output logic [31:0] result_wb, resolved_target_wb,
  output logic [REGISTER_WIDTH - 1:0] pd_wb
);
  //latched internal signals
  logic regwrite, alusrc, jal, jalr, branch, lui, auipc;
  aluop_t aluop;
  logic [31:0] pc, pc_next, imm, rdata1, rdata2;
  branch_t btype;
  logic [ROB_WIDTH - 1:0] rob_idx;
  logic [REGISTER_WIDTH - 1:0] pd;

  //outputs to wb that are just wires to latches
  assign regwrite_wb = regwrite;
  assign rob_idx_wb = rob_idx;
  assign pd_wb = pd;

  logic [31:0] op1, op2;
  logic branch_taken;

  always_ff @(posedge clk, negedge nRST) begin
    if (!nRST) begin
      regwrite <= 0;
      alusrc <= 0;
      jal <= 0;
      jalr <= 0;
      branch <= 0;
      lui <= 0;
      auipc <= 0;
      aluop <= '0;
      pc <= '0;
      pc_next <= '0;
      imm <= '0;
      rdata1 <= '0;
      rdata2 <= '0;
      btype <= '0;
      rob_idx <= '0;
      pd <= '0;
      nop <= 1;
    end else begin
      if (flush) begin
        regwrite <= 0;
        alusrc <= 0;
        jal <= 0;
        jalr <= 0;
        branch <= 0;
        lui <= 0;
        auipc <= 0;
        aluop <= '0;
        pc <= '0;
        pc_next <= '0;
        imm <= '0;
        rdata1 <= '0;
        rdata2 <= '0;
        btype <= '0;
        rob_idx <= '0;
        pd <= '0;
        nop <= 1;
      end else if (!stall) begin
        regwrite <= regwrite_rd;
        alusrc <= alusrc_rd;
        jal <= jal_rd;
        jalr <= jalr_rd;
        branch <= branch_rd;
        lui <= lui_rd;
        auipc <= auipc_rd;
        aluop <= aluop_rd;
        pc <= pc_rd;
        pc_next <= pc_next_rd;
        imm <= imm_rd;
        rdata1 <= rdata1_rd;
        rdata2 <= rdata2_rd;
        btype <= btype_rd;
        rob_idx <= rob_idx_rd;
        pd <= pd_rd;
        nop <= nop_rd;
      end
    end
  end

  always_comb begin
    //internal defaults
    op1 = '0;
    op2 = '0;
    branch_taken = 1'b0;

    //output defaults
    mispredict_wb = 0;
    result_wb = '0;

    //alu
    op1 = jal || jalr || auipc ? pc : lui ? 32'b0 : rdata1;
    op2 = jal || jalr ? 4 : alusrc ? imm : rdata2;

    case (aluop) 
      ADD: result_wb = op1 + op2;
      SUB: result_wb = op1 - op2;
      XOR: result_wb = op1 ^ op2;
      OR: result_wb = op1 | op2;
      AND: result_wb = op1 & op2;
      SLL: result_wb = op1 << op2[4:0];
      SRL: result_wb = op1 >> op2[4:0];
      SRA: result_wb = $signed(op1) >>> op2[4:0];
      SLT: result_wb = {31'b0, ($signed(op1) < $signed(op2))};
      SLTU: result_wb = {31'b0, (op1 < op2)};
      default:;
    endcase

    //branching
    case (btype)
      BEQ: branch_taken = result_wb == 0;
      BNE: branch_taken = result_wb != 0;
      BLT: branch_taken = $signed(rdata1) < $signed(rdata2);
      BGE: branch_taken = $signed(rdata1) >= $signed(rdata2);
      BLTU: branch_taken = rdata1 < rdata2;
      BGEU: branch_taken = rdata1 >= rdata2;
      default:;
    endcase

    // Resolve the next PC for both recovery and predictor updates.
    taken_wb = jal || jalr || (branch && branch_taken);
    if (jalr) resolved_target_wb = (rdata1 + imm) & 32'hfffffffe;
    else if (taken_wb) resolved_target_wb = pc + imm;
    else resolved_target_wb = pc + 4;

    //check mispredict
    mispredict_wb = pc_next != resolved_target_wb;
  end

endmodule
