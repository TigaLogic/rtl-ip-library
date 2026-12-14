# 同步 FIFO

[仓库首页](../README.zh-CN.md) · [English summary](#english-summary)

| 实现 | 存储和读出 | XSim 2024.1.1 |
|---|---|---|
| [环形计数器 FIFO](#环形计数器-fifo) | 位宽可配置，默认 8 位、深度固定为 4，指针寻址，寄存器读出 | TC01–TC11 通过 |
| [环形回绕位 FIFO](#环形回绕位-fifo) | 位宽可配置，默认 8 位、深度固定为 4，扩展指针判空满，寄存器读出 | 160 组指针、占用量和请求组合通过 |
| [移位寄存器 FIFO](#移位寄存器-fifo) | 位宽和深度可配置，写入时移位，首字直通（FWFT） | D01–D12 和覆盖检查通过 |

## 环形计数器 FIFO

`sync_fifo_circular_count` 在读请求被接受后更新 `dout`。空读和空闲时，`dout` 保持上次的值。复位清零读写指针、占用计数和 `dout`。`count` 是 3 位内部信号。[RTL 源码](rtl/sync_fifo_circular_count.sv)

两个环形版的 `din`、`dout` 和存储条目都使用 `DATA_WIDTH` 位。该参数默认为 8，可在实例化时通过 `#(.DATA_WIDTH(16))` 指定其他正整数位宽。两版的深度均为 4。

```text
din ──▶ mem[wr_ptr]    mem[rd_ptr] ──▶ dout 寄存器 ──▶ dout
          写入时推进指针     读出时推进指针
                   count ──▶ full / empty
```

两根 2 位指针分别从 0 到 3 回绕，每次接受操作只更新对应指针。空和满时都可能出现读写指针相等。

| 满空方案 | 深度 4 时的判断 |
|---|---|
| 占用计数器 | 两根 2 位指针负责寻址，`count == 0` 判空，`count == 4` 判满。占用量也可以用于 `almost_full` 等阈值。 |
| 扩展指针 | 给每根指针加 1 位记录回绕。3 位全相等判空，低 2 位相等且最高位不同判满。 |

## 环形回绕位 FIFO

`sync_fifo_circular_wrap` 沿用计数器版的端口、`DATA_WIDTH` 参数和寄存器读出。每根指针的低 2 位用于访问 `mem[0:3]`，最高位记录地址回绕。接受读写时，对应的 3 位指针加 1，地址从 `3` 回到 `0` 时最高位翻转。`full` 和 `empty` 直接由指针比较得到。[RTL 源码](rtl/sync_fifo_circular_wrap.sv)

| 状态 | `wr_ptr` | `rd_ptr` | 判断 |
|---|---|---|---|
| 复位后 | `000` | `000` | 指针全相等，空 |
| 写入 4 项后 | `100` | `000` | 地址相等，回绕位不同，满 |
| 读出 4 项后 | `100` | `100` | 指针全相等，空 |

回绕位版适合只需满空标志的场合。需要直接读取占用量或生成占用阈值时，计数器版更方便。这里依靠二进制自然溢出回绕，适用于深度为二次幂的环形缓冲区。

## 移位寄存器 FIFO

`sync_fifo_shift` 的 `DATA_WIDTH` 和 `DEPTH` 默认分别为 8 和 4。两者须为正整数，`DEPTH + 1` 须能用 `integer` 表示。支持深度 1 和非二次幂深度。`wr_data` 和 `rd_data` 各为 `DATA_WIDTH` 位，`count` 输出为 `$clog2(DEPTH + 1)` 位。Vivado XSim 结果对应默认配置。[RTL 源码](rtl/sync_fifo_shift.sv)

每次接受写入，新数据放进 `mem[0]`，旧数据向高索引移位。仅接受读请求时，只减少 `count`。有效数据占据 `mem[0]` 到 `mem[count-1]`，所以 `count` 同时用于选择队首和判满空。

```text
wr_data ──▶ mem[0] ──▶ mem[1] ──▶ …    写入时移位
count ──▶ 队首选择 mem[count-1] ──▶ rd_data
count ──▶ full / empty             空时 rd_data 为 0
```

`count == DEPTH` 判满，`count == 0` 判空。非空时 `rd_data` 已呈现最旧数据，接收端在读请求被接受的上升沿消费该值。复位清零 `count`，空状态由组合逻辑将 `rd_data` 置零。

## 共用控制规则

三个实现都在 `clk` 上升沿操作。`rst` 同步高有效，优先于 `wr_en` 和 `rd_en`。复位清除队列状态，存储阵列可保留旧值。正常工作时，使用时钟沿之前的 `full` 和 `empty` 分别判断能否接受写入和读取。

| 同时发送读写请求时的沿前状态 | 接受的操作 | 占用量变化 |
|---|---|---:|
| 空 | 只写 | +1 |
| 部分占用 | 读和写 | 0 |
| 满 | 只读 | −1 |

## Vivado XSim

使用 Vivado 2024.1。在仓库根目录执行，先把示例路径换成实际安装路径。

```bash
source /path/to/Vivado/2024.1/settings64.sh
./sync_fifo/scripts/circular_count_run_sim.sh --wave
./sync_fifo/scripts/circular_wrap_run_sim.sh --wave
./sync_fifo/scripts/shift_run_sim.sh --wave
```

省略 `--wave` 可单独运行自检。生成的波形数据库、查看配置和日志位于 `sync_fifo/build/`。从仓库根目录可分别打开各版波形。

```bash
(cd sync_fifo/build/circular_count/sim && xsim fifo_sim.wdb -gui -view fifo_sim.wcfg)
(cd sync_fifo/build/circular_wrap/sim && xsim fifo_wrap_sim.wdb -gui -view fifo_wrap_sim.wcfg)
(cd sync_fifo/build/shift/xsim && xsim fifo_shift_sim.wdb -gui -view fifo_shift_sim.wcfg)
```

## 验证与波形

| 实现 | 检查策略和通过标准 |
|---|---|
| 环形计数器 FIFO | 检查复位优先级、基本读写、满写和空读、指针回绕，以及三种占用状态下的同时读写。TC01–TC11 均通过且打印 `ALL TESTS PASSED`。[自检测试平台](tb/sync_fifo_circular_count_tb.sv#L87) |
| 环形回绕位 FIFO | 用 1、8、16 和 32 位配置与计数器版逐拍比较 `full`、`empty` 和 `dout`。每种位宽都覆盖 8 个读指针值、5 个占用量和 4 种请求组合，并检查指针更新、复位优先级和最高位读回。[自检测试平台](tb/sync_fifo_circular_wrap_tb.sv) |
| 移位寄存器 FIFO | 使用独立队列检查时钟沿前后的队首、计数和标志，覆盖 FWFT、不同占用状态下的复位、满写和空读、连续读写及数据模式。D01–D12 和覆盖检查均通过，覆盖默认配置的每个占用状态和全部读写请求组合。[自检测试平台](tb/sync_fifo_shift_tb.sv#L49) |

### 环形 FIFO 波形

写满后拒绝第 5 次写入，再按序读出 `1、2、3、4`。空时发起读请求，`dout` 保持 `4`。

![Vivado XSim 环形 FIFO 波形](reports/circular_count/waveforms/simulation.png)

### 回绕位 FIFO 波形

首次写满时，`wr_ptr` 从 `011` 变为 `100`，`wr_addr` 回到 `0`，`full` 拉高。读出第 4 项后，`rd_ptr` 也变为 `100`，两根指针相等，`empty` 拉高。

![Vivado XSim 回绕位 FIFO 波形](reports/circular_wrap/waveforms/simulation.png)

### 移位 FIFO 波形

在 `rd_en` 拉高前，`rd_data` 已显示首字 `1`。FIFO 写满后拒绝写入 `5`，随后按序读出 `1、2、3、4`。完整的定向仿真检查了 501 个上升沿。

![Vivado XSim 移位 FIFO 波形](reports/shift/waveforms/simulation.png)

## 参考代码

- 对照读写指针回绕和占用计数。[Nandland Register-Based FIFO](https://nandland.com/register-based-fifo/) · [NyuziProcessor 同步 FIFO](https://github.com/jbush001/NyuziProcessor/blob/master/hardware/core/sync_fifo.sv#L91-L133)
- 对照扩展指针的回绕位和空满比较。[OpenTitan 同步 FIFO 指针](https://github.com/lowRISC/opentitan/blob/master/hw/ip/prim/rtl/prim_fifo_sync_cnt.sv#L34-L58)
- 对照不同深度的指针回绕、同拍读写及读出路径。[PULP Common Cells FIFO](https://github.com/pulp-platform/common_cells/blob/master/src/cc_fifo.sv) · [ZipCPU 同步 FIFO](https://github.com/ZipCPU/wb2axip/blob/master/rtl/sfifo.v)

## English summary

The two circular FIFOs store four words with a configurable data width that defaults to 8 bits. Both use registered read outputs. One derives the flags from an occupancy counter and the other compares pointers extended with a wrap bit. The shift FIFO has configurable width and depth and presents the oldest word before a read request (FWFT). All three passed their behavioral tests in Vivado XSim 2024.1.1.

[Run XSim](#vivado-xsim) · [Counter-based waveform](#环形-fifo-波形) · [Wrap-bit waveform](#回绕位-fifo-波形) · [Shift FIFO waveform](#移位-fifo-波形)
