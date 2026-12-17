# Synchronous FIFO

[English](README.md) | [简体中文](README.zh-CN.md)

[Repository home](../README.md)

| Implementation | Storage and read behavior | XSim 2024.1.1 |
|---|---|---|
| [Counter-based circular FIFO](#counter-based-circular-fifo) | Configurable width, default 8 bits; fixed depth of 4; pointer addressing and registered read output | TC01–TC11 passed |
| [Wrap-bit circular FIFO](#wrap-bit-circular-fifo) | Configurable width, default 8 bits; fixed depth of 4; extended pointers for full/empty detection and registered read output | 160 pointer, occupancy, and request combinations passed |
| [Shift-register FIFO](#shift-register-fifo) | Configurable width and depth; shifts on writes; first-word fall-through (FWFT) | D01–D12 and coverage checks passed |

## Counter-based circular FIFO

`sync_fifo_circular_count` updates `dout` after an accepted read request. During
empty reads and idle cycles, `dout` holds its previous value. Reset clears the
read/write pointers, occupancy count, and `dout`. The internal `count` signal is
3 bits wide. [RTL source](rtl/sync_fifo_circular_count.sv)

Both circular implementations use `DATA_WIDTH` bits for `din`, `dout`, and each
storage entry. The parameter defaults to 8 and supports other positive integer
widths, for example through `#(.DATA_WIDTH(16))`. Both have a fixed depth of 4.

```text
din ──▶ mem[wr_ptr]    mem[rd_ptr] ──▶ dout register ──▶ dout
          advance on write    advance on read
                   count ──▶ full / empty
```

The two 2-bit pointers wrap from 3 to 0. Each accepted operation updates only its
corresponding pointer. The read and write pointers can be equal when either
empty or full.

| Full/empty scheme | Detection at depth 4 |
|---|---|
| Occupancy counter | Two 2-bit pointers address the memory; `count == 0` indicates empty and `count == 4` indicates full. Occupancy can also support thresholds such as `almost_full`. |
| Extended pointers | An extra bit tracks address wraparound. Equality of all 3 bits indicates empty; equal lower 2 bits and different most significant bits indicate full. |

## Wrap-bit circular FIFO

`sync_fifo_circular_wrap` uses the same ports, `DATA_WIDTH` parameter, and
registered read behavior as the counter-based implementation. Each pointer's
lower 2 bits address `mem[0:3]`, while the most significant bit tracks address
wraparound. An accepted write or read increments its corresponding 3-bit pointer
by 1. When the address wraps from `3` to `0`, the most significant bit toggles.
Pointer comparisons directly determine `full` and `empty`.
[RTL source](rtl/sync_fifo_circular_wrap.sv)

| State | `wr_ptr` | `rd_ptr` | Interpretation |
|---|---|---|---|
| After reset | `000` | `000` | All pointer bits equal: empty |
| After writing 4 entries | `100` | `000` | Addresses equal, wrap bits different: full |
| After reading all 4 entries | `100` | `100` | All pointer bits equal: empty |

The wrap-bit implementation suits applications that only need full/empty flags.
The counter-based implementation is more convenient when occupancy or occupancy
thresholds are needed. Natural binary overflow provides wraparound here, which
applies to circular buffers with power-of-two depths.

## Shift-register FIFO

`sync_fifo_shift` defaults to `DATA_WIDTH = 8` and `DEPTH = 4`. Both parameters
must be positive integers, and `DEPTH + 1` must fit in an `integer`. Depth 1 and
non-power-of-two depths are supported. `wr_data` and `rd_data` are each
`DATA_WIDTH` bits wide. The `count` output is `$clog2(DEPTH + 1)` bits wide.
The Vivado XSim results apply to the default configuration.
[RTL source](rtl/sync_fifo_shift.sv)

Each accepted write places the new entry in `mem[0]` and shifts older entries
toward higher indices. When only a read is accepted, only `count` decreases.
Valid entries occupy `mem[0]` through `mem[count-1]`, so `count` selects the head
entry as well as determining full and empty.

```text
wr_data ──▶ mem[0] ──▶ mem[1] ──▶ …    shift on write
count ──▶ head selection mem[count-1] ──▶ rd_data
count ──▶ full / empty             rd_data is 0 when empty
```

`count == DEPTH` indicates full and `count == 0` indicates empty. When nonempty,
`rd_data` already presents the oldest entry, which the receiver consumes at the
rising edge that accepts a read request. Reset clears `count`; combinational
logic drives `rd_data` to zero when empty.

## Common control rules

All three implementations operate on the rising edge of `clk`. `rst` is
synchronous, active high, and takes priority over `wr_en` and `rd_en`. Reset
clears the queue state; the memory array may retain old values. During normal
operation, write and read acceptance depend on the pre-edge `full` and `empty`
flags, respectively.

| Pre-edge state with simultaneous read/write requests | Accepted operations | Occupancy change |
|---|---|---:|
| Empty | Write only | +1 |
| Partially occupied | Read and write | 0 |
| Full | Read only | −1 |

## Vivado XSim

Use Vivado 2024.1. Run from the repository root after replacing the example
installation path with your actual path.

```bash
source /path/to/Vivado/2024.1/settings64.sh
./sync_fifo/scripts/circular_count_run_sim.sh --wave
./sync_fifo/scripts/circular_wrap_run_sim.sh --wave
./sync_fifo/scripts/shift_run_sim.sh --wave
```

Omit `--wave` to run only the self-checking simulation. Generated waveform
databases, view configurations, and logs are stored under `sync_fifo/build/`.
Open each implementation's waveforms from the repository root:

```bash
(cd sync_fifo/build/circular_count/sim && xsim fifo_sim.wdb -gui -view fifo_sim.wcfg)
(cd sync_fifo/build/circular_wrap/sim && xsim fifo_wrap_sim.wdb -gui -view fifo_wrap_sim.wcfg)
(cd sync_fifo/build/shift/xsim && xsim fifo_shift_sim.wdb -gui -view fifo_shift_sim.wcfg)
```

## Verification and waveforms

| Implementation | Verification strategy and pass criteria |
|---|---|
| Counter-based circular FIFO | Checks reset priority, basic reads/writes, full writes and empty reads, pointer wraparound, and simultaneous requests in all three occupancy states. TC01–TC11 passed and printed `ALL TESTS PASSED`. [Self-checking testbench](tb/sync_fifo_circular_count_tb.sv#L87) |
| Wrap-bit circular FIFO | Compares `full`, `empty`, and `dout` cycle by cycle against the counter-based implementation at widths of 1, 8, 16, and 32 bits. Each width covers 8 read-pointer values, 5 occupancy levels, and 4 request combinations, with checks of pointer updates, reset priority, and most significant data-bit readback. [Self-checking testbench](tb/sync_fifo_circular_wrap_tb.sv) |
| Shift-register FIFO | Uses an independent queue to check the head entry, count, and flags before and after clock edges. Covers FWFT, reset at different occupancy levels, full writes and empty reads, consecutive transfers, and data patterns. D01–D12 and coverage checks passed, covering every occupancy level and all read/write request combinations in the default configuration. [Self-checking testbench](tb/sync_fifo_shift_tb.sv#L49) |

### Counter-based FIFO waveform

After filling the FIFO, the fifth write is rejected. Entries `1, 2, 3, 4` are
then read in order. An empty read leaves `dout` holding `4`.

![Vivado XSim counter-based FIFO waveform](reports/circular_count/waveforms/simulation.png)

### Wrap-bit FIFO waveform

On the first fill, `wr_ptr` changes from `011` to `100`, `wr_addr` wraps to `0`,
and `full` asserts. After the fourth entry is read, `rd_ptr` also becomes `100`;
the pointers match and `empty` asserts.

![Vivado XSim wrap-bit FIFO waveform](reports/circular_wrap/waveforms/simulation.png)

### Shift FIFO waveform

Before `rd_en` asserts, `rd_data` already presents the first entry, `1`. The full
FIFO rejects a write of `5`, then reads out `1, 2, 3, 4` in order. The complete
directed simulation checked 501 rising edges.

![Vivado XSim shift FIFO waveform](reports/shift/waveforms/simulation.png)

## Reference code

- Pointer wraparound and occupancy counting: [Nandland Register-Based FIFO](https://nandland.com/register-based-fifo/) · [NyuziProcessor synchronous FIFO](https://github.com/jbush001/NyuziProcessor/blob/master/hardware/core/sync_fifo.sv#L91-L133)
- Extended wrap bits and full/empty comparisons: [OpenTitan synchronous FIFO pointers](https://github.com/lowRISC/opentitan/blob/master/hw/ip/prim/rtl/prim_fifo_sync_cnt.sv#L34-L58)
- Pointer wraparound at different depths, simultaneous reads/writes, and read paths: [PULP Common Cells FIFO](https://github.com/pulp-platform/common_cells/blob/master/src/cc_fifo.sv) · [ZipCPU synchronous FIFO](https://github.com/ZipCPU/wb2axip/blob/master/rtl/sfifo.v)
