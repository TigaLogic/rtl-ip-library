#!/usr/bin/env bash
set -euo pipefail

ip_dir="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
build_dir="$ip_dir/build/circular_wrap/sim"
wave=0
if (( $# == 1 )) && [[ "$1" == --wave ]]; then
    wave=1
elif (( $# != 0 )); then
    printf 'Usage: %s [--wave]\n' "$0" >&2
    exit 2
fi

for tool in vivado xvlog xelab xsim; do
    if ! command -v "$tool" >/dev/null; then
        printf '%s is missing from PATH. Load Vivado 2024.1 settings64.sh.\n' "$tool" >&2
        exit 127
    fi
done

mkdir -p -- "$build_dir"
cd -- "$build_dir"

version="$(vivado -version)"
version="${version%%$'\n'*}"
if [[ ! "$version" =~ ^[Vv]ivado\ v2024\.1(\.[0-9]+)*[[:space:]] ]]; then
    printf 'Expected Vivado 2024.1. Found %s\n' "$version" >&2
    exit 2
fi
printf '%s\n' "$version"

xvlog -sv "$ip_dir/rtl/sync_fifo_circular_count.sv" \
    "$ip_dir/rtl/sync_fifo_circular_wrap.sv" "$ip_dir/tb/sync_fifo_circular_wrap_tb.sv"
xelab sync_fifo_circular_wrap_tb -s fifo_wrap_sim -debug typical
: > xsim.log
if (( wave )); then
    # Prevent XSim from loading old rows before the Tcl script adds them.
    if [[ -f fifo_wrap_sim.wcfg ]]; then
        mkdir -p previous-wave
        mv -- fifo_wrap_sim.wcfg previous-wave/
    fi
    xsim fifo_wrap_sim -tclbatch "$ip_dir/scripts/circular_wrap_wave.tcl" -wdb fifo_wrap_sim.wdb -log xsim.log
else
    xsim fifo_wrap_sim -runall -log xsim.log
fi

if ! grep -qx 'ALL TESTS PASSED' xsim.log; then
    printf 'Simulation failed or stopped early. See %s/xsim.log.\n' "$build_dir" >&2
    exit 1
fi

if (( wave )) && [[ ! -s fifo_wrap_sim.wdb || ! -s fifo_wrap_sim.wcfg ]]; then
    printf 'Waveform capture is incomplete. See %s/xsim.log.\n' "$build_dir" >&2
    exit 1
fi
