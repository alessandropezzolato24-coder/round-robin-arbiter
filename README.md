# Round-Robin Arbiter (4 requesters)

SystemVerilog design and self-checking testbench for a round-robin arbiter
that controls access to a shared resource among four requesters.

## Specification

- Four requesters (`req[3:0]`), one-hot grant (`gnt[3:0]`).
- When several requests are active, one is selected with a **rotating priority**
  scheme: the requester granted last becomes the lowest priority.
- The shared resource is always ready: each grant is accepted at the next
  rising `clk` edge.

## Directory structure

```
rr_arbiter/
├── rtl/rr_arbiter.sv     # Design (DUT)
├── tb/tb_rr_arbiter.sv   # Self-checking testbench
└── run.sh                # Compile + simulate script (Synopsys VCS)
```

## Design (`rtl/rr_arbiter.sv`)

| Port    | Dir | Width | Description                          |
|---------|-----|-------|--------------------------------------|
| `clk`   | in  | 1     | Clock                                |
| `rst_n` | in  | 1     | Asynchronous active-low reset        |
| `req`   | in  | N     | Request vector                       |
| `gnt`   | out | N     | Grant vector (one-hot or all zeros)  |

Parameter `N` (default 4) sets the number of requesters.

- A pointer register `ptr` holds the index of the highest-priority requester
  (reset value 0).
- `gnt` is **combinational**: it grants the first active request found
  searching from `ptr` upward (wrapping around).
- At each rising `clk` edge with an active grant, the grant is accepted and
  `ptr` moves to the requester after the granted one (`granted + 1 mod N`).

Example with all four requests held high: grants are 0, 1, 2, 3, 0, 1, ...

## Verification (`tb/tb_rr_arbiter.sv`)

**Scoreboard** – a reference model computes the expected grant each cycle and
compares it with the DUT output.

**SVA assertions**

| Assertion       | Property                                                    |
|-----------------|-------------------------------------------------------------|
| `a_onehot`      | `gnt` is one-hot or zero                                    |
| `a_no_spurious` | no grant without a matching request                         |
| `a_work_cons`   | any active request implies some grant                       |
| `a_rotate`      | same requester not granted twice in a row while others wait |
| `a_fair[i]`     | a held request is granted within N cycles (no starvation)   |

**Functional coverage** (`cg_arb`): all 16 request patterns, every grant value,
every pointer position, the request-pattern × pointer cross, and the full
rotation sequence 0→1→2→3→0.

**Tests**

1. No requests
2. Single requesters
3. All requesters active (full rotation)
4. Two-requester sharing
5. Every request pattern from every priority pointer
6. Reset in the middle of traffic
7. 5000 cycles of random traffic with load varying from sparse to dense

## How to run

```bash
./run.sh            # compile with VCS and simulate; logs in compile.log / sim.log
```

Expected summary at the end of the simulation:

```
 Checks     : 5185
 Errors     : 0
 Coverage   : 100.00 %
 RESULT     : PASS
```

A mutation test (pointer never rotating, i.e. fixed priority) was used to
confirm the testbench detects bugs: it reports scoreboard errors and
starvation/rotation assertion failures.
