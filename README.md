# RTL IP Library

[English](README.md) | [简体中文](README.zh-CN.md)

A personal library of reusable SystemVerilog and Verilog IP for digital IC and
FPGA development. This project supports learning, engineering practice, hardware
architecture exploration, and sharing technical progress publicly.

## Objectives

- Develop reusable RTL cores with clear interfaces and documented behavior.
- Practice specification, architecture, implementation, and verification.
- Build experience with synthesis, timing analysis, and FPGA validation.
- Maintain reproducible, independently usable IP projects with honest status reporting.

## Long-term technical roadmap

1. Digital logic and reusable RTL IP development
2. RISC-V processor design
3. SoC and MCU development
4. Network-on-Chip (NoC)
5. Heterogeneous computing: DSP, NPU, and GPU
6. High-speed interconnect
7. Communication-compute co-designed SoC

These are learning and development directions, not completed deliverables. New IP
directories will be added only when development begins.

## IP core index

| IP Core | Category | RTL | Behavioral verification | FPGA |
|---------|----------|-----|-------------------------|------|
| [Lab 01: Circular-buffer synchronous FIFO](sync_fifo/README.md#counter-based-circular-fifo) | FIFO | Implemented | XSim 2024.1.1, TC01–TC11 passed | Deferred |
| [Wrap-bit circular FIFO](sync_fifo/README.md#wrap-bit-circular-fifo) | FIFO | Implemented | XSim 2024.1.1, 160 pointer, occupancy, and request combinations passed | Deferred |
| [Shift-register synchronous FIFO](sync_fifo/README.md#shift-register-fifo) | FIFO | Implemented | XSim 2024.1.1, D01–D12 passed | Deferred |
| [Lab 02: Asynchronous FIFO](async_fifo/README.md) | FIFO | Implemented | XSim 2024.1.1, TC01–TC10 passed (8-bit, depth 8) | Deferred |

## Development workflow

Each IP follows this standard workflow:

1. **Requirement Analysis** — define intended use, scope, and constraints.
2. **Design Specification** — document interfaces, parameters, and observable behavior.
3. **Hardware Architecture** — describe storage, datapath, control, and design choices.
4. **RTL Implementation** — implement the specified hardware.
5. **Verification Plan** — define scenarios, expected results, and completion criteria.
6. **Directed Testing** — check basic operation and boundary conditions.
7. **Golden Model** — develop an independent reference model when appropriate.
8. **Randomized Verification** — compare broader stimulus against expected behavior.
9. **Behavioral Simulation** — run and review simulation results and waveforms.
10. **Synthesis** — inspect inferred hardware and resource usage.
11. **Timing Analysis** — review constraints and timing results.
12. **FPGA Validation, when applicable** — validate on the target board.
13. **Documentation and Release** — record results, limitations, and reuse instructions.

Update status only when supported by actual implementation and validation evidence.

## Development environment

| Item | Environment or status |
|------|----------------------|
| Operating system | Ubuntu 22.04 LTS |
| HDL | SystemVerilog / Verilog |
| Vivado behavioral simulation and waveforms | Vivado 2024.1; verified with XSim 2024.1.1 |
| FPGA validation | Deferred |
| Planned reference model languages | Python and C++ |
| Documentation language | English and Simplified Chinese |

The [synchronous FIFO README](sync_fifo/README.md#vivado-xsim) covers its three variants. The [asynchronous FIFO README](async_fifo/README.md) covers Lab 02, its independent clock domains, and simulation evidence.

## Run behavioral simulation

Run from the repository root. Replace the Vivado path with your installation
path and load the environment first:

```bash
source /path/to/Vivado/2024.1/settings64.sh

bash sync_fifo/scripts/circular_count_run_sim.sh
bash sync_fifo/scripts/circular_wrap_run_sim.sh
bash sync_fifo/scripts/shift_run_sim.sh
bash async_fifo/scripts/run_sim.sh
```

Add `--wave` to a synchronous FIFO command to save waveforms. The asynchronous
FIFO script saves WDB and WCFG files by default and prints the log paths and
waveform opening command. Generated output stays in each IP's ignored `build/`
directory. Selected verification evidence is kept under each IP's `reports/`.

## Repository organization

Group related implementations under one IP family. The
[synchronous FIFO family](sync_fifo/README.md) shares `rtl/` and `tb/`
directories. Script names identify the variant. Waveform screenshots and generated
outputs are grouped by variant.

Lab 02 uses a separate `async_fifo/` directory with `rtl/`, `tb/`, `scripts/`,
and `reports/`. Generated logs and waveforms stay under its ignored `build/`.

```text
rtl-ip-library/
├── README.md
├── README.zh-CN.md
├── AGENTS.md
├── .gitignore
├── sync_fifo/
│   ├── README.md
│   ├── README.zh-CN.md
│   ├── rtl/
│   │   ├── sync_fifo_shift.sv
│   │   ├── sync_fifo_circular_wrap.sv
│   │   └── sync_fifo_circular_count.sv
│   ├── tb/
│   │   ├── sync_fifo_shift_tb.sv
│   │   ├── sync_fifo_circular_wrap_tb.sv
│   │   └── sync_fifo_circular_count_tb.sv
│   ├── scripts/
│   │   ├── shift_run_sim.sh
│   │   ├── shift_wave.tcl
│   │   ├── circular_wrap_run_sim.sh
│   │   ├── circular_wrap_wave.tcl
│   │   ├── circular_count_run_sim.sh
│   │   └── circular_count_wave.tcl
│   └── reports/
│       ├── shift/
│       ├── circular_wrap/
│       └── circular_count/
└── async_fifo/
    ├── README.md
    ├── README.zh-CN.md
    ├── rtl/async_fifo.sv
    ├── tb/async_fifo_tb.sv
    ├── scripts/
    │   ├── run_sim.sh
    │   └── wave.tcl
    └── reports/
```

Follow this layout for future IP cores. Add formal verification, assertions,
FPGA integration, or benchmark directories only when needed. Avoid unnecessary
dependencies and nested Git repositories.

Repository collaboration and verification conventions are documented in [AGENTS.md](AGENTS.md).

Keep sources, models, Tcl/Python scripts, XDC constraints, documentation,
and selected waveform screenshots and synthesis/timing reports under version
control. Ignore generated build and tool output, caches, and private configuration.
Place selected evidence in each IP's `reports/` directories; PNG/SVG screenshots
and `.rpt`, `.txt`, or PDF reports are not excluded by the ignore rules.

## Current development status

Lab 01's four-entry circular-buffer FIFO passed TC01–TC11 at its default 8-bit width on
Vivado XSim 2024.1.1. The wrap-bit FIFO passed 160 combinations of read pointer,
occupancy, and requests against the counter-based FIFO. The default shift-register
FIFO configuration passed D01–D12.

Lab 02's asynchronous FIFO passed TC01–TC10 and the coordinated reset-with-data
check at its default 8-bit width and depth 8. Random traffic completed 178 writes
and 178 reads. See the [actual simulation results](async_fifo/reports/simulation.txt)
for logs and waveform paths. This covers behavioral simulation of the default
configuration; synthesis, physical CDC/timing checks, and FPGA validation remain pending.

No license has been added at this stage.
