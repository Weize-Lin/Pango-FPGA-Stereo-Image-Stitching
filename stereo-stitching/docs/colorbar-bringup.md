# 晚上第一次上板：HDMI彩条

准备日期：2026-12-12。已确认领到PG2L100H和下载器，摄像头未到；用户晚上才能接触板卡。本版本不需要摄像头，也不使用DDR。

## 先核对本队板卡

把底板/核心板型号、版本号、芯片完整丝印发到聊天；确认板上是MS7210 HDMI输出芯片，系统晶振/原理图标27MHz。当前引脚来自本机“本地实验/29_HDMI_DDR3_OV5640_code”100H例程，本队板号尚未核对。先完成这一步，再使用下面的烧录流程。

候选器件PG2L100H-6FBG676；候选关键信号：系统时钟D18，HDMI像素时钟T24，复位G25，I2C时钟K22、数据K23，心跳A20。完整34信号表在candidate-pins.csv，RGB总线也需与原理图一致。

## 连接

1. 按本队随板电源/板上标注供电，不自行猜电压。下载器USB接电脑，JTAG接头按板上1脚标志和下载器排线方向连接。
2. HDMI线接板上HDMI-OUT，另一端接显示器；显示器切到对应HDMI输入。HDMI-IN不是本程序输出口。
3. 摄像头接口保持空置即可。先看供电指示是否正常，再启动软件。

## 下载到FPGA

以下入口已对照本机PDS2025.2自带《Fabric Configuration User Guide》第14、24–25页（PDF页16、26–27）核对。

1. 打开D:/pango/PDS_2025.2-ads/bin/cdt_cfg.exe，即Fabric Configuration。
2. 左侧Configuration Mode选择Boundary Scan。在工作区右键选择Scan Device，也可用File → Scan Device。
3. 本地JTAG服务默认127.0.0.1:65420。连接向导选择实际Pango下载器，按Next完成。软件通常会自动连接服务；若提示版本不符，使用同一PDS安装目录的软件。
4. 扫描结果应明确显示PG2L100H。若是Unknown、其他型号或扫描失败，把完整提示发给我，不手工冒填器件。
5. 给该FPGA分配CANDIDATE_hdmi_colorbar_100h.sbit。可在扫描后弹出的文件对话框选择，或用Assign New Configuration File。
6. 选中FPGA器件，执行Program，等待信息栏报告完成。第一次使用Boundary Scan配置FPGA，不进入SPI Flash Configuration。

## 应看到什么

显示器目标为1280×720、60Hz。画面从左至右：白、黄、青、绿、品红、红、蓝、黑，八条各160列。黑条也是画面的一部分。

候选A20心跳每0.5秒翻转一次，一秒一周期。候选C19反映HDMI配置流程完成信号；灯的亮灭极性还需对照本板，不能仅凭灯亮断定I2C器件已响应。

请保留扫描器件和Program完成界面、显示器画面照片或10秒视频。反馈四项：板号、扫描型号、Program结果、显示器是否识别720p60。无信号时先记录心跳、HDMI接口方向和显示器输入源，再发现场状态。

## 构建依据与文件

PDS2025.2-ads全流程生成本候选。27MHz输入，参考PLL的VCO1039.5MHz，输出分频28改14、占空比寄存器28改14，得到74.25MHz；配置时钟约9.9952MHz。公式见本机UG041001第53页。

数据在像素时钟上升沿更新，转发HDMI时钟反相，给接收端半周期建立时间。FDC对外部接收暂按max2.0ns/min0.5ns预算；此预算和引脚仍需实际板资料核对。时序通过说明该约束条件下布局布线通过，上板效果由上述观察确认。

本地完整工程在build/hdmi_colorbar_时间/，候选交接包在output/hdmi_colorbar_100h_candidate/。包内含位流、FDC、34信号表、来源哈希、时序报告及SHA256SUMS。供应商PLL与HDMI控制源码留在本地完整工程，不推送GitHub。
