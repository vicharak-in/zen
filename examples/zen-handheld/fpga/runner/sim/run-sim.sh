#!/bin/bash
# run-sim.sh - runs every FPGA test for the platformer (needs iverilog and python3)
# Usage: bash run-sim.sh      (from the runner/sim folder)
set -e
cd "$(dirname "$0")"
# The level ROM in runner-core.v is generated from the Python level, so regenerate it first
python3 gen_level.py runner-core.v.template ../runner-core.v
echo "== 1. platformer core against the Python model (20000 random events) =="
python3 gen_events.py
iverilog -g2005 -o /tmp/tb_runner_core tb-runner-core.v ../runner-core.v
vvp /tmp/tb_runner_core > runner.log
python3 check_runner.py runner.log
echo "== 2. timers, buttons, pauses and restart =="
iverilog -g2005 -o /tmp/tb_runner_game tb-runner-game.v ../runner-game.v ../runner-core.v
vvp /tmp/tb_runner_game | grep -E "FAIL|PASSED|FAILED"
echo "== 3. register map =="
iverilog -g2005 -o /tmp/tb_runner_regs tb-runner-regs.v ../runner-regs.v
vvp /tmp/tb_runner_regs | grep -E "FAIL|PASSED|FAILED"
echo "== 4. whole top compiles =="
iverilog -g2005 -Wall -o /tmp/runner_top ../runner-fpga-top.v ../runner-game.v ../runner-core.v ../runner-regs.v ../tetris-tick.v ../btn-debounce.v ../zen-link.v ../zl-slave.v ../zl-regs.v
echo "ok"
