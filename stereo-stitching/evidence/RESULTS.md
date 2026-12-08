# 当前版本验证结果

日期：2026-12-08（北京时间）。工具：ModelSim Intel FPGA Edition 2020.1、PDS 2025.2 build211867（ads）。器件候选PG2L100H-6FBG676。版本以本文件所属Git提交为准；历史版本数据见logs/2026-12-08.md。

## ModelSim功能验证

| 用例 | 结果与覆盖 |
| --- | --- |
| tb_stereo | 2,890,515项：alpha全范围、RGB565舍入、随机空拍、三模式全画面坐标、正DY与复位 |
| tb_capture_timing | DVP字节顺序、奇字节、ready/帧重启、294拍缩小时序 |
| tb_fifo | 6,858次有序传输；无关时钟、满空、指针回绕、随机流量和复位 |
| tb_stream | 1,085拍：同步读返回、负DY、三模式、消隐、44次缺失计数 |
| tb_pattern | 三模式各导出完整1280×720 RTL帧 |
| tb_frame_slots | 20,020拍：所有权不冲突、完整帧原子发布、坏帧、时间差、替换和回绕 |
| tb_packer | 20写字、3完整帧/4坏帧：背压、同拍/延迟完成、写错误、坐标/SOF异常与恢复 |
| tb_ingress | 31写字、5完整帧/3坏帧：槽地址范围、替换、EOF、像素缺失超时、在途写超时后等待完成、恢复 |
| tb_packer_full | 921600输入像素→460800保留像素，28800写字逐字/地址比对；收到有序EOF后在1080000拍完成 |
| tb_token_reader | 12504标签顺序一致；两个缓存项及在途读预留、长暂停、随机ready/empty与排空 |
| tb_capture_ingress | DVP→CDC FIFO→ready流→分配槽写请求；首行和末行奇字节拒绝，复位恢复 |
| tb_frame_end | 无EOF不发布，额外像素、短帧、额外空行、晚到错误、歧义SOF/EOF与恢复 |
| tb_write_arbiter | 1645次完成，左819/右826：公平服务、背压稳定、立即/延迟完成、错误回报归属 |

最终13组完整回归通过，编译与每组仿真均0错误0警告。

独立Python参考：三种模式各921600像素一致，共2764800像素。frame0/1采用相同合成场景，两路重叠像素严格一致，故硬切/羽化输出相同；不同颜色的融合权重由tb_stereo单独验证。

原始本地日志evidence/simulation.log，输出frame0/1/2.ppm和PNG。脚本对每个用例检查PASS标记；$fatal后缺标记即失败。

## PDS模块综合

| 顶层 | LUT | FF | APM | DRM | 声明时钟下综合估计余量 |
| --- | ---: | ---: | ---: | ---: | --- |
| stereo_pattern_top | 147 | 95 | 5 | 0 | 像素74.25MHz：6.144ns |
| stereo_frame_slots | 324 | 274 | 0 | 0 | 存储100MHz：1.140ns |
| camera_stream（512×43 FIFO） | 145 | 173 | 0 | 1 | 存储100MHz：7.546ns |
| camera_ready_stream | 195 | 265 | 0 | 1 | 存储100MHz：6.885ns |
| frame_pixel_packer | 357 | 591 | 0 | 0 | 存储100MHz：4.764ns |
| camera_frame_ingress（含看门狗） | 390 | 611 | 0 | 0 | 存储100MHz：4.904ns |
| stereo_write_arbiter | 153 | 293 | 0 | 0 | 存储100MHz：7.677ns |

均未推断锁存器。模块综合存在常量裁剪/未用信号和外部端口延迟未设置警告；外部延迟与CDC布线约束要结合实板。宽数据端口为片内连接，不能将综合报告的IO数量当成实际引脚需求。

## 100H候选参考工程

本地03资料包下本地实验/29_HDMI_DDR3_OV5640_code，17份主要RTL与4个IP配置存在；PDS2025.2-ads临时副本compile通过。它只选择单目进入帧缓存，不是本仓库双目系统。PLL配置27MHz与顶层50MHz注释不一致，本队板号/时钟/转接板待老师确认。来源详见docs/source-audit.md。

## 当前验证范围与下一步

已验证的是自写模块和采集到规范化帧写请求的连接。尚需集成两路采集/帧槽/仲裁、实现Pango原生DDR接口适配、显示双路行预取、换帧握手、板级PLL/SCCB/HDMI约束、布局布线与实测。模拟存储完成不能替代DDR刷新和两路带宽实测。

复现：scripts/run_sim.ps1运行全部用例，-Test指定单用例；scripts/check_frames.py比对导出PPM（numpy/Pillow）。scripts/run_synthesis.ps1 -Top 指定上述模块，build目录保存原始综合快照。
