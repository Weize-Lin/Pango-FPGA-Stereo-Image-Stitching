# 双目图像拼接与融合

工具：PDS 2025.2-ads、ModelSim Intel FPGA Edition 2020.1。当前候选器件 PG2L100H-6FBG676；领板后核对完整型号和连接。

已实现：双路DVP采集经帧存储和行预取到拼接输出的集成系统、双路三帧槽与时间差配对控制、RGB565 DVP字节采集、帧起点标记、异步像素FIFO、固定水平/垂直偏移映射、渐变融合/硬切/并排三种模式、720p时序、带存储读口的拼接核心和合成图集成顶层。

## 快速运行

在仓库根目录的 PowerShell 执行：

```powershell
& ./stereo-stitching/scripts/run_sim.ps1
& ./stereo-stitching/scripts/run_synthesis.ps1
& ./stereo-stitching/scripts/run_synthesis.ps1 -Top camera_stream
& ./stereo-stitching/scripts/run_synthesis.ps1 -Top stereo_frame_slots
```

脚本将源复制到英文临时目录再运行，避开旧软件对中文路径的限制。仿真成功时每组输出 PASS，结果保存在 evidence/simulation.log；三种模式输出 frame0/1/2.ppm。综合工程和报告保存在 build/synthesis_时间/。PDS安装位置可用 -PdsShell 覆盖，ModelSim的vsim需在PATH。

## 模块

| 文件 | 作用 |
| --- | --- |
| rtl/dvp_rgb565.v | PCLK域按高字节在先拼出RGB565，等待完整帧起点后采集 |
| rtl/async_pixel_fifo.v | Gray指针双时钟FIFO，采集通路512×43位，注册读输出 |
| rtl/stereo_video_system.v | 采集、帧存储、换帧与拼接显示的完整规范化存储接口系统 |
| rtl/stereo_display.v | 乒乓行预取、等比例居中显示、三模式和迟到处理 |
| rtl/stereo_line_cache.v | 双时钟双路行缓存，后台读存储并预取下一行 |
| rtl/display_frame_bridge.v | 旧读任务结束后跨域换帧，返回一致的帧基址 |
| rtl/stereo_capture_writer.v | 两路独立PCLK采集、帧槽、写入口与共享写仲裁的集成顶层 |
| rtl/video_colorbars.v | 720p八色条，供摄像头到货前验证HDMI |
| rtl/camera_ready_stream.v | 采集与FIFO读适配组合，提供存储域ready/valid输出 |
| rtl/fifo_token_reader.v | 两个缓存项与未返回读请求的空间预留，保持受阻数据 |
| rtl/frame_pixel_packer.v | 原始坐标校验、水平2:1抽取、16像素打包及写完成处理 |
| rtl/camera_frame_ingress.v | SOF申请帧槽，连接像素打包和完整帧发布 |
| rtl/camera_stream.v | DVP采集到存储域，输出{错误,EOF,SOF,Y,X,RGB565}及粘滞错误 |
| rtl/stitch_map.v | 从输出坐标求左右源坐标、有效区和0–256融合权重 |
| rtl/rgb565_blend.v | 各颜色通道独立加权、加128后右移8位舍入 |
| rtl/stereo_write_arbiter.v | 两路帧写请求轮流使用存储出口，完成/错误回报原通道 |
| rtl/stereo_frame_slots.v | 每路三个帧槽，完整帧发布、按时间差配对及显示边界原子换帧 |
| rtl/stereo_stream_core.v | 源读请求与一拍读返回对齐、融合、缺失像素计数 |
| rtl/video_timing.v | 1280×720有效区、1650×750总时序 |
| rtl/stereo_pattern_top.v | 以合成同场景图像代替存储器的可综合集成顶层 |

接口与存储连接见 [接口约定](docs/interfaces.md)。测试证据见 [验证结果](evidence/RESULTS.md)。领板操作见 [领板与点亮](docs/bring-up.md)。

下一步：实现Pango原生DDR适配，核对本板DDR参考/核心时钟，并接入板级PLL、摄像头SCCB及HDMI输出，再做布局布线及实测。当前综合入口是计算模块，没有可烧录板级顶层。


单独运行一个用例：`& ./stereo-stitching/scripts/run_sim.ps1 -Test tb_capture_ingress`。默认运行所有用例；每组必须输出对应PASS标记才算成功。

新增存储模块综合：`-Top frame_pixel_packer`、`-Top camera_frame_ingress`、`-Top camera_ready_stream`。这些内部模块具有宽数据端口，单独综合报告的IO数量不代表最终板级引脚需求。


## 摄像头到货前的上板准备

已准备100H/27MHz/MS7210彩条候选，见[晚上彩条操作说明](docs/colorbar-bringup.md)。自写板级顶层在board/hdmi_colorbar_top.v，构建命令为 `& ./stereo-stitching/scripts/build_colorbar.ps1`。脚本读取本地供应商参考资料，不上传其专有源码。完整PDS工程在本地build，候选交接包在output/hdmi_colorbar_100h_candidate；先核对本队板号、时钟和引脚，再使用。

双路集成综合入口：`& ./stereo-stitching/scripts/run_synthesis.ps1 -Top stereo_capture_writer`。当前存储出口仍是规范化请求/完成接口，接本板DDR物理控制器的适配和显示行预取尚待完成。


完整系统默认将两路1280×720等比例显示为各640×360，融合为1216×360并放在720p画布中央。运行 `-Test tb_video_system` 验证边显示边采集下一帧，`-Test tb_video_system_full` 验证默认尺寸并导出system_panorama.ppm。`-Top stereo_video_system` 综合整个数据通路；目前还需本板Pango原生DDR适配和板级摄像头/HDMI连接。
