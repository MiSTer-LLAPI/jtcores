module pcm_tb;
    reg clk=0, rst=1, cs=0, we=0;
    reg [8:0] addr=0;
    reg [7:0] din=0;
    wire [7:0] dout;
    wire nmi_n, rom_cs;
    wire signed [15:0] left,right;
    always #5 clk=~clk;
    k054539 dut(.clk(clk), .rst(rst), .cen(1'b1), .timeout(nmi_n),
        .addr(addr), .we(we), .rd(!we), .cs(cs), .din(din), .dout(dout),
        .rom_cs(rom_cs), .rom_data(8'h40), .rom_ok(1'b1),
        .left(left), .right(right), .debug_bus(8'd0));
    task write_reg(input [8:0] reg_addr, input [7:0] data);
        begin
            @(negedge clk); addr=reg_addr; din=data; cs=1; we=1;
            @(negedge clk); we=0; #1;
            if(dout!==data) $fatal(1,"register readback failed at %h",reg_addr);
            cs=0;
        end
    endtask
    initial begin
        repeat(2) @(negedge clk);
        rst=0;
        if(!nmi_n) $fatal(1,"NMI asserted at reset");
        write_reg(9'h127,8'hff);
        write_reg(9'h12f,8'h21);
        write_reg(9'h002,8'h01);
        write_reg(9'h005,8'h18);
        write_reg(9'h114,8'h01);
        repeat(2000) @(negedge clk);
        if(left<=0 || right<=0) $fatal(1,"no stereo PCM output");
        if(!nmi_n) $fatal(1,"early timer");
        repeat(8000) @(negedge clk);
        if(nmi_n) $fatal(1,"timer did not assert");
        write_reg(9'h12f,8'h01);
        if(!nmi_n) $fatal(1,"timer disable did not clear NMI");
        $display("PASS: K054539 register readback, PCM and active-low NMI");
        $finish;
    end
endmodule
