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
| [Lab 01：循环指针同步 FIFO](sync_fifo/README.md#环形计数器-fifo) | FIFO | 已实现 | XSim 2024.1.1，TC01–TC11 通过 | 暂缓 |
| [环形回绕位 FIFO](sync_fifo/README.md#环形回绕位-fifo) | FIFO | 已实现 | XSim 2024.1.1，160 组指针、占用量和请求组合通过 | 暂缓 |
| [移位寄存器同步 FIFO](sync_fifo/README.md#移位寄存器-fifo) | FIFO | 已实现 | XSim 2024.1.1，D01–D12 通过 | 暂缓 |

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

| 项目 | 计划使用的环境 |
|------|----------------|
| 操作系统 | Ubuntu 22.04 LTS |
| 硬件描述语言 | SystemVerilog / Verilog |
| Vivado 行为仿真和波形 | Vivado 2024.1 和 XSim，覆盖三种 FIFO 的默认测试 |
| FPGA 验证 | 暂缓 |
| 参考模型语言 | Python 和 C++ |
| 文档语言 | 简体中文和英文 |

三种 FIFO 的规格、架构、验证结果和波形统一记录在同步 FIFO 的 README 中。[Vivado XSim 仿真说明](sync_fifo/README.md#vivado-xsim)

## 仓库组织

同类实现归入一个 IP 目录。[同步 FIFO 系列](sync_fifo/README.md)共用 `rtl/`
和 `tb/`。脚本名称标明实现，波形截图和生成产物按实现分开存放。

```text
rtl-ip-library/
├── README.md
├── README.zh-CN.md
├── .gitignore
└── sync_fifo/
    ├── README.md
    ├── rtl/
    │   ├── sync_fifo_shift.sv
    │   ├── sync_fifo_circular_wrap.sv
    │   └── sync_fifo_circular_count.sv
    ├── tb/
    │   ├── sync_fifo_shift_tb.sv
    │   ├── sync_fifo_circular_wrap_tb.sv
    │   └── sync_fifo_circular_count_tb.sv
    ├── scripts/
    │   ├── shift_run_sim.sh
    │   ├── shift_wave.tcl
    │   ├── circular_wrap_run_sim.sh
    │   ├── circular_wrap_wave.tcl
    │   ├── circular_count_run_sim.sh
    │   └── circular_count_wave.tcl
    └── reports/
        ├── shift/
        ├── circular_wrap/
        └── circular_count/
```

后续 IP 核沿用这一结构。仅在需要时添加形式验证、断言、FPGA 集成或基准测试目录。
避免不必要的依赖和嵌套 Git 仓库。上级 `digital_ic/` 目录是用于容纳独立仓库的
本地工作区，不应将其初始化为 Git 仓库。

源代码、模型、Tcl/Python 脚本、XDC 约束、文档，以及精选的波形截图和
综合／时序报告应纳入版本控制。忽略生成的构建与工具输出、缓存和私有配置。
精选的验证证据放入各 IP 的 `reports/` 目录；忽略规则不会排除 PNG/SVG 截图，
以及 `.rpt`、`.txt` 或 PDF 报告。

## 当前开发状态

Lab 01 的循环指针 FIFO 深度为 4，默认 8 位配置已在 Vivado XSim 2024.1.1 通过 TC01–TC11。
在仓库根目录运行 `./sync_fifo/scripts/circular_count_run_sim.sh` 可复现行为仿真。

环形回绕位 FIFO 与计数器版对照，160 组读指针、占用量和请求组合全部通过。在仓库根目录运行 `./sync_fifo/scripts/circular_wrap_run_sim.sh` 可复现。

移位寄存器 FIFO 的默认配置已在 Vivado XSim 2024.1.1 通过 D01–D12。
在仓库根目录运行 `./sync_fifo/scripts/shift_run_sim.sh` 可复现行为仿真。

当前尚未添加许可证。
