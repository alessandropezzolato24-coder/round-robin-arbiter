#!/bin/bash
# Compile and run the round-robin arbiter testbench with Synopsys VCS
set -e
cd "$(dirname "$0")"
vcs -full64 -sverilog -timescale=1ns/1ps -assert svaext \
    rtl/rr_arbiter.sv tb/tb_rr_arbiter.sv \
    -top tb_rr_arbiter -o simv -l compile.log
./simv -l sim.log "$@"
