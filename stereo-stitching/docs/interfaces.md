# 接口与参数

## 当前计算参数

RGB565，每个颜色分量独立计算。存储侧候选每路640×720，由原始1280×720水平2:1抽取；这个输入缩放尚未接入。默认重叠64列，右图左上角=(576,DY)，默认DY=0，输出有效拼接宽1216。720p画布剩余64列为黑色。并排模式左右各640列占满1280列。参数随后由固定机位照片标定。

模式0渐变、1重叠区中点硬切、2并排。OVERLAP必须≥2且≤IMAGE_W；几何尺寸及画布坐标必须在12位范围内。DY支持正负：正值把右图下移。alpha=(x-右图起点)*256/(OVERLAP-1)，使重叠两端精确取0和256。

## 采集与跨时钟

DVP高有效VSYNC表示场消隐，HREF高有效，像素高字节先到。VSYNC下降与首行字节之间至少留一个PCLK空拍。capture_ready跨两级同步；初始化完成后等待新帧，避免从半帧开采。每行末丢弃残留奇数字节并报错。

camera_stream输出43位token：[42]错误、[41]EOF、[40]SOF、[39:28]Y、[27:16]X、[15:0]RGB565。普通像素的高两位为0；VSYNC进入消隐时产生EOF，排在该帧所有像素后面，EOF的Y字段保存捕获行数。read_en && !empty时发起读，下一注册输出token_valid表明数据有效。ADDR_BITS至少2。复位同时清两个域的指针，各域同步释放。实际工程还需对Gray指针跨域布线延迟/偏斜按本板时钟添加约束并检查CDC。

capture_error在PCLK域，FIFO溢出或奇数字节时置1，保持到复位。存储控制器读取此状态须同步；发现错误不能显示未完成帧，应丢弃帧并恢复。该错误策略尚待DDR帧控制器接入。两个摄像头各实例化一个采集模块，不能把两个PCLK直接合并。

## 读缓存与融合

stereo_stream_core输出left_req/right_req及各自坐标。请求在边沿N被行缓存采样，数据与response_valid在边沿N后返回。核心在N+1采样，N+2输出融合像素及相同延迟的HS/VS/DE。每拍可接一组请求。DDR本身不能保证每拍确定延迟，必须先预取到双路行缓存。

某路缺失时使用有效的一路；两路都缺失输出黑色。missing_pixels按显示像素计数，不按缺失通道数。它用于诊断，不能代替DDR掉帧计数。

requested_mode由调用方同步到像素域；集成顶层在y=720开始消隐时更新，下一整帧生效。其他可调几何参数目前为综合参数，不在帧中改变。

## 后续帧缓存控制要求

DDR控制器必须提供完整帧槽管理：写入槽不能与显示槽相同；像素数量/坐标异常或FIFO溢出时不能发布；两路完成后统一在显示帧边界换对；缺一侧则重复上次完整画面并计数。帧配对需要记录采集时间差，不能仅凭左右帧序号宣称曝光同步。

两路640×720 RGB565、30fps写入有效带宽约55.3MB/s；60fps输出时，两路全帧读取有效带宽约110.6MB/s，合计约165.9MB/s，尚需DDR仲裁、刷新和突发开销。每对图像1,843,200字节，三组帧槽约5.53MB。实际像素时钟、帧率和内存参数待实板确认。


## 双路帧槽管理接口

stereo_frame_slots运行于存储域，每路3槽，slot=0/1/2。start[0/1]请求开始一帧，在采样边沿后busy及write_slot指示分配结果；忙时的新start拒绝并计丢帧，不取消正在进行的DDR事务。timestamp是同一个存储时钟域计数器，在start时保存。done只能在完整帧且全部DDR写事务提交后发出；bad随done丢弃该帧。bad单独为1不取消事务。

每路最多保留一帧pending，更新pending时丢弃此前尚未显示的完整帧。frame_boundary要求显示侧已结束上一帧的存储读取，再通过握手传入，不能将异步VSYNC直接接入。模块在这个边界同时换左右display_slot；显示侧在收到确认后开始新帧预取。因此DDR读请求不能跨该握手继续引用旧槽。

MAX_SKEW以存储域计数器tick为单位，默认100000仅是候选阈值，必须结合实际时钟/帧率设定。时间差大于阈值时丢旧留新并重复上次显示；可处理32位计数器自然回绕，两路时间差须小于2^31。配对与计数不能证明两路曝光同步，还需真实摄像头时钟/触发和采集时间差测量。

displayed_pairs统计发布的新帧对，dropped_frames统计坏帧、pending被新帧替换、过大时间差淘汰以及忙时拒绝start，repeated_frames统计显示边界没有可发布帧对的次数（包括启动阶段）。display_valid为0时显示黑场或彩条。以上管理器已自检并单独综合；与DDR写完成信号、预取握手的连接仍待实现。


## 摄像头到帧写请求的连接

推荐使用camera_ready_stream替代camera_stream的直接读口。它在存储域提供token_valid/token_ready：只有两者同时为1才消费token，暂停时数据保持不变。fifo_token_reader用两个缓存项记录已接收数据，并为未返回的FIFO读请求预留空间，防止下游暂停造成覆盖。capture_error已跨两级同步到存储域，保持到整条采集链路复位。

camera_frame_ingress在SOF处发slot_start，等待帧槽控制器busy/write_slot确认后启动frame_pixel_packer，然后才消费首个像素。默认每槽间隔1MiB，每帧640×720×2=921600字节；每路基地址由BASE_ADDR设置，左右各三个槽必须使用不重叠地址区。槽间隔需容纳整帧，地址以32字节对齐，地址总和须在28位范围内。

frame_pixel_packer默认输入1280×720，要求SRC_W是32的正整数倍。检查矩形内每个像素的X/Y顺序和SOF，仅保留偶数列；每16个保留像素组成256位，时间最早的像素放最低16位。word_addr是字节地址，每个字增加32；连接具体DDR控制器时按其地址单位换算。

word_valid/word_ready握手接受一个写命令，随后write_done确认该命令完成；两者也可同拍。最多一个未完成命令。word_valid受阻时保持数据与地址，frame_error也不能撤回它；必须等该命令write_done后才slot_done/slot_bad释放帧槽。write_error只随write_done有效。此接口还不是Pango原生AXI端口，需要后续适配器确认命令完成和读写顺序。

error_code：1坐标/SOF异常，2采集错误，3存储写错误，4基地址未对齐，5提前EOF，6预期矩形后的多余像素/错误EOF或行数，7入口停滞超时。异常时丢弃剩余输入直到下次SOF；capture_error粘滞时需复位采集链路再恢复。busy期间额外begin_frame不接受。

当前完成条件是：预期矩形所有像素按序到达、写命令全部完成、随后收到有效EOF且行数等于SRC_H。末像素后仍保持busy，等待真正的帧结束；EOF提前、多出像素、多出空行、EOF带错误标志或同时标SOF，均拒绝发布。DVP收尾时的残留奇字节通过EOF错误标志保留。

camera_frame_ingress包含无进展看门狗，WATCHDOG_CYCLES默认10000000个存储时钟，0禁用。token被接收、写请求被接收或写完成时重置计数。超时后报7；若仍有在途写请求，保持占用直到write_done，不提前回收帧槽。error_code锁存最近完成帧的结果，下一完整帧成功后恢复0。实际阈值按存储时钟及允许的DDR停顿设置。


## 双路写请求仲裁

stereo_write_arbiter连接两个camera_frame_ingress的word端口，合并成一个规范化memory写出口。request_ready只表示请求已被仲裁器寄存，complete/error才回报存储完成和错误。每次完成后优先服务另一通道；两路持续请求时交替处理。存储未ready时保持地址和256位数据，任何时刻最多一条在途写。

此模块的memory接口仍需连接本板Pango DDR控制器适配器，不等同于原生AXI协议。仲裁不改变字节地址；左右各三帧槽地址必须不重叠。单独综合的宽数据接口会超过物理IO数，它们用于片内模块连接。


## 双路采集写入集成顶层

stereo_capture_writer包含两路camera_ready_stream、两个camera_frame_ingress、共享stereo_frame_slots和stereo_write_arbiter。默认左路基地址0，右路3MiB，每槽1MiB，共6槽。memory_addr仍为字节地址，memory_done回报原请求通道。

capture_ready[0/1]由板级初始化完成信号控制，分别同步到各PCLK。frame_boundary必须由显示侧在旧帧全部读事务结束后经握手送入存储域；不能接异步VSYNC。left/right_display_base与display_valid在边界后更新，供显示预取读取。

内部timestamp为存储时钟计数器，在入口受理SOF时记录；display_skew反映两个入口的受理时间差，可能包含FIFO排队时间，不是摄像头曝光时间差。实际曝光同步需要摄像头时钟/触发方案和实测，不能用此计数代替。

当前分析约束为存储100MHz、两路DVP字节时钟74.25MHz，时钟组异步；最终还需本板时钟和CDC Gray总线布线延迟/偏斜约束。规范化写出口需Pango原生控制器适配，尚未连接物理DDR。
