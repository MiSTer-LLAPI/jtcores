// Regression for the actual LLAPI receive-start state machine, using wire input.
// Short DATA-high bursts separated by low samples must not accumulate into ACK.
`timescale 1ns/1ps
module start_samples_tb;
    reg clk=0, enable=0, remote_latch=1, remote_data=1;
    wire host_latch,host_data;
    wire valid,update;
    always #10 clk=~clk;
    LLAPI_Enhanced #(.COMMAND_INTERFACE(0), .AUTO_MODES(0), .IMMEDIATE_REPOLL(0)) dut(
        .CLK_50M(clk), .LLAPI_SYNC(1'b0), .ENABLE(enable), .REPOLL_OFF(1'b0),
        .IO_LATCH_IN(host_latch & remote_latch), .IO_DATA_IN(host_data & remote_data),
        .IO_LATCH_OUT(host_latch), .IO_DATA_OUT(host_data),
        .STATUS_VALID(valid), .STATUS_UPDATE(update));
    task ticks(input integer n); repeat(n) @(negedge clk); endtask
    task expect_opcode(input [7:0] wanted);
        reg [7:0] decoded;
        begin
            @(negedge host_latch); ticks(251);
            for(integer i=0;i<8;i=i+1) begin
                decoded[i]=~host_data;
                if(i<7) ticks(224);
            end
            if(decoded!==wanted) $fatal(1,"Unexpected opcode %h, wanted %h",decoded,wanted);
            @(posedge host_latch);
        end
    endtask
    initial begin
        ticks(5);enable=1;
        expect_opcode(8'h00);ticks(152);
        remote_latch=0;remote_data=0;ticks(500);
        if(dut.state!==dut.STATE_READ_START || dut.stage!==dut.READ_POLL)
            $fatal(1,"Poll did not enter the actual receive-start state");
        repeat(4) begin
            remote_data=1;ticks(7);
            remote_data=0;ticks(8);
            if(dut.state!==dut.STATE_READ_START || dut.count!==0)
                $fatal(1,"Separated high DATA samples accumulated into a false ACK");
            if(valid || update) $fatal(1,"Incomplete ACK produced a controller report");
        end
        // A real contiguous high run completes the ACK and allows Status.
        remote_data=1;remote_latch=1;
        expect_opcode(8'h01);
        $display("PASS LLAPI1.2: DATA low resets each short high run; contiguous ACK allows Status");
        $finish;
    end
    initial begin #20000000;$fatal(1,"DATA consecutive-samples bench timeout");end
endmodule
