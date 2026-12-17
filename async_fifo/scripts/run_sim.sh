#!/usr/bin/env bash
# Run the async FIFO SystemVerilog testbench with Vivado XSim.
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FIFO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"

RTL="$FIFO_DIR/rtl/async_fifo.sv"
TB="$FIFO_DIR/tb/async_fifo_tb.sv"
WAVE_TCL="$SCRIPT_DIR/wave.tcl"

for tool in xvlog xelab xsim; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: $tool not found. Source Vivado settings64.sh first." >&2
        exit 127
    fi
done

for file in "$RTL" "$TB" "$WAVE_TCL"; do
    if [[ ! -f "$file" ]]; then
        echo "ERROR: Missing source: $file" >&2
        exit 1
    fi
done

# Isolate each run from old snapshots, logs, and waveforms.
BUILD_DIR="$FIFO_DIR/build/xsim"
mkdir -p "$BUILD_DIR"
RUN_DIR="$(mktemp -d "$BUILD_DIR/run.XXXXXXXX")"
echo "Simulation output: $RUN_DIR"
cd "$RUN_DIR"

# 1. Compile both SystemVerilog sources.
xvlog -sv -work xil_defaultlib "$RTL" "$TB" -log xvlog.log

# 2. Elaborate the testbench and retain waveform debug visibility.
xelab xil_defaultlib.async_fifo_tb -debug typical \
    -s async_fifo_sim -log xelab.log

# 3. Execute the testbench and save the waveform database.
xsim async_fifo_sim -tclbatch "$WAVE_TCL" -wdb async_fifo.wdb \
    -onerror quit -onfinish stop -log xsim.log

# XSim exit status alone is insufficient: require actual TB PASS markers
# and reject errors/fatals, missing artifacts, or incomplete execution.
if [[ ! -s xsim.log ]] ||
   grep -Eiq '^[[:space:]]*(error|fatal):' xsim.log ||
   ! grep -Eq '^[[:space:]]*ALL ASYNC FIFO TESTS PASSED[[:space:]]*$' xsim.log; then
    echo "FAIL: Testbench did not complete successfully. See $RUN_DIR/xsim.log." >&2
    exit 1
fi

for tc in {01..10}; do
    if ! grep -Fq "[PASS] TC${tc}:" xsim.log; then
        echo "FAIL: Missing PASS marker for TC$tc. See $RUN_DIR/xsim.log." >&2
        exit 1
    fi
done

for file in async_fifo.wdb async_fifo.wcfg; do
    if [[ ! -s "$file" ]]; then
        echo "FAIL: Missing or empty waveform artifact: $RUN_DIR/$file" >&2
        exit 1
    fi
done

echo "PASS: All 10 async FIFO test cases completed."
echo "Log:          $RUN_DIR/xsim.log"
echo "Wave database: $RUN_DIR/async_fifo.wdb"
echo "Wave config:   $RUN_DIR/async_fifo.wcfg"
printf 'Open waveforms: xsim %q -gui -view %q\n' \
    "$RUN_DIR/async_fifo.wdb" "$RUN_DIR/async_fifo.wcfg"
