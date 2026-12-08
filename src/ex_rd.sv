`include "type_pkg.vh"
import type_pkg::*;

module ex_rd #(
  parameter NUM_REGISTERS = 64,
  parameter ROB_DEPTH = 32,
  localparam ROB_WIDTH = $clog2(ROB_DEPTH),
  localparam REGISTER_WIDTH = $clog2(NUM_REGISTERS) 
) (
  input logic clk, nRST,

  //scheduler
  input logic scheduler_valid,
  output logic scheduler_ready,
  input dispatched_instruction_t in,

  //control
  input logic stall, //ex_ex not free to accept
  input logic flush, //top level pipe flush

  //reg file
  output logic [REGISTER_WIDTH - 1:0] ps1, ps2,
  output logic ren1, ren2,
  input logic done1, done2,
  input logic [31:0] rdata1, rdata2,
  
  //ex_ex
  output logic regwrite, alusrc, jal, jalr, branch, lui, auipc,
  output aluop_t aluop,
  output logic [31:0] pc, pc_next, imm,
  output branch_t btype,
  output logic [31:0] rdata1_f, rdata2_f,
  output logic [ROB_WIDTH - 1:0] rob_idx,
  output logic [REGISTER_WIDTH - 1:0] pd,
  output logic nop
);

  typedef enum {
    REQUEST, //Nothing latched: if no stall, request new instr from scheduler
    OCCUPIED
  } state_t;

  state_t state, next_state;

  //internal sig
  logic next_regwrite, next_alusrc, next_jal, next_jalr, next_branch, next_lui, next_auipc;
  aluop_t next_aluop;
  logic [31:0] next_pc, next_pc_next, next_imm;
  branch_t next_btype;
  logic [ROB_WIDTH - 1:0] next_rob_idx;
  logic [REGISTER_WIDTH - 1:0] next_pd;
  logic [REGISTER_WIDTH - 1:0] next_ps1, next_ps2;


  logic [31:0] rdata1_latch, rdata2_latch, next_rdata1_latch, next_rdata2_latch;
  logic latch1_valid, latch2_valid, next_latch1_valid, next_latch2_valid;

  always_comb begin
    //internals
    next_state = state;
    next_regwrite = 0;
    next_alusrc = 0;
    next_jal = 0;
    next_jalr = 0;
    next_branch = 0;
    next_lui = 0;
    next_auipc = 0;
    next_aluop = '0;
    next_pc = '0;
    next_pc_next = '0;
    next_imm = '0;
    next_btype = '0;
    next_rob_idx = '0;
    next_pd = '0;
    next_ps1 = '0;
    next_ps2 = '0;

    next_rdata1_latch = rdata1_latch;
    next_rdata2_latch = rdata2_latch;
    next_latch1_valid = latch1_valid;
    next_latch2_valid = latch2_valid;

    //io
    nop = 0;
    scheduler_ready = 0;
    ren1 = 0;
    ren2 = 0;
    rdata1_f = '0;
    rdata2_f = '0;

    case (state)
      REQUEST: begin
        nop = 1'b1; //latched values are invalid in this state
        if (!flush) begin
          scheduler_ready = 1'b1;
          if (scheduler_valid) begin
            next_state = OCCUPIED;
            next_regwrite = in.regwrite;
            next_alusrc = in.alusrc;
            next_jal = in.jal;
            next_jalr = in.jalr;
            next_branch = in.branch;
            next_lui = in.lui;
            next_auipc = in.auipc;
            next_aluop = in.aluop;
            next_pc = in.pc;
            next_pc_next = in.pc_next;
            next_imm = in.imm;
            next_btype = in.btype;
            next_rob_idx = in.rob_idx;
            next_pd = in.pd;
            next_ps1 = in.ps1;
            next_ps2 = in.ps2;
          end
        end
      end
      OCCUPIED: begin
        if (flush) begin
          nop = 1'b1;
          next_state = REQUEST;
          next_latch1_valid = 1'b0;
          next_latch2_valid = 1'b0;
        end else begin
          ren1 = !latch1_valid;
          ren2 = !latch2_valid;
          if (stall) begin 
          //if rdata on this cycle, latch
          //don't request scheduler
            if (done1) begin
              next_latch1_valid = 1'b1;
              next_rdata1_latch = rdata1;
            end
            if (done2) begin
              next_latch2_valid = 1'b1;
              next_rdata2_latch = rdata2;
            end
            next_regwrite = regwrite;
            next_alusrc = alusrc;
            next_jal = jal;
            next_jalr = jalr;
            next_branch = branch;
            next_lui = lui;
            next_auipc = auipc;
            next_aluop = aluop;
            next_pc = pc;
            next_pc_next = pc_next;
            next_imm = imm;
            next_btype = btype;
            next_rob_idx = rob_idx;
            next_pd = pd;
            next_ps1 = ps1;
            next_ps2 = ps2;
          end else begin
            if (latch1_valid && latch2_valid) begin
              next_state = REQUEST;
              next_latch1_valid = 1'b0;
              next_latch2_valid = 1'b0;
              rdata1_f = rdata1_latch;
              rdata2_f = rdata2_latch;
            end else if (latch1_valid && done2) begin
              next_state = REQUEST;
              next_latch1_valid = 1'b0;
              rdata1_f = rdata1_latch;
              rdata2_f = rdata2;
            end else if (done1 && latch2_valid) begin
              next_state = REQUEST;
              next_latch2_valid = 1'b0;
              rdata1_f = rdata1;
              rdata2_f = rdata2_latch;
            end else if (done1 && done2) begin
              next_state = REQUEST;
              rdata1_f = rdata1;
              rdata2_f = rdata2;
            end else begin
              nop = 1'b1;
              //operands not ready yet, ex_ex latch ready
              //wait for done1, done2
              if (done1) begin
                next_latch1_valid = 1'b1;
                next_rdata1_latch = rdata1;
              end
              if (done2) begin
                next_latch2_valid = 1'b1;
                next_rdata2_latch = rdata2;
              end
              next_regwrite = regwrite;
              next_alusrc = alusrc;
              next_jal = jal;
              next_jalr = jalr;
              next_branch = branch;
              next_lui = lui;
              next_auipc = auipc;
              next_aluop = aluop;
              next_pc = pc;
              next_pc_next = pc_next;
              next_imm = imm;
              next_btype = btype;
              next_rob_idx = rob_idx;
              next_pd = pd;
              next_ps1 = ps1;
              next_ps2 = ps2;
            end
          end
        end
      end
      default:;
    endcase
  end

  always_ff @(posedge clk, negedge nRST) begin
    if (!nRST) begin
      state <= REQUEST;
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
      btype <= '0;
      rob_idx <= '0;
      pd <= '0;
      ps1 <= '0;
      ps2 <= '0;
      rdata1_latch <= '0;
      rdata2_latch <= '0;
      latch1_valid <= 0;
      latch2_valid <= 0;
    end else begin
      state <= next_state;
      regwrite <= next_regwrite;
      alusrc <= next_alusrc;
      jal <= next_jal;
      jalr <= next_jalr;
      branch <= next_branch;
      lui <= next_lui;
      auipc <= next_auipc;
      aluop <= next_aluop;
      pc <= next_pc;
      pc_next <= next_pc_next;
      imm <= next_imm;
      btype <= next_btype;
      rob_idx <= next_rob_idx;
      pd <= next_pd;
      ps1 <= next_ps1;
      ps2 <= next_ps2;
      rdata1_latch <= next_rdata1_latch;
      rdata2_latch <= next_rdata2_latch;
      latch1_valid <= next_latch1_valid;
      latch2_valid <= next_latch2_valid;
    end
  end

endmodule
