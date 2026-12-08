// Two frame writers share one normalized 256-bit memory write port.
// A client request is accepted into a register, then held at the memory port
// until ready. Completion/error is returned only to the selected client.
// Round robin changes after completion, allowing at most one in-flight write.
module stereo_write_arbiter(
    input wire clk,rst_n,
    input wire [1:0] request_valid,
    output wire [1:0] request_ready,
    input wire [27:0] left_addr,right_addr,
    input wire [255:0] left_data,right_data,
    output reg [1:0] complete,error,
    output reg memory_valid,
    input wire memory_ready,
    output reg [27:0] memory_addr,
    output reg [255:0] memory_data,
    input wire memory_done,memory_error
);
    localparam IDLE=0,ISSUE=1,WAIT_DONE=2;
    reg [1:0] state;
    reg turn,owner;
    wire selected=request_valid[turn] ? turn : !turn;
    assign request_ready=(rst_n && state==IDLE && |request_valid) ?
                         (selected ? 2'b10 : 2'b01) : 2'b00;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=IDLE;turn<=0;owner<=0;complete<=0;error<=0;
            memory_valid<=0;memory_addr<=0;memory_data<=0;
        end else begin
            complete<=0;error<=0;
            case(state)
            IDLE: if(|request_valid) begin
                owner<=selected;memory_addr<=selected ? right_addr : left_addr;
                memory_data<=selected ? right_data : left_data;
                memory_valid<=1;state<=ISSUE;
            end
            ISSUE: if(memory_ready) begin
                memory_valid<=0;
                if(memory_done) begin
                    complete[owner]<=1;error[owner]<=memory_error;
                    turn<=!owner;state<=IDLE;
                end else state<=WAIT_DONE;
            end
            WAIT_DONE: if(memory_done) begin
                complete[owner]<=1;error[owner]<=memory_error;
                turn<=!owner;state<=IDLE;
            end
            default: state<=IDLE;
            endcase
        end
    end
endmodule
