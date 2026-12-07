`include "type_pkg.vh"
import type_pkg::*;

module dispatch #(
  parameter ROB_DEPTH = 32,
  parameter ROB_WIDTH = $clog2(ROB_DEPTH),
  parameter LSQ_DEPTH = 16,
  parameter LSQ_WIDTH = $clog2(LSQ_DEPTH) 
) (
  //rename latch
  input renamed_instruction_t [1:0] in,
  input logic rename_valid, //both in vectors valid
  output logic rename_ready,

  //RoB
  input logic rob_ready, //2 entries free
  input logic [ROB_WIDTH - 1:0] rob_tail,
  output logic rob_valid,
  output dispatch_RoB_t [1:0] rob_out,

  //lsq
  output logic [1:0][ROB_WIDTH - 1:0] rob_idx,
  output logic [1:0] lq_valid, sq_valid, //take corresponding rob_idx
  input logic lq_ready, sq_ready, //lq and sq have at least 2 free entries
  input logic [1:0][LSQ_WIDTH - 1:0] lq_idx, sq_idx, 
  
  //issue queue
  input logic issue_ready,
  output logic issue_valid,
  output dispatched_instruction_t [1:0] out
);

  always_comb begin
    rename_ready = 1'b0;
    rob_valid = 1'b0;
    rob_out = '0;
    rob_idx = '0;
    lq_valid = '0;
    sq_valid = '0;
    issue_valid = 1'b0;
    out = '0;

    //rename ready logic
    if (!(!lq_ready && (in[0].memtoreg || in[1].memtoreg)) &&
        !(!sq_ready && (in[0].memstore || in[1].memstore)) && 
        rob_ready && issue_ready) begin
      
      rename_ready = 1'b1;

      if (rename_valid) begin
        rob_valid = 1'b1;
        issue_valid = 1'b1;
        for (int i = 0; i < 2; ++i) begin
          lq_valid[i] = in[i].memtoreg;
          sq_valid[i] = in[i].memstore;
        end
      end
    end

    //non dependent wirings
    for (int i = 0; i < 2; ++i) begin
      //rob
      rob_out[i].memtoreg = in[i].memtoreg;
      rob_out[i].memstore = in[i].memstore;
      rob_out[i].atomic = in[i].atomic;
      rob_out[i].regwrite = in[i].regwrite;
      rob_out[i].branch = in[i].branch;
      rob_out[i].jal = in[i].jal;
      rob_out[i].jalr = in[i].jalr;
      rob_out[i].pc = in[i].pc;
      rob_out[i].pd = in[i].pd;
      rob_out[i].rd = in[i].rd;
      rob_out[i].pd_old = in[i].pd_old;
      rob_out[i].lsq_idx = in[i].memtoreg ? lq_idx[i] : sq_idx[i];

      //issue queue
      out[i].memtoreg = in[i].memtoreg;
      out[i].memstore = in[i].memstore;
      out[i].atomic = in[i].atomic;
      out[i].regwrite = in[i].regwrite;
      out[i].alusrc = in[i].alusrc;
      out[i].branch = in[i].branch;
      out[i].jal = in[i].jal;
      out[i].jalr = in[i].jalr;
      out[i].lui = in[i].lui;
      out[i].auipc = in[i].auipc;
      out[i].pc_next = in[i].pc_next;
      out[i].pc = in[i].pc;
      out[i].imm = in[i].imm;
      out[i].aluop = in[i].aluop;
      out[i].btype = in[i].btype;
      out[i].ps1 = in[i].ps1;
      out[i].ps2 = in[i].ps2;
      out[i].pd = in[i].pd;
      out[i].lsq_idx = in[i].memtoreg ? lq_idx[i] : sq_idx[i];
    end

    out[0].rob_idx = rob_tail;
    out[1].rob_idx = rob_tail + 1;

    rob_idx[0] = rob_tail;
    rob_idx[1] = rob_tail + 1;
  end
endmodule