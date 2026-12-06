/* FUNCTION
  - Seperate state machine for every execution unit
  - on flush go back to PICK
    - PICK: choose an entry from issue buffer
    - REQ: request the picked entry from issue buffer
    - RECIEVE: register the entry from issue buffer
    - FILL: raise valid with the instruction from issue buf
      - if ready high, go back to pick

  Ex1, Ex2 round robin mechanism to implement priority for older instructions:
  - first_2_on to find the first 2 ready and non-ls issue buf entries
    - sequential search starts from a certain index
  - Ex1 and Ex2 PICK states will select from those entries
    - if both select, the new search start is after the SECOND selected
    - if only 1 selects, the new search start is after the FIRST selected

  Ex1 and Ex2 can only pick from valid first_2_on outputs, so if only 1 valid, 
  then only EX1 can advance to REQ. EX2 stays in PICK

  LSU mechanism same, but use first_1_on
*/

`include "type_pkg.vh"
import type_pkg::*;

module scheduler #(
  parameter ISSUE_DEPTH = 16,
  localparam ISSUE_WIDTH = $clog2(ISSUE_DEPTH)
) (
  input logic clk, nRST,

  //hazard
  input logic flush,

  //issue buffer
  output logic [2:0][ISSUE_WIDTH - 1:0] select_entries,
  output logic [2:0] select_valid,
  //type_mask is high on load/store
  input logic [ISSUE_DEPTH - 1:0] type_mask, ready_mask,
  input dispatched_instruction_t [2:0] in,

  //execution units
  input logic ex1_ready, ex2_ready, lsu_ready,
  output logic ex1_valid, ex2_valid, lsu_valid,
  output dispatched_instruction_t ex1_out, ex2_out, lsu_out
);

  typedef enum {
    PICK,
    REQ,
    RECIEVE,
    FILL
  } state_t;

  state_t next_state_ex1, next_state_ex2, next_state_lsu;
  state_t state_ex1, state_ex2, state_lsu;

  logic [ISSUE_WIDTH - 1:0] lsu_select, raw_lsu_select;
  logic lsu_select_valid;
  logic [ISSUE_WIDTH - 1:0] lsu_select_start, next_lsu_select_start;
  logic [ISSUE_DEPTH - 1:0] raw_lsu_select_bus, lsu_select_bus;

  assign raw_lsu_select_bus = ready_mask & type_mask;
  assign lsu_select_bus = (raw_lsu_select_bus >> lsu_select_start) |
                          (raw_lsu_select_bus << (ISSUE_DEPTH - lsu_select_start));
  assign lsu_select = raw_lsu_select + lsu_select_start; //account for the offset in lsu_select_bus

  first_1_on #(.WIDTH(ISSUE_DEPTH)) lsu_f1o (
    .in(lsu_select_bus),
    .out(raw_lsu_select),
    .valid(lsu_select_valid)
  );

  logic [1:0][ISSUE_WIDTH - 1:0] ex_select, raw_ex_select;
  logic [1:0] ex_select_valid;
  logic [ISSUE_WIDTH - 1:0] ex_select_start, next_ex_select_start;
  logic [ISSUE_DEPTH - 1:0] raw_ex_select_bus, ex_select_bus;
  assign raw_ex_select_bus = ready_mask & ~type_mask;
  assign ex_select_bus = (raw_ex_select_bus >> ex_select_start) |
                         (raw_ex_select_bus << (ISSUE_DEPTH - ex_select_start));
  assign ex_select[0] = raw_ex_select[0] + ex_select_start;
  assign ex_select[1] = raw_ex_select[1] + ex_select_start;

  first_2_on #(.WIDTH(ISSUE_DEPTH)) ex_f2o (
    .in(ex_select_bus),
    .out(raw_ex_select),
    .valid(ex_select_valid)
  );

  //next signals for registered outputs
  logic [2:0][ISSUE_WIDTH - 1:0] next_select_entries;
  dispatched_instruction_t next_ex1_out, next_ex2_out, next_lsu_out;

  always_comb begin
    //io defaults 
    next_select_entries = select_entries;
    next_ex1_out = ex1_out;
    next_ex2_out = ex2_out;
    next_lsu_out = lsu_out;
    select_valid = '0;
    ex1_valid = 0;
    ex2_valid = 0;
    lsu_valid = 0;

    //internal defaults
    next_state_ex1 = state_ex1;
    next_state_ex2 = state_ex2;
    next_state_lsu = state_lsu;
    next_lsu_select_start = lsu_select_start;
    next_ex_select_start = ex_select_start;

    //next start idx logic
    if (!flush) begin
      if (state_lsu == PICK && lsu_select_valid) begin
        next_lsu_select_start = lsu_select + 1;
      end
      if (state_ex1 == PICK && state_ex2 == PICK) begin
        if (ex_select_valid[1]) next_ex_select_start = ex_select[1] + 1;
        else if (ex_select_valid[0]) next_ex_select_start = ex_select[0] + 1;
      end else if ((state_ex1 == PICK) ^ (state_ex2 == PICK)) begin
        if (ex_select_valid[0]) next_ex_select_start = ex_select[0] + 1;
      end
    end

    case (state_ex1)
      PICK: begin
        if (!flush && ex_select_valid[0]) begin
          next_state_ex1 = REQ;
          next_select_entries[0] = ex_select[0];
        end
      end
      REQ: begin
        //issue buffer req on this cycle
        //entry may be invalid if ex2 reqed on prev cycle
        if (flush) next_state_ex1 = PICK;
        else if (ready_mask[select_entries[0]] && !type_mask[select_entries[0]]) begin
            select_valid[0] = 1'b1;
            next_state_ex1 = RECIEVE;
        end else next_state_ex1 = PICK;
      end
      RECIEVE: begin
        //issue buffer instr comes this cycle
        if (flush) begin
          next_state_ex1 = PICK;
        end else begin
          next_ex1_out = in[0];
          next_state_ex1 = FILL;
        end
      end
      FILL: begin
        if (flush) begin
          next_state_ex1 = PICK;
        end else begin
          ex1_valid = 1'b1;
          if (ex1_ready) next_state_ex1 = PICK;
        end
      end
      default:;
    endcase

    case (state_ex2)
      PICK: begin
        if (!flush) begin
          if (state_ex1 == PICK && ex_select_valid[1]) begin
            next_state_ex2 = REQ;
            next_select_entries[1] = ex_select[1];
          end else if (state_ex1 != PICK && ex_select_valid[0]) begin
            next_state_ex2 = REQ;
            next_select_entries[1] = ex_select[0];
          end
        end
      end
      REQ: begin
        if (flush) next_state_ex2 = PICK;
        else if (ready_mask[select_entries[1]] && !type_mask[select_entries[1]]) begin
            select_valid[1] = 1'b1;
            next_state_ex2 = RECIEVE;
        end else next_state_ex2 = PICK;
      end
      RECIEVE: begin
        if (flush) begin
          next_state_ex2 = PICK;
        end else begin
          next_ex2_out = in[1];
          next_state_ex2 = FILL;
        end
      end
      FILL: begin
        if (flush) begin
          next_state_ex2 = PICK;
        end else begin
          ex2_valid = 1'b1;
          if (ex2_ready) next_state_ex2 = PICK;
        end
      end
      default:;
    endcase

    case (state_lsu)
      PICK: begin
        if (!flush && lsu_select_valid) begin
          next_state_lsu = REQ;
          next_select_entries[2] = lsu_select;
        end
      end
      REQ: begin
        if (flush) next_state_lsu = PICK;
        else begin
            select_valid[2] = 1'b1;
            next_state_lsu = RECIEVE;
        end
      end
      RECIEVE: begin
        if (flush) begin
          next_state_lsu = PICK;
        end else begin
          next_lsu_out = in[2];
          next_state_lsu = FILL;
        end
      end
      FILL: begin
        if (flush) begin
          next_state_lsu = PICK;
        end else begin
          lsu_valid = 1'b1;
          if (lsu_ready) next_state_lsu = PICK;
        end
      end
      default:;
    endcase
  end

  always_ff @(posedge clk, negedge nRST) begin
    if (!nRST) begin
      state_ex1 <= PICK;
      state_ex2 <= PICK;
      state_lsu <= PICK;
      lsu_select_start <= '0;
      ex_select_start <= '0;
      ex1_out <= '0;
      ex2_out <= '0;
      lsu_out <= '0;
      select_entries <= '0;
    end else begin
      state_ex1 <= next_state_ex1;
      state_ex2 <= next_state_ex2;
      state_lsu <= next_state_lsu;
      lsu_select_start <= next_lsu_select_start;
      ex_select_start <= next_ex_select_start;
      ex1_out <= next_ex1_out;
      ex2_out <= next_ex2_out;
      lsu_out <= next_lsu_out;
      select_entries <= next_select_entries;
    end
  end
  
endmodule
