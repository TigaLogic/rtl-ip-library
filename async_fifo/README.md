# Asynchronous FIFO — Phase 1 / Lab 02

[English](README.md) | [简体中文](README.zh-CN.md)

[Repository home](../README.md)

`async_fifo` uses independent write and read clocks, with a default data width
of 8 bits and a depth of 8 entries. The default configuration passed TC01–TC10
and the coordinated reset-with-unread-data check on Vivado XSim 2024.1.1.
[Simulation record](reports/simulation.txt) · [Raw simulation log copy](reports/xsim.txt)

## Interface and architecture

`DATA_WIDTH` must be a positive integer. `DEPTH` must be a power of two and at
least 4. The [RTL](rtl/async_fifo.sv) uses dual-clock storage, binary address
pointers, registered Gray pointers, and two-stage pointer synchronizers.
`full` is generated in the write domain and `empty` in the read domain. Operations
in the opposite domain affect local flags only after pointer synchronization.

| Clock domain | Interface | Behavior |
|---|---|---|
| Write | `wr_clk`, `wr_rst_n`, `wr_en`, `wr_data`, `full` | After local reset release, a rising write-clock edge accepts a write when `wr_en && !full`; writes while full are rejected |
| Read | `rd_clk`, `rd_rst_n`, `rd_en`, `rd_data`, `rd_valid`, `empty` | After local reset release, a rising read-clock edge accepts a read when `rd_en && !empty`; data and `rd_valid` update after that edge |

`rd_data` is a registered read output. It holds its previous value during idle
cycles and rejected empty reads. `rd_valid` indicates whether a read was accepted
in that read-clock cycle. `rd_data` is zero after reset until the first accepted
read. The memory array itself is not reset.

Both resets are active low, with asynchronous assertion and synchronous release
through two registers in each local clock domain. Coordinate both resets and
wait for both domains to initialize before requesting transfers. Resetting during
operation discards unread data.

## Directory layout and simulation

```text
async_fifo/
├── README.md
├── README.zh-CN.md
├── rtl/async_fifo.sv
├── tb/async_fifo_tb.sv
├── scripts/
│   ├── run_sim.sh
│   └── wave.tcl
├── reports/
│   ├── simulation.txt
│   ├── xvlog.txt
│   ├── xelab.txt
│   └── xsim.txt
└── build/xsim/run.XXXXXXXX/  # Generated, ignored by Git
```

Run from the repository root, replacing the Vivado path with your installation:

```bash
source /path/to/Vivado/2024.1/settings64.sh
bash async_fifo/scripts/run_sim.sh
```

The script creates a separate directory for each run, saves `xvlog.log`,
`xelab.log`, `xsim.log`, `async_fifo.wdb`, and `async_fifo.wcfg`, and prints their
paths. Passing requires all 10 test-case PASS markers, the final success marker,
and nonempty WDB and WCFG files. `wave.tcl` records DUT signals from time zero
and saves a view of the interfaces, pointers, Gray synchronization chains, and
full/empty flags.

After simulation, use the command printed after `Open waveforms:` to view the
waveforms. Alternatively, run the following from the repository root, replacing
`run.XXXXXXXX` with the actual directory printed by the script:

```bash
run_dir="async_fifo/build/xsim/run.XXXXXXXX"
xsim "$run_dir/async_fifo.wdb" -gui -view "$run_dir/async_fifo.wcfg"
```

## Verification results

The [testbench](tb/async_fifo_tb.sv) uses an independent reference queue to check
accepted transfers, data order, pointer updates, Gray encoding, `rd_valid`, and
output stability when no read is accepted. The read clock has a 250 ps phase
offset so that write and read rising edges do not coincide during these tests.

| Case | Check | Result |
|---|---|---|
| TC01 | Reset state and asynchronous reset assertion | PASS |
| TC02 | Basic writes and reads in FIFO order | PASS |
| TC03 | Full usable capacity of 8 entries | PASS |
| TC04 | Empty flag after draining all entries | PASS |
| TC05 | Reject 3 extra writes while full without corrupting queued data | PASS |
| TC06 | Reject 3 extra reads while empty without advancing the read pointer | PASS |
| TC07 | Four fill/drain rounds without reset, with multiple pointer wraps | PASS |
| TC08 | Writer faster than reader (125 MHz / approximately 55.56 MHz) | PASS: 46 writes accepted, 50 rejected |
| TC09 | Reader faster than writer (125 MHz / approximately 55.56 MHz) | PASS: 63 reads accepted, 73 rejected |
| TC10 | Random requests and data in both domains, 400 stimulus cycles per domain followed by draining | PASS: 178 writes, 178 reads |

TC01 also includes a coordinated reset check with 2 unread entries. TC05 runs
before TC04 to check overflow protection before draining the FIFO. Simulation
finished normally at 13074.25 ns with `$finish`, printed
`ALL ASYNC FIFO TESTS PASSED`, and the run script returned 0.

Verification covers behavioral simulation of the default 8-bit, 8-entry
configuration. Synthesis, physical CDC/timing checks, and FPGA validation have
not been performed.
