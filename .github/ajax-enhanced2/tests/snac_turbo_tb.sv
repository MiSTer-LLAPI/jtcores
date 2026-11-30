// Simulate all six SNAC modes at the synchronized reader output; no hardware test.
// Normalized three-action helper coverage is distinct from physical PCE/NES,
// whose pin readers expose only two actions (see snac_wires_tb.sv).
// LLAPI BTN4-only Hold and manual BTN3 tests are in ajax-controls-tb.sv.
// Ajax has no CPU-slow option; Slow refers only to autofire cadence.
module snac_turbo_tb;
    reg clk=0, rst=1, vb=0, osd=0;
    reg [2:0] mode=0;
    reg [8:0] p1=0, p2=0;
    reg [63:0] status=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire menu;
    always #5 clk=~clk;
    jtframe_serial_arcade #(.BUTTONS(`JTFRAME_BUTTONS)) dut(
        .clk_50(clk),.clk_sys(clk),.rst(rst),.vblank(vb),.osd_active(osd),
        .repoll_off(1'b0),.mode(mode),.usb1(16'h08),.usb2(16'h04),.user_in(7'h7f),
        .info_clk(clk),.autofire_enable(status[8]),.autofire_enable2(status[23]),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),.autofire_rate1(status[26:25]),
        .autofire_rate2(status[28:27]),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    task settle; repeat(8) @(negedge clk); endtask
    task frame; begin vb=1; settle; vb=0; settle; end endtask
    task change_mode(input [2:0] value);
        begin mode=value; repeat(7600) @(negedge clk); end
    endtask
    task saved_hold_cadence(input integer bit_num, input integer dual_player);
        integer n,ones1,ones2,edges1,edges2;
        reg previous1,previous2;
        reg [15:0] other_actions;
        begin
            other_actions=16'h70 ^ (16'h1<<bit_num);
            ones1=0;ones2=0;edges1=0;edges2=0;
            previous1=joy1[bit_num];previous2=joy2[bit_num];
            for(n=0;n<12;n=n+1) begin
                frame;
                ones1=ones1+joy1[bit_num];ones2=ones2+joy2[bit_num];
                if(joy1[bit_num] && !previous1) edges1=edges1+1;
                if(joy2[bit_num] && !previous2) edges2=edges2+1;
                previous1=joy1[bit_num];previous2=joy2[bit_num];
                if((joy1 & other_actions)!==other_actions ||
                   (dual_player && (joy2 & other_actions)!==other_actions))
                    $fatal(1,"Saved Hold altered both other manual actions");
                if(start || menu) $fatal(1,"Saved Hold leaked to cabinet controls");
            end
            if(ones1!=6 || edges1!=3 || (dual_player && (ones2!=6 || edges2!=3)))
                $fatal(1,"Saved Hold rates altered fixed four-frame SNAC cadence");
        end
    endtask
    task tap(input integer player);
        begin
            if(player==1) p1[7]=1; else p2[7]=1;
            repeat(3) frame;
            if (start[player-1] || menu) $fatal(1,"Shortcut leaked to game/OSD: mode %d player %d",mode,player);
            if(player==1) p1[7]=0; else p2[7]=0;
            repeat(3) frame;
        end
    endtask
    task check_button(input integer player, bit_num, expected_on);
        integer n,count;
        begin
            count=0;
            for(n=0;n<12;n=n+1) begin
                frame;
                if (player==1) count=count+joy1[bit_num];
                else count=count+joy2[bit_num];
            end
            if (count!==expected_on) $fatal(1,"mode %d player %d bit %d expected %d on, got %d",mode,player,bit_num,expected_on,count);
        end
    endtask
    integer i,b;
    initial begin
        force dut.port1=p1;
        force dut.port2=p2;
        settle; rst=0;
        for(i=1;i<=6;i=i+1) begin
            status=0;change_mode(i);
            p1[7]=1; settle;
            if(start!==1) $fatal(1,"ordinary Start: mode %d",i);
            p1[4]=1;settle;
            repeat(12) begin
                frame;
                if(!start[0] || !joy1[4]) $fatal(1,"Start-first Machine Gun changed");
            end
            p1=0;settle;
            p1=9'h090;settle;
            if(!start[0] || !joy1[4]) $fatal(1,"Simultaneous Start+Machine Gun changed");
            p1=0;settle;
            for(b=4;b<=6;b=b+1) begin
                p1[b]=1; settle;
                repeat(2) tap(1);
                check_button(1,b,12);
                tap(1);
                check_button(1,b,6);
                // Programmed turbo must not make Start-first action drop fire.
                p1=0;settle;p1[7]=1;settle;p1[b]=1;settle;
                repeat(12) begin
                    frame;
                    if(i==3 && b==6)begin
                        if(!menu || joy1 || start)$fatal(1,"DB15 Start-first button3 must retain the original OSD chord");
                    end else if(!start[0] || !joy1[b] || menu)
                        $fatal(1,"Programmed turbo broke Start-first continuous action");
                end
                p1[7]=0;settle;check_button(1,b,6);
                if(i==3 || i==4 || i==6) begin
                    p2[b]=1; settle;
                    check_button(2,b,12);
                    repeat(3) tap(2);
                    check_button(2,b,6);
                    p2=0; settle;
                    check_button(2,b,0);
                end else if(joy2!==8) $fatal(1,"P2 USB altered in 1P mode");
                osd=1; settle;
                if(joy1!==0) $fatal(1,"OSD input leak");
                osd=0; settle;
                check_button(1,b,6);
                p1=0; settle;
                check_button(1,b,0);
                p1[b]=1; settle;
                repeat(3) tap(1);
                check_button(1,b,12);
                p1=0; settle;
            end
            if(i==3) begin
                p1='hc0; settle; if(!menu) $fatal(1,"DB15 original chord");
                p1=0; settle; p1='h40; settle; p1='hc0; repeat(36) frame;
                if(!menu) $fatal(1,"DB15 long chord with button first");
            end else begin
                p1='h94; settle; if(!menu) $fatal(1,"directional OSD chord");
            end
            p1=0; settle;
            p1='h100; settle; if(!coin[0]) $fatal(1,"coin");
            p1='h10; settle; repeat(3) tap(1); check_button(1,4,6);
            p1=0; settle;
            change_mode(0);
            p1='h90; settle; if(joy1!==8 || start!==0 || menu) $fatal(1,"SNAC altered LLAPI or USB");
            p1=0; settle;
        end
        change_mode(4); p1='h10; settle; check_button(1,4,12);
        // Bounced or interrupted presses cannot finish a triple tap.
        repeat(2) tap(1); p1='h20; settle; p1='h10; settle;
        p1[7]=1; frame; p1[7]=0; repeat(3) frame;
        repeat(2) tap(1); check_button(1,4,12);
        tap(1); check_button(1,4,6);
        rst=1; settle; rst=0; settle; check_button(1,4,12);
        // Existing saved menu Hold/Speed settings coexist with Start x3.
        // Exercise the two layers without pressing any spare Hold control.
        force dut.snac_af=2'b0;
        force dut.db_af=2'b0;
        for(i=1;i<=6;i=i+1) begin
            p1=0;p2=0;status=0;change_mode(0);change_mode(i);
            status[8]=1;status[23]=1;status[26:25]=1;status[28:27]=2;
            for(b=4;b<=6;b=b+1) begin
                p1=0;p2=0;rst=1;settle;rst=0;settle;
                p1[b]=1;settle;repeat(3) tap(1);
                if(i==3 || i==4 || i==6) begin
                    p2[b]=1;settle;repeat(3) tap(2);
                end
                p1[6:4]=3'b111;
                if(i==3 || i==4 || i==6) p2[6:4]=3'b111;
                settle;saved_hold_cadence(b,i==3 || i==4 || i==6);
                p1=0;p2=0;settle;p1[7]=1;settle;p1[6:4]=7;settle;
                repeat(12) begin
                    frame;
                    if(i==3)begin
                        if(!menu || joy1 || start)$fatal(1,"DB15 full action chord must retain OSD");
                    end else if(joy1[6:4]!==7 || !start[0] || menu)
                        $fatal(1,"Saved Hold broke Start-first manual three-action input");
                end
                p1=0;p2=0;settle;
            end
        end
        $display("PASS: saved P1/P2 Hold with Slow/Fast does not alter four-frame SNAC turbo, both other manual actions or Start-first action");
        $display("PASS: Ajax three-action normalized SNAC Start x3 on/off, all 6 modes, independent P1/P2 on DB15/SNES/NES, USB passthrough, OSD/coin/menu, Start-first/simultaneous action, reserved gesture without game Start, preserved DB15 Start+button3 OSD, release, bounce, reset and mode changes");
        $finish;
    end
endmodule
