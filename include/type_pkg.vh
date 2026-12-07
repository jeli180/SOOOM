`ifndef TYPE_PKG_VH
`define TYPE_PKG_VH

package type_pkg;

  //MUST MATCH SOURCE CODE PARAMETERS
  localparam NUM_REGISTERS = 64;
  localparam REG_WIDTH = $clog2(NUM_REGISTERS);
  localparam LSQ_DEPTH = 16;
  localparam LSQ_WIDTH = $clog2(LSQ_DEPTH);
  localparam ROB_DEPTH = 32;
  localparam ROB_WIDTH = $clog2(ROB_DEPTH);

  //==== branch predictor
  typedef enum logic [1:0] {
    STRONG_NOT_TAKEN,
    WEAK_NOT_TAKEN,
    WEAK_TAKEN,
    STRONG_TAKEN
  } bp_state_t;

  typedef struct packed {
    bp_state_t state;
    logic [31:0] target;
  } bp_entry_t;

  //==== decode
  typedef enum logic [3:0] {
    ADD,
    SUB,
    XOR,
    OR,
    AND,
    SLL,
    SRL,
    SRA,
    SLT,
    SLTU
  } aluop_t;

  typedef enum logic [2:0] {
    BEQ,
    BNE,
    BLT,
    BGE,
    BLTU,
    BGEU
  } branch_t;

  typedef struct packed {
    logic memtoreg;
    logic memstore;
    logic atomic;
    logic regwrite;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [4:0] rd;
    logic alusrc;
    logic branch;
    logic jal;
    logic jalr;
    logic lui;
    logic auipc;
    logic [31:0] pc_next;
    logic [31:0] pc;
    logic [31:0] imm;
    aluop_t aluop;
    branch_t btype;
  } decoded_instruction_t;

  //rename
  typedef struct packed {
    //decoded_instruction_t
    logic memtoreg;
    logic memstore;
    logic atomic;
    logic regwrite;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic [4:0] rd;
    logic alusrc;
    logic branch;
    logic jal;
    logic jalr;
    logic lui;
    logic auipc;
    logic [31:0] pc_next;
    logic [31:0] pc;
    logic [31:0] imm;
    aluop_t aluop;
    branch_t btype;
    //rename
    logic [REG_WIDTH - 1:0] ps1, ps2, pd, pd_old;
  } renamed_instruction_t;

  //Dispatch
  typedef struct packed {
    logic memtoreg;
    logic memstore;
    logic atomic;
    logic regwrite;
    logic branch;
    logic jal;
    logic jalr;
    logic [31:0] pc;
    logic [REG_WIDTH - 1:0] pd, pd_old;
    logic [4:0] rd;
    logic [LSQ_WIDTH - 1:0] lsq_idx; //either LQ or SQ idx
  } dispatch_RoB_t;

  typedef struct packed {
    logic memtoreg;
    logic memstore;
    logic atomic;
    logic regwrite;
    logic alusrc;
    logic branch;
    logic jal;
    logic jalr;
    logic lui;
    logic auipc;
    logic [31:0] pc_next;
    logic [31:0] pc;
    logic [31:0] imm;
    aluop_t aluop;
    branch_t btype;
    logic [REG_WIDTH - 1:0] ps1, ps2, pd;
    logic [ROB_WIDTH - 1:0] rob_idx;
    logic [LSQ_WIDTH - 1:0] lsq_idx;
  } dispatched_instruction_t;


endpackage

`endif