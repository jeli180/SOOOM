`include "type_pkg.vh"
import type_pkg::*;

module issue_buffer #(
  parameter ISSUE_DEPTH = 16,
  parameter ISSUE_WIDTH = $clog2(ISSUE_DEPTH),
  parameter ROB_DEPTH = 32,
  parameter ROB_WIDTH = $clog2(ROB_DEPTH),
  parameter NUM_REGISTERS = 64
) (
  input logic clk, nRST,

  //haz
  input logic flush,

  //dispatch
  input logic dispatch_valid,
  output logic dispatch_ready,
  input dispatched_instruction_t [1:0] in,

  //rob
  input logic [ROB_WIDTH - 1:0] rob_head,

  //speculative map
  input logic [NUM_REGISTERS - 1:0] ready_registers,

  //scheduler
  input logic [2:0][ISSUE_WIDTH - 1:0] select_entries,
  input logic [2:0] select_valid,
  output logic [ISSUE_DEPTH - 1:0] type_mask, ready_mask,
  output dispatched_instruction_t [2:0] out
);
  /* RESPONSIBILITIES
      - Store instructions from dispatch, lower ready on full \\DONE
      - produce ready_mask using sources of all valid entries and ready_registers \\DONE
      - produce type mask: high if load/store \\DONE
      - selected entries invalidated on next cycle, ready_mask is dependent
        on valid so it will also go low (scheduler selects from ready entries) \\DONE
      - contents of selected entries put on "out" next cycle \\DONE
      - flush sets next valid mask to '0, comb zeros ready_mask so scheduler doesn't 
        select \\DONE
  */

  dispatched_instruction_t [ISSUE_DEPTH - 1:0] frames, next_frames;
  logic [ISSUE_DEPTH - 1:0] valid, next_valid;
  dispatched_instruction_t [2:0] next_out;

  logic [1:0][ISSUE_WIDTH - 1:0] free_entries;

  assign dispatch_ready = $countones(valid) <= ISSUE_DEPTH - 2;

  first_2_on #(.WIDTH(ISSUE_DEPTH)) f2o (
    .in(~valid),
    .out(free_entries),
    .valid() //not needed since guaranteed to be valid on handshake
  );

  always_comb begin
    //output defaults
    type_mask = '0;
    ready_mask = '0;
    next_out = '0;

    //internal defaults
    next_frames = frames;
    next_valid = valid;

    if (!flush) begin
      //store dispatched instructions
      if (dispatch_ready && dispatch_valid) begin
        for (int i = 0; i < 2; ++i) begin
          next_valid[free_entries[i]] = 1'b1;
          next_frames[free_entries[i]] = in[i];
        end
      end
    end else next_valid = '0;

    //ready mask and type mask
    for (int i = 0; i < ISSUE_DEPTH; ++i) begin
      //ready_mask
      if (!flush && valid[i]) begin
        if (frames[i].branch || frames[i].memstore) begin //non r/i & need both source
          if (ready_registers[frames[i].ps1] && ready_registers[frames[i].ps2]) ready_mask[i] = 1'b1;
        end else if (frames[i].jalr || frames[i].memtoreg) begin //non r/i & need only ps1
          if (ready_registers[frames[i].ps1]) ready_mask[i] = 1'b1;
        end else if (frames[i].lui || frames[i].auipc || frames[i].jal) begin //non r/i & need no sources
          ready_mask[i] = 1'b1;
        end else if (frames[i].alusrc) begin //itype, need ps1 only
          if (ready_registers[frames[i].ps1]) ready_mask[i] = 1'b1;
        end else begin //rtype, need both
          if (ready_registers[frames[i].ps1] && ready_registers[frames[i].ps2]) ready_mask[i] = 1'b1;
        end
      end

      //lr needs to be at RoB head
      if (frames[i].memtoreg && frames[i].atomic) begin
        if (frames[i].rob_idx != rob_head) ready_mask[i] = 1'b0;
      end

      //type_mask
      type_mask[i] = frames[i].memtoreg || frames[i].memstore;
    end

    //select logic, not dependent on flush since ready_mask is zeroed
    for (int i = 0; i < 3; ++i) begin
      if (select_valid[i]) begin
        next_valid[select_entries[i]] = 1'b0;
        next_out[i] = frames[select_entries[i]];
      end
    end
  end

  always_ff @(posedge clk, negedge nRST) begin
    if (!nRST) begin
      out <= '0;
      valid <= '0;
      frames <= '0;
    end else begin
      out <= next_out;
      valid <= next_valid;
      frames <= next_frames;
    end
  end

endmodule