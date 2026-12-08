# 验证结果

日期：2026-12-08（北京时间）。工具：ModelSim Intel FPGA Edition 2020.1，PDS 2025.2 build211867（ads）。目标：候选PG2L100H-6FBG676。

## 功能仿真

| 用例 | 结果 |
| --- | --- |
| tb_stereo | 2,890,515项通过，alpha全范围、RGB565舍入、随机空拍、三模式720p全坐标、正DY、复位 |
| tb_capture_timing | 高字节在先、行尾奇字节、ready与帧重启通过，缩小时序294拍逐拍通过 |
| tb_fifo | 6,858次有序读写；无关时钟、满/空、回绕、随机流量与复位通过 |
| tb_stream | 1,085拍，存储同步读返回、负DY、三模式、消隐与44次缺失像素计数通过 |
| tb_pattern | 三种模式各导出完整1280×720 RTL帧 |
| check_frames.py | 三帧各921,600像素与独立Python参考一致，共2,764,800像素 |

ModelSim最终编译与每个仿真均0 errors / 0 warnings。脚本检查全部PASS标记后才判成功，$fatal停止时不会误报完成。原始日志本地evidence/simulation.log，图像frame0/1/2.png；PPM与原始日志不上传。

frame0/1使用同一合成场景，重叠区两图严格一致，因此硬切和羽化输出相同；独立融合testbench用不同颜色检查权重和舍入。frame2为并排视图。

## PDS模块综合

| 顶层 | LUT | FF | APM | DRM | Latch |
| --- | ---: | ---: | ---: | ---: | ---: |
| stereo_pattern_top | 147 | 95 | 5 | 0 | 0 |
| camera_stream（单路512×41 FIFO） | 127 | 170 | 0 | 1 | 0 |

像素域声明74.25MHz，综合估计余量6.144ns；采集域声明37.125MHz，存储域100MHz。综合有寄存器/常量裁剪和模块端口未设外部延迟警告；这些端口需板级时序数据后约束。当前数字属于综合估计，未运行本板布局布线，尚未接入DDR、PLL、SCCB和HDMI物理接口，也未测实际帧率。

复现：先运行scripts/run_sim.ps1，再运行scripts/check_frames.py（需numpy、Pillow）；两个顶层分别运行scripts/run_synthesis.ps1与-Top camera_stream。源版本随本文件的Git提交固定，原始PDS快照保存在本地build目录。


## 100H候选参考工程编译

在“03/.../本地实验/29_HDMI_DDR3_OV5640_code”找到完整单目候选，PDS2025.2-ads临时副本compile成功（原PDS为2022.2-SP6.4），真实顶层hdmi_ddr_ov5640_top。此结果只确认候选源码/IP在现工具可解析，未合入自写双路系统。详见docs/source-audit.md。
