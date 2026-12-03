`timescale 1ns/1ps

module tb_rr_arbiter;

  localparam int N        = 4;
  localparam int W        = $clog2(N);
  localparam int N_RANDOM = 5000;

  logic         clk = 1'b0;
  logic         rst_n;
  logic [N-1:0] req;
  logic [N-1:0] gnt;

  int unsigned  errors = 0;
  int unsigned  checks = 0;
  int unsigned  gnt_count [N];

  always #5 clk = ~clk;

  rr_arbiter #(.N(N)) dut (.*);

  // ---------------------------------------------------------------------------
  // Reference model
  // ---------------------------------------------------------------------------
  logic [W-1:0] m_ptr;

  function automatic logic [N-1:0] model_gnt(logic [N-1:0] r, logic [W-1:0] p);
    for (int i = 0; i < N; i++) begin
      int idx = (int'(p) + i) % N;
      if (r[idx]) return N'(1) << idx;
    end
    return '0;
  endfunction

  // Drive one request vector for one clock cycle, check, advance model
  task automatic cycle(logic [N-1:0] r);
    logic [N-1:0] exp;
    @(negedge clk);
    req = r;
    #1;
    exp = model_gnt(req, m_ptr);
    checks++;
    if (gnt !== exp) begin
      errors++;
      $error("[%0t] req=%b ptr=%0d : gnt=%b expected=%b", $time, req, m_ptr, gnt, exp);
    end
    for (int i = 0; i < N; i++)
      if (exp[i]) begin
        m_ptr = W'((i + 1) % N);
        gnt_count[i]++;
      end
  endtask

  task automatic do_reset();
    req   = '0;
    rst_n = 1'b0;
    m_ptr = '0;
    repeat (2) @(posedge clk);
    @(negedge clk) rst_n = 1'b1;
  endtask

  // ---------------------------------------------------------------------------
  // Assertions
  // ---------------------------------------------------------------------------
  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  a_onehot     : assert property ($onehot0(gnt))
                   else $error("gnt not one-hot: %b", gnt);
  a_no_spurious: assert property ((gnt & ~req) == '0)
                   else $error("grant without request: req=%b gnt=%b", req, gnt);
  a_work_cons  : assert property (|req |-> |gnt)
                   else $error("requests pending but no grant: req=%b", req);
  a_rotate     : assert property (gnt != '0 |=> gnt != $past(gnt) || $countones(req) <= 1)
                   else $error("same requester granted twice while others wait");

  // Starvation-free: a held request is granted within N cycles
  for (genvar g = 0; g < N; g++) begin : g_fair
    a_fair: assert property (req[g] |-> ##[0:N-1] (gnt[g] || !req[g]))
              else $error("requester %0d starved", g);
    c_gnt : cover property (gnt[g]);
  end

  // ---------------------------------------------------------------------------
  // Functional coverage
  // ---------------------------------------------------------------------------
  covergroup cg_arb @(posedge clk iff rst_n);
    cp_req : coverpoint req;                         // all 16 request patterns
    cp_gnt : coverpoint gnt {
      bins none = {'0};
      bins g[]  = {4'b0001, 4'b0010, 4'b0100, 4'b1000};
      illegal_bins multi = default;
    }
    cp_ptr : coverpoint dut.ptr;                     // every priority position
    x_req_ptr : cross cp_req, cp_ptr;                // each pattern at each priority
    cp_seq : coverpoint gnt {                        // full rotation order
      bins rot[] = (4'b0001 => 4'b0010), (4'b0010 => 4'b0100),
                   (4'b0100 => 4'b1000), (4'b1000 => 4'b0001);
    }
  endgroup

  cg_arb cov = new();

  // ---------------------------------------------------------------------------
  // Test sequence
  // ---------------------------------------------------------------------------
  initial begin
    do_reset();

    $display("--- T1: no requests");
    repeat (4) cycle('0);

    $display("--- T2: single requesters");
    for (int i = 0; i < N; i++) repeat (3) cycle(N'(1) << i);

    $display("--- T3: all requesting -> 0,1,2,3,0,...");
    repeat (4 * N) cycle('1);

    $display("--- T4: two-requester sharing");
    repeat (8) cycle(4'b1010);
    repeat (8) cycle(4'b0101);
    repeat (8) cycle(4'b1001);

    $display("--- T5: every pattern from every pointer");
    for (int p = 0; p < N; p++)
      for (int r = 1; r < 2**N; r++) begin
        // steer pointer to p by granting requester p-1
        cycle(N'(1) << ((p + N - 1) % N));
        cycle(N'(r));
      end

    $display("--- T6: reset in the middle of traffic");
    repeat (5) cycle('1);
    do_reset();
    repeat (N) cycle('1);

    $display("--- T7: random traffic (%0d cycles)", N_RANDOM);
    for (int k = 0; k < N_RANDOM; k++) begin
      logic [N-1:0] r;
      int density;
      density = (k / 500) % 4;   // vary load: sparse -> dense
      for (int i = 0; i < N; i++) r[i] = ($urandom_range(0, 3) <= density);
      cycle(r);
    end

    @(negedge clk);
    $display("=====================================================");
    $display(" Checks     : %0d", checks);
    $display(" Errors     : %0d", errors);
    for (int i = 0; i < N; i++) $display(" Grants[%0d]  : %0d", i, gnt_count[i]);
    $display(" Coverage   : %0.2f %%", cov.get_coverage());
    $display(" RESULT     : %s", (errors == 0) ? "PASS" : "FAIL");
    $display("=====================================================");
    $finish;
  end

endmodule
