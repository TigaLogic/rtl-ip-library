# 异步 FIFO — Phase 1 / Lab 02

[English](README.md) | [简体中文](README.zh-CN.md)

[仓库首页](../README.zh-CN.md)

`async_fifo` 使用独立的写时钟和读时钟，默认数据宽度为 8、深度为 8。
默认配置已在本机 Vivado XSim 2024.1.1 通过 TC01–TC10 和带未读数据的协调复位检查。
[实际验证记录](reports/simulation.txt) · [原始仿真日志副本](reports/xsim.txt)

## 接口与架构

参数 `DATA_WIDTH` 必须为正整数，`DEPTH` 必须为不小于 4 的二次幂。
[RTL](rtl/async_fifo.sv) 使用双时钟存储、二进制地址指针、寄存的 Gray 指针和两级跨域同步器。
`full` 在写时钟域生成，`empty` 在读时钟域生成；对端操作经过同步后才反映在本地标志中。

| 时钟域 | 接口 | 行为 |
|---|---|---|
| 写 | `wr_clk`, `wr_rst_n`, `wr_en`, `wr_data`, `full` | 本地复位释放后，写时钟上升沿在 `wr_en && !full` 时接受写入；满写被拒绝 |
| 读 | `rd_clk`, `rd_rst_n`, `rd_en`, `rd_data`, `rd_valid`, `empty` | 本地复位释放后，读时钟上升沿在 `rd_en && !empty` 时接受读取；数据和 `rd_valid` 在该沿后更新 |

`rd_data` 为寄存器读出；空读或空闲时保持上次读出的值，`rd_valid` 表示该读周期是否接受读取。
复位后第一次成功读取之前，`rd_data` 为零。存储阵列本身不复位。

两侧复位均低有效、异步置位，并在各自时钟域通过两级寄存器同步释放。
使用者须协调两侧复位，并等待两个域初始化后再发起传输；运行中复位会丢弃未读数据。

## 目录与运行方式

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
└── build/xsim/run.XXXXXXXX/  # 自动生成，Git 忽略
```

在仓库根目录执行，将 Vivado 安装路径替换为本机路径：

```bash
source /path/to/Vivado/2024.1/settings64.sh
bash async_fifo/scripts/run_sim.sh
```

脚本为每次执行创建独立目录，保存 `xvlog.log`、`xelab.log`、`xsim.log`、
`async_fifo.wdb` 和 `async_fifo.wcfg`，并打印实际路径。
通过条件包含全部 10 项 PASS 标记、最终成功标记，以及非空的 WDB 和 WCFG。
`wave.tcl` 从零时刻记录 DUT 信号，并保存接口、指针、Gray 同步链和满空标志的查看配置。

运行结束后，可使用脚本打印的 `Open waveforms:` 命令查看波形。
也可从仓库根目录执行下面的命令，将 `run.XXXXXXXX` 替换为脚本输出的实际目录：

```bash
run_dir="async_fifo/build/xsim/run.XXXXXXXX"
xsim "$run_dir/async_fifo.wdb" -gui -view "$run_dir/async_fifo.wcfg"
```

## 实际验证结果

[测试平台](tb/async_fifo_tb.sv) 使用独立参考队列逐次比较被接受的读写，检查数据顺序、
指针更新、Gray 编码、`rd_valid` 和未接受读取时的数据保持。
读时钟具有 250 ps 相位偏移，测试期间读写上升沿不重合。

| 用例 | 检查内容 | 结果 |
|---|---|---|
| TC01 | 复位状态、异步复位置位 | PASS |
| TC02 | 基本写入与按序读取 | PASS |
| TC03 | 可用容量达到完整的 8 项 | PASS |
| TC04 | 全部读出后判空 | PASS |
| TC05 | 满时拒绝额外 3 次写入，已有数据不受破坏 | PASS |
| TC06 | 空时拒绝额外 3 次读取，读指针不前进 | PASS |
| TC07 | 不复位连续 4 轮写满、读空，指针多次回绕 | PASS |
| TC08 | 写快读慢（125 MHz / 约 55.56 MHz） | PASS：接受写入 46 次，拒绝写入 50 次 |
| TC09 | 读快写慢（125 MHz / 约 55.56 MHz） | PASS：读取 63 次，拒绝读取 73 次 |
| TC10 | 两域随机请求与随机数据，各驱动 400 周期并排空 | PASS：写入 178 次，读取 178 次 |

TC01 还包含带 2 项未读数据的协调复位检查。TC05 在 TC04 之前执行，以先检查满写保护再排空。
仿真于 13074.25 ns 正常 `$finish`，打印 `ALL ASYNC FIFO TESTS PASSED`，运行脚本返回 0。

验证范围为默认 8 位、深度 8 配置的行为仿真。综合、CDC/时序约束分析和 FPGA 验证尚未执行。
