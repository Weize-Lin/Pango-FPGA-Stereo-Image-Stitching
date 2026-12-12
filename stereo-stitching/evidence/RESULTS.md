# 当前版本验证结果

日期：2026-12-12（北京时间）。工具：ModelSim Intel FPGA Edition 2020.1、PDS 2025.2 build211867（ads）。器件候选PG2L100H-6FBG676。版本以本文件所属Git提交为准；历史版本数据见logs/2026-12-08.md。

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


## 12月12日新增集成与板级候选验证

既有13组用例源码保留，新增3组分别在ModelSim通过，当前共16组。新增用例及整个设计的编译均0错误0警告：

| 用例 | 当前证据 |
| --- | --- |
| tb_stereo_capture | 9744存储时钟，左24/右19写字，3对原子发布；独立PCLK、随机存储停顿、缺一路、写错误及恢复，最终显示槽内容逐像素检查 |
| tb_stereo_capture_full | 两路各1280×720、约74.25MHz独立字节时钟、模拟正常行消隐；57600写字逐地址/逐像素检查，零采集溢出，一对完整帧发布；3200107存储时钟 |
| tb_colorbars | 两个1650×750帧周期、1843200有效像素，八色条/消隐/HS/VS逐拍检查，实际RTL输出见colorbars.png |

stereo_capture_writer在候选100H单独综合：1689 LUT、2344 FF、2 DRM、0 APM/锁存器。100MHz存储域综合估计余量1.258ns，74.25MHz左右PCLK各10.919ns。此结果为集成模块综合，宽存储端口是片内接口。

### HDMI彩条候选完整实现

已用本机100H单目参考的PLL和MS7210控制源码生成独立彩条工程，原参考文件未改。输入27MHz，PLL的ODIV0由28改14、STATIC_DUTY0同样改14，输出74.25MHz；公式核对安装目录UG041001第53页。像素输出为720p60，34个引脚均从同一参考FDC提取并检查覆盖/无重复。

首轮布局布线暴露cfg_clk→pixel_clk复位释放的恢复/移除违例。改为每个时钟域从PLL锁定信号独立同步释放，保留HDMI配置域1ms启动延时；未用虚假路径例外隐藏该违例。重跑完整PDS流程后，多角时序All Constraints Met：最差建立3.528ns、保持0.116ns、恢复10.721ns、移除0.649ns。布局布线资源231 LUT、200 FF、1 DRM、1 GPLL、34 IO。

位流3791112字节，完整工程本地build/hdmi_colorbar_20261212_093500，候选交接包output/hdmi_colorbar_100h_candidate。已核对包内SHA256SUMS。脚本会拒绝时序报告未通过的候选。

当前候选依据为PG2L100H-6FBG676、27MHz、MS7210参考连接；本队底板/核心板版号与实际引脚待晚上核对，尚未烧录或确认显示器画面。HDMI输出外部延迟暂按max2.0ns/min0.5ns预算，需随实板接收时序核对。
