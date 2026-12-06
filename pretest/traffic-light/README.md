# LED 交通灯

领取开发板前的筛选测试题二。开发工具为 PDS 2025.2、ModelSim，目标器件为 PG2L200H-6FBB676，输入时钟 27 MHz。

## 功能

- 绿灯 3 秒、黄灯 1 秒、红灯 3 秒，依次循环。
- 按下强制键后红灯持续 5 秒，再从绿灯恢复循环。
- 按键消抖 20 ms；持续按住只触发一次；强制状态期间的新触发不延长计时。
- 主板心跳灯以 1 秒为周期闪烁，便于确认程序正在运行。

## 文件

| 文件 | 用途 |
| --- | --- |
| traffic_light_module3.pds | PDS 工程，顶层 traffic_light_module3 |
| source/traffic_light_core.v | 状态机与秒计时 |
| source/traffic_light_top.v | 按键同步、消抖、复位及 LED 输出 |
| source/traffic_light_module3.v | 实验模块三的灯色映射及心跳灯 |
| source/traffic_light_module3.fdc | J25 引脚和 27 MHz 时钟约束 |
| sim/ | 自检 testbench 和 ModelSim 脚本 |
| build.tcl | PDS 全流程构建脚本 |
| bitstream/traffic_light_module3.sbit | 与本目录源码对应的已生成位流 |

## 使用

1. PDS 打开 traffic_light_module3.pds，确认器件和顶层，依次运行编译、综合、布局布线、时序分析和位流生成。仿真 .sv 不加入综合设计源。
2. 命令行构建：在工程根目录运行 `pds_shell -file build.tcl -project_name traffic_light_module3 -work_dir .`，PDS bin 目录需在 PATH 中。
3. ModelSim 切换到 sim 目录，运行 `do run.do`。全部通过时显示 `ALL TESTS PASSED`。
4. 远程实验烧录 bitstream 下的 .sbit；数字孪生导入 source 下的 .fdc，应识别 16 个管脚。当前接线用于右下角实验模块三（J25）。

旧版 ModelSim 对中文路径支持不完整，建议将整个工程复制到英文路径再构建或仿真，例如 `D:/fpga/traffic-light`。

引脚与原理见 [设计说明](docs/design.md)，验证范围见 [测试记录](docs/test-results.md)。
