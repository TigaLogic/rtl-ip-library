# RTL IP 库

[English](README.md) | [简体中文](README.zh-CN.md)

这是一个面向数字 IC 和 FPGA 开发的个人可复用 SystemVerilog / Verilog IP 库，
用于学习、工程实践、硬件架构探索，以及公开分享技术进展。

## 项目目标

- 开发接口清晰、行为有据可查的可复用 RTL IP 核。
- 实践规格定义、架构设计、RTL 实现和验证的完整流程。
- 积累综合、时序分析和 FPGA 验证经验。
- 维护可复现、可独立使用的 IP 项目，并如实记录开发状态。

## 长期技术路线

1. 数字逻辑与可复用 RTL IP 开发
2. RISC-V 处理器设计
3. SoC 与 MCU 开发
4. 片上网络（NoC）
5. 异构计算：DSP、NPU 和 GPU
6. 高速互连
7. 通信与计算协同设计的 SoC

以上是学习与开发方向，并非已经完成的交付成果。只有在实际开始开发时，
才会添加对应的 IP 目录。

## IP 核索引

| IP 核 | 类别 | RTL | 行为验证 | FPGA |
|-------|------|-----|----------|------|
| [Lab 01：循环指针同步 FIFO](sync_fifo/README.zh-CN.md#环形计数器-fifo) | FIFO | 已实现 | XSim 2024.1.1，TC01–TC11 通过 | 暂缓 |
| [环形回绕位 FIFO](sync_fifo/README.zh-CN.md#环形回绕位-fifo) | FIFO | 已实现 | XSim 2024.1.1，160 组指针、占用量和请求组合通过 | 暂缓 |
| [移位寄存器同步 FIFO](sync_fifo/README.zh-CN.md#移位寄存器-fifo) | FIFO | 已实现 | XSim 2024.1.1，D01–D12 通过 | 暂缓 |
| [Lab 02：异步 FIFO](async_fifo/README.zh-CN.md) | FIFO | 已实现 | XSim 2024.1.1，8 位、深度 8，TC01–TC10 通过 | 暂缓 |

## 开发流程

每个 IP 遵循以下标准流程：

1. **需求分析**：明确预期用途、范围和约束。
2. **设计规格**：记录接口、参数和外部可观察行为。
3. **硬件架构**：描述存储结构、数据通路、控制逻辑和设计取舍。
4. **RTL 实现**：实现规格定义的硬件。
5. **验证计划**：定义测试场景、预期结果和完成标准。
6. **定向测试**：检查基本功能和边界条件。
7. **参考模型（Golden Model）**：按需开发独立参考模型。
8. **随机验证**：使用更广泛的激励，将实际行为与预期行为进行比较。
9. **行为仿真**：运行仿真，检查结果和波形。
10. **综合**：检查推导出的硬件结构和资源使用情况。
11. **时序分析**：检查约束和时序结果。
12. **FPGA 验证（适用时）**：在目标开发板上验证。
13. **文档与发布**：记录结果、局限和复用方法。

只有在实际实现和验证证据支持时，才更新开发状态。

## 开发环境

| 项目 | 环境或状态 |
|------|----------------|
| 操作系统 | Ubuntu 22.04 LTS |
| 硬件描述语言 | SystemVerilog / Verilog |
| Vivado 行为仿真和波形 | Vivado 2024.1，实际验证版本为 XSim 2024.1.1 |
| FPGA 验证 | 暂缓 |
| 参考模型语言规划 | Python 和 C++ |
| 文档语言 | 简体中文和英文 |

三种同步 FIFO 的规格、架构、验证结果和波形记录在[同步 FIFO README](sync_fifo/README.zh-CN.md#vivado-xsim) 中。
[异步 FIFO README](async_fifo/README.zh-CN.md) 记录 Lab 02 的独立时钟域、运行方式和仿真证据。

## 运行行为仿真

在仓库根目录执行。先将 Vivado 路径替换为本机安装路径，并加载环境：

```bash
source /path/to/Vivado/2024.1/settings64.sh

bash sync_fifo/scripts/circular_count_run_sim.sh
bash sync_fifo/scripts/circular_wrap_run_sim.sh
bash sync_fifo/scripts/shift_run_sim.sh
bash async_fifo/scripts/run_sim.sh
```

同步 FIFO 脚本添加 `--wave` 可保存波形；异步 FIFO 脚本默认保存 WDB 和 WCFG，
并打印日志路径及波形打开命令。生成产物位于各 IP 的 `build/` 下，不纳入版本控制。
精选验证证据保存在各 IP 的 `reports/` 中。

## 仓库组织

同类实现归入一个 IP 目录。[同步 FIFO 系列](sync_fifo/README.zh-CN.md)共用 `rtl/`
和 `tb/`。脚本名称标明实现，波形截图和生成产物按实现分开存放。

Lab 02 独立放在 `async_fifo/`，包含 `rtl/`、`tb/`、`scripts/` 和 `reports/`。
实际运行日志和波形保存在被 Git 忽略的 `async_fifo/build/` 下。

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

后续 IP 核沿用这一结构。仅在需要时添加形式验证、断言、FPGA 集成或基准测试目录。
避免不必要的依赖和嵌套 Git 仓库。

仓库协作与验证约定见 [AGENTS.md](AGENTS.md)。

源代码、模型、Tcl/Python 脚本、XDC 约束、文档，以及精选的波形截图和
综合／时序报告应纳入版本控制。忽略生成的构建与工具输出、缓存和私有配置。
精选的验证证据放入各 IP 的 `reports/` 目录；忽略规则不会排除 PNG/SVG 截图，
以及 `.rpt`、`.txt` 或 PDF 报告。

## 当前开发状态

Lab 01 的循环指针 FIFO 深度为 4，默认 8 位配置已在 Vivado XSim 2024.1.1 通过 TC01–TC11。
环形回绕位 FIFO 与计数器版对照的 160 组指针、占用量和请求组合全部通过；
移位寄存器 FIFO 的默认配置已通过 D01–D12。

Lab 02 异步 FIFO 默认 8 位、深度 8 配置已通过 TC01–TC10，以及带未读数据的协调复位检查。
随机测试完成 178 次写入和 178 次读取，日志和波形路径见[实际验证记录](async_fifo/reports/simulation.txt)。
目前完成的是默认配置的行为仿真，尚未执行综合、CDC/时序约束分析或 FPGA 验证。

当前尚未添加许可证。
