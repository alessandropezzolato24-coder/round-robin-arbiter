`timescale 1ns/1ps

// Round-robin arbiter for N requesters (default 4).
// - gnt is combinational, one-hot (or zero when no request).
// - The shared resource is always ready: a grant is accepted at the next
//   rising clk edge, after which the granted requester becomes lowest priority.
module rr_arbiter #(
  parameter int N = 4
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic [N-1:0] req,
  output logic [N-1:0] gnt
);

  localparam int W = (N > 1) ? $clog2(N) : 1;

  // Index of the requester with the highest priority in the current cycle
  logic [W-1:0] ptr;

  always_comb begin
    gnt = '0;
    for (int i = 0; i < N; i++) begin
      automatic int idx = (int'(ptr) + i) % N;
      if (req[idx] && (gnt == '0))
        gnt[idx] = 1'b1;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      ptr <= '0;
    else if (|gnt) begin
      for (int i = 0; i < N; i++)
        if (gnt[i])
          ptr <= W'((i + 1) % N);
    end
  end

endmodule
