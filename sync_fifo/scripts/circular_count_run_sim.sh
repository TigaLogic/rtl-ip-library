#!/usr/bin/env bash
set -euo pipefail

ip_dir="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
build_dir="$ip_dir/build/circular_count/sim"
wave=0
case "$#" in
    0) ;;
    1) if [[ "$1" == --wave ]]; then wave=1; else
           printf 'Usage: %s [--wave]\n' "$0" >&2; exit 2
       fi ;;
    *) printf 'Usage: %s [--wave]\n' "$0" >&2; exit 2 ;;
esac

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

xvlog -sv "$ip_dir/rtl/sync_fifo_circular_count.sv" "$ip_dir/tb/sync_fifo_circular_count_tb.sv"
xelab sync_fifo_circular_count_tb -s fifo_sim -debug typical
: > xsim.log
if (( wave )); then
    # XSim autoloads the snapshot's WCFG. Preserve it before adding fresh traces.
    if [[ -f fifo_sim.wcfg ]]; then
        mkdir -p previous-wave
        mv -- fifo_sim.wcfg previous-wave/
    fi
    xsim fifo_sim -tclbatch "$ip_dir/scripts/circular_count_wave.tcl" -wdb fifo_sim.wdb -log xsim.log
else
    xsim fifo_sim -runall -log xsim.log
fi

if ! grep -qx 'ALL TESTS PASSED' xsim.log; then
    printf 'Simulation failed or stopped early. See %s/xsim.log.\n' "$build_dir" >&2
    exit 1
fi

if (( wave )) && [[ ! -s fifo_sim.wdb || ! -s fifo_sim.wcfg ]]; then
    printf 'Waveform capture is incomplete. See %s/xsim.log.\n' "$build_dir" >&2
    exit 1
fi
