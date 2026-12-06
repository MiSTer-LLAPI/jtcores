module cabinet_autofire_tb;
    reg clk=0, vb=0, rst=1, osd=0, wr=0, rom=0;
    reg [26:0] addr=0;
    reg [7:0] data=0;
    reg [15:0] p3=0, p4=0;
    wire [1:0] present;
    wire [15:0] j3,j4;
    always #5 clk=~clk;

    jts16b_autofire_cabinet cabinet(clk,clk,rom,wr,addr,data,present);
    jts16b_extra_autofire player3(clk,rst,vb,osd,present[0],2'd0,p3,j3);
    jts16b_extra_autofire player4(clk,rst,vb,osd,present[1],2'd2,p4,j4);

    task settle; repeat(5) @(negedge clk); endtask
    task frame; begin vb=1; settle; vb=0; settle; end endtask
    task load(input [26:0] address, input [7:0] value);
        begin
            addr=address; data=value; rom=1; wr=1; settle;
            wr=0; rom=0; settle;
        end
    endtask
    task verify_rate(input [1:0] expected_players, input integer p3_transitions,p4_transitions);
        integer i, changes3, changes4;
        reg last3,last4;
        begin
            p3=0; p4=0; settle;
            if(present!==expected_players) $fatal(1,"incorrect player count mask");
            p3='h73; p4='h94; settle;
            last3=j3[4]; last4=j4[4];
            changes3=0; changes4=0;
            for(i=0;i<12;i=i+1) begin
                frame;
                if(j3[15:5]!==p3[15:5] || j3[3:0]!==p3[3:0] ||
                   j4[15:5]!==p4[15:5] || j4[3:0]!==p4[3:0])
                    $fatal(1,"autofire affected other controls");
                changes3=changes3+(last3!=j3[4]); changes4=changes4+(last4!=j4[4]);
                last3=j3[4]; last4=j4[4];
            end
            if(changes3!=p3_transitions || changes4!=p4_transitions)
                $fatal(1,"autofire rates %d and %d",changes3,changes4);
            osd=1; settle;
            if(j3[4] || j4[4]) $fatal(1,"fire leaked into OSD");
            p3=0; p4=0; osd=0; settle;
            if(j3[4] || j4[4]) $fatal(1,"fire persisted on release");
        end
    endtask
    initial begin
        settle; rst=0;
        load(27'h18,8'h16); verify_rate(2'b01,4,0); // Bullet
        load(27'h18,8'h14); verify_rate(2'b11,4,6); // Dunk Shot
        load(27'h18,8'h13); verify_rate(2'b11,4,6); // Passing Shot (4P), Center Court
        load(0,0); verify_rate(2'b00,0,0); // new ROM clears the profile
        load(27'h18,8'h10); verify_rate(2'b00,0,0); // Passing Shot (2P)
        $display("PASS: Sega System 16B 2P/3P/4P profiles and independent P3/P4 autofire");
        $finish;
    end
endmodule
