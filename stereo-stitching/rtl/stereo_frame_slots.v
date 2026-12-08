// Three DDR frame slots per camera, managed in one storage clock domain.
// done is asserted only after all writes for a complete frame have finished.
// bad discards that completed write. Start while busy is rejected, never cancels
// outstanding DDR transactions. frame_boundary must be a synchronized display
// handshake after the previous frame's outstanding reads have drained.
// Timestamps share a storage-domain counter; maximum separation < 2^31 ticks.
module stereo_frame_slots #(parameter MAX_SKEW=100000)(
    input wire clk,rst_n,
    input wire [1:0] start,done,bad,
    input wire [31:0] timestamp,
    input wire frame_boundary,
    output wire [1:0] busy,
    output wire [1:0] left_write_slot,right_write_slot,
    output wire [1:0] left_display_slot,right_display_slot,
    output reg display_valid,
    output reg pair_changed,
    output reg [31:0] displayed_pairs,dropped_frames,repeated_frames,
    output wire [31:0] display_skew
);
    reg [1:0] active,pending;
    reg [1:0] ws[0:1],ps[0:1],ds[0:1];
    reg [31:0] wt[0:1],pt[0:1];
    reg [31:0] skew;
    reg [1:0] an,pn;
    reg [1:0] wn[0:1],qn[0:1],dn[0:1];
    reg [31:0] wtn[0:1],ptn[0:1],skewn;
    reg dvn,changed;
    reg [31:0] drops,repeats,pairs;
    reg signed [31:0] delta;
    integer cam,slot,free_slot;
    assign busy=active;
    assign left_write_slot=ws[0];assign right_write_slot=ws[1];
    assign left_display_slot=ds[0];assign right_display_slot=ds[1];
    assign display_skew=skew;
    always @* begin
        an=active;pn=pending;dvn=display_valid;changed=0;
        drops=0;repeats=0;pairs=0;skewn=skew;delta=0;free_slot=-1;
        for(cam=0;cam<2;cam=cam+1) begin
            wn[cam]=ws[cam];qn[cam]=ps[cam];dn[cam]=ds[cam];
            wtn[cam]=wt[cam];ptn[cam]=pt[cam];
            if(done[cam] && active[cam]) begin
                an[cam]=0;
                if(bad[cam]) drops=drops+1;
                else begin
                    if(pn[cam]) drops=drops+1;
                    pn[cam]=1;qn[cam]=ws[cam];ptn[cam]=wt[cam];
                end
            end
        end
        if(frame_boundary) begin
            if(pn==2'b11) begin
                delta=$signed(ptn[0]-ptn[1]);
                if(delta>MAX_SKEW) begin pn[1]=0;drops=drops+1;repeats=1;end
                else if(delta< -MAX_SKEW) begin pn[0]=0;drops=drops+1;repeats=1;end
                else begin
                    dn[0]=qn[0];dn[1]=qn[1];pn=0;dvn=1;changed=1;pairs=1;
                    skewn=(delta<0)?-delta:delta;
                end
            end else repeats=1;
        end
        for(cam=0;cam<2;cam=cam+1) begin
            if(start[cam]) begin
                free_slot=-1;
                for(slot=2;slot>=0;slot=slot-1)
                    if(!(an[cam] && wn[cam]==slot) &&
                       !(pn[cam] && qn[cam]==slot) &&
                       !(dvn && dn[cam]==slot)) free_slot=slot;
                if(!an[cam] && free_slot>=0) begin
                    an[cam]=1;wn[cam]=free_slot;wtn[cam]=timestamp;
                end else drops=drops+1;
            end
        end
    end
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            active<=0;pending<=0;display_valid<=0;pair_changed<=0;skew<=0;
            displayed_pairs<=0;dropped_frames<=0;repeated_frames<=0;
            for(i=0;i<2;i=i+1) begin ws[i]<=0;ps[i]<=0;ds[i]<=0;wt[i]<=0;pt[i]<=0;end
        end else begin
            active<=an;pending<=pn;display_valid<=dvn;pair_changed<=changed;skew<=skewn;
            displayed_pairs<=displayed_pairs+pairs;
            dropped_frames<=dropped_frames+drops;
            repeated_frames<=repeated_frames+repeats;
            for(i=0;i<2;i=i+1) begin ws[i]<=wn[i];ps[i]<=qn[i];ds[i]<=dn[i];wt[i]<=wtn[i];pt[i]<=ptn[i];end
        end
    end
endmodule
