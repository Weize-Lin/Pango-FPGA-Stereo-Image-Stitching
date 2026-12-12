# 原生DDR适配接续线索（2026-12-12）

本机100H候选“29_HDMI_DDR3_OV5640_code”的ipcore/ddr3_test/ddr3_test.v提供256位数据、28位地址接口。它没有WVALID、BVALID/BRESP、RREADY/RRESP等完整标准AXI端口。不能直接套用通用AXI master。

已核对源码：

- 原生写地址端有axi_awaddr、axi_awuser_ap、axi_awuser_id、axi_awlen、axi_awready、axi_awvalid。
- 写数据端是axi_wdata、axi_wstrb、输出axi_wready，以及输出axi_wusero_id/axi_wusero_last；数据源需要按此控制器的数据请求约定保持/提供数据。
- 读地址端是axi_araddr、axi_aruser_ap、axi_aruser_id、axi_arlen、axi_arready、axi_arvalid；返回axi_rdata/rid/rlast/rvalid，不能通过RREADY暂停。
- wr_cmd_trans每个256位beat的地址增量为8；wr_buf按“字数×256/32”增加行地址。结合物理DQ宽32，这支持候选接口地址按32位字计，即本项目字节地址需右移2位；接入前还需IP文档或原生仿真确认。
- 旧wr_ctrl以控制器输出的axi_wlast作为完成线索；这不等同于标准AXI的B响应。需明确原生完成时机与读写排序再转换成项目write_done。
- 参考通常用16个beat（len=15）；新接口单256位读写能否直接使用len=0及其完成时序，要先确认，不凭标准AXI名称推断。

后续验证：原生适配器的数据/地址单位、立即/延迟握手、原生读不可暂停、写完成与读后写顺序；与实际IP原生仿真或无摄像头DDR自检交叉核验。还需确认本板DDR参考时钟及core_clk频率，当前100MHz的系统综合不能替代原生IP实际时钟要求。
