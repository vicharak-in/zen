#!/bin/bash
# run-sim.sh - runs every FPGA test for Zen Tetris (needs iverilog and python3)
# Usage: bash run-sim.sh      (from the fpga/sim folder; takes about 40 seconds)
set -e
cd "$(dirname "$0")"
# The piece table in tetris-core.v is generated from the Python model, so regenerate it first
python3 gen_pieces.py tetris-core.v.template ../tetris-core.v
echo "== 1. game core against the Python model (12000 random events) =="
python3 gen_events.py
iverilog -g2005 -o /tmp/tb_core tb-core.v ../tetris-core.v
vvp /tmp/tb_core > core.log
python3 check_core.py core.log
echo "== 2. buttons, gravity and restart =="
iverilog -g2005 -o /tmp/tb_game tb-game.v ../tetris-tick.v ../tetris-buttons.v ../tetris-game.v ../tetris-core.v
vvp /tmp/tb_game | grep -E "FAIL|PASSED|FAILED"
echo "== 3. register map =="
iverilog -g2005 -o /tmp/tb_regs tb-regs.v ../tetris-regs.v
vvp /tmp/tb_regs | grep -E "FAIL|PASSED|FAILED"
echo "== 4. whole top compiles =="
iverilog -g2005 -Wall -o /tmp/top_chk ../tetris-fpga-top.v ../tetris-tick.v ../tetris-buttons.v ../tetris-game.v ../tetris-core.v ../tetris-regs.v ../btn-debounce.v ../zen-link.v ../zl-slave.v ../zl-regs.v
echo "ok"
