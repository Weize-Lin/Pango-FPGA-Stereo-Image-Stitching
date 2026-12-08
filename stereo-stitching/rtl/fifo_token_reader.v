// Registered FIFO read port -> ready/valid stream. Two entries reserve space
// for each in-flight read. Source FIFO and adapter use the same clock/reset.
module fifo_token_reader #(parameter WIDTH=41)(
    input wire clk,rst_n,
    input wire fifo_empty,
    output wire fifo_read,
    input wire fifo_valid,
    input wire [WIDTH-1:0] fifo_data,
    output wire token_valid,
    input wire token_ready,
    output wire [WIDTH-1:0] token
);
    reg [1:0] count,pending;
    reg [WIDTH-1:0] head,tail;
    wire pop=(count!=0 && token_ready);
    wire [2:0] reserved={1'b0,count}+{1'b0,pending};
    assign fifo_read=rst_n && !fifo_empty && (reserved<2 || (reserved==2 && pop));
    assign token_valid=(count!=0);
    assign token=head;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin count<=0;pending<=0;head<=0;tail<=0;end
        else begin
            count<=count+fifo_valid-pop;
            pending<=pending+fifo_read-fifo_valid;
            if(pop) head<=tail;
            if(fifo_valid) begin
                if(count==0 || (count==1 && pop)) head<=fifo_data;
                else tail<=fifo_data;
            end
        end
    end
endmodule
