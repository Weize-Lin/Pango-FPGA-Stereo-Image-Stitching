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


## 双路帧槽控制增量验证

新增tb_frame_slots共20,020拍通过：未凑齐双路时不换画面、显示槽不与写槽/pending槽冲突、坏帧丢弃、忙时start拒绝、pending替换、时间差超限淘汰与恢复、32位时间戳回绕，以及20,000拍随机并发事件。全套6组ModelSim回归通过，编译和仿真0错误0警告；三帧Python参考比对再次通过。

stereo_frame_slots在PG2L100H-6FBG676单独综合成功：324 LUT、274 FF、0 APM/DRM、0锁存器；100MHz声明下综合估计余量1.140ns。该模块控制的是帧槽所有权，不包含DDR物理控制器和像素写入器。端口是芯片内部模块连接，不是181个实板引脚需求。


## 帧写入与采集连接增量验证

| 用例 | 证据 |
| --- | --- |
| tb_packer | 20个写字，3完整帧/4坏帧；随机背压、请求稳定、同拍/延迟完成、写错误、坐标/SOF异常、恢复 |
| tb_packer_full | 默认1280×720完整921600个输入像素→460800个保留像素，28800个写字逐字/逐地址核对，1079999时钟完成 |
| tb_ingress | 24个写字、4完整帧/1坏帧；真实帧槽申请、写地址界限、pending替换和恢复 |
| tb_token_reader | 12504个标签顺序一致；两个缓存项/在途读预留、持续暂停、随机ready/empty和排空 |
| tb_capture_ingress | DVP字节→异步FIFO→受阻可保持的token→帧槽分配→写请求，奇字节错误传播与复位恢复通过 |

新增3个综合顶层均在PG2L100H-6FBG676通过，无锁存器：

| 顶层 | LUT | FF | DRM | 存储域100MHz综合估计余量 |
| --- | ---: | ---: | ---: | ---: |
| frame_pixel_packer | 342 | 588 | 0 | 5.594ns |
| camera_frame_ingress | 345 | 579 | 0 | 4.980ns |
| camera_ready_stream | 176 | 258 | 1 | 6.885ns |

1280×720整帧测试以持续输入及模拟写完成验证吞吐，未模拟DDR刷新、两路仲裁和实板DDR时序。矩形后的额外像素/帧结束事件为后续补齐项，见接口文档。

本轮最终11组ModelSim完整回归通过，编译与各组0错误0警告；原始本地日志evidence/simulation.log。
