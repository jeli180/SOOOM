module first_1_on #(
  parameter int WIDTH = 64,
  parameter int START_IDX = 0,
  localparam int INDEX_WIDTH = (WIDTH > 1) ? $clog2(WIDTH) : 1
) (
  input logic [WIDTH - 1:0] in,
  output logic [INDEX_WIDTH - 1:0] out,
  output logic valid
);

  always_comb begin
    out   = '0;
    valid = 0;

    for (int i = START_IDX; i < WIDTH; i++) begin //don't select reg0
      if (in[i]) begin
        if (!valid) begin
          out = INDEX_WIDTH'(i);
          valid = 1'b1;
        end 
      end
    end
  end

endmodule