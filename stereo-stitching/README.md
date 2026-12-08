# 双目图像拼接与融合

工具：PDS 2025.2-ads、ModelSim Intel FPGA Edition 2020.1。当前候选器件 PG2L100H-6FBG676；领板后核对完整型号和连接。

已实现：双路三帧槽与时间差配对控制、RGB565 DVP字节采集、帧起点标记、异步像素FIFO、固定水平/垂直偏移映射、渐变融合/硬切/并排三种模式、720p时序、带存储读口的拼接核心和合成图集成顶层。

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
| rtl/async_pixel_fifo.v | Gray指针双时钟FIFO，默认512×41位，注册读输出 |
| rtl/camera_stream.v | DVP采集到存储域，输出{SOF,Y,X,RGB565}及粘滞错误 |
| rtl/stitch_map.v | 从输出坐标求左右源坐标、有效区和0–256融合权重 |
| rtl/rgb565_blend.v | 各颜色通道独立加权、加128后右移8位舍入 |
| rtl/stereo_frame_slots.v | 每路三个帧槽，完整帧发布、按时间差配对及显示边界原子换帧 |
| rtl/stereo_stream_core.v | 源读请求与一拍读返回对齐、融合、缺失像素计数 |
| rtl/video_timing.v | 1280×720有效区、1650×750总时序 |
| rtl/stereo_pattern_top.v | 以合成同场景图像代替存储器的可综合集成顶层 |

接口与存储连接见 [接口约定](docs/interfaces.md)。测试证据见 [验证结果](evidence/RESULTS.md)。领板操作见 [领板与点亮](docs/bring-up.md)。

下一步：取得本队实板配套原理图与完整例程，接入本板PLL、摄像头SCCB、DDR3帧缓存和HDMI输出，再做布局布线及实测。当前综合入口是计算模块，没有可烧录板级顶层。
