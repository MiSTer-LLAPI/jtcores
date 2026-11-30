// SPDX-License-Identifier: GPL-3.0-or-later
// Exercise the real LLAPI mapper and shared serial wrapper at their synchronized
// input boundary. This does not replace serial-wire or physical MiSTer testing.
module controls_ajax_tb;
    reg clk=0, reset=1, vb=0, osd=0;
    reg [2:0] mode=0;
    reg [63:0] status=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1;
    reg [1:0] changed=0;
    reg [15:0] usb1=0,usb2=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire menu,border;
    always #5 clk=~clk;
    jtframe_serial_arcade #(.BUTTONS(`JTFRAME_BUTTONS)) dut(
        .clk_50(clk),.clk_sys(clk),.rst(reset),.vblank(vb),.osd_active(osd),
        .repoll_off(1'b0),.mode(mode),.usb1(usb1),.usb2(usb2),.user_in(7'h7f),
        .info_clk(clk),.autofire_enable(status[8]),.autofire_enable2(status[23]),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),
        .autofire_rate1(status[26:25]),.autofire_rate2(status[28:27]),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    jtframe_mister_status menu_status(.status(status),
`ifdef JTFRAME_CRT480I
        .crt_on(1'b0),
`endif
        .gun_border_en(border));

    task settle; repeat(10) @(negedge clk); endtask
    task frame; begin vb=1; settle; vb=0; settle; end endtask
    task change_mode(input [2:0] value);
        begin mode=value; repeat(7600) @(negedge clk); end
    endtask
    task release_buttons;
        begin p1=0; p2=0; settle; end
    endtask
    task no_auto;
        integer n;
        begin
            for(n=0;n<12;n=n+1) begin
                frame;
                if(joy1[4] || joy2[4]) $fatal(1,"Unexpected automatic Machine Gun");
            end
        end
    endtask
    task cadence(input [1:0] rate1,rate2,input integer edges1,edges2);
        integer n,ones1,ones2,rises1,rises2;
        reg previous1,previous2;
        begin
            release_buttons;
            status[8]=1;status[23]=1;status[26:25]=rate1;status[28:27]=rate2;
            settle;
            // The spare LLAPI action requests Machine Gun; Missile/Super Weapon remain held.
            p1=32'h0e;p2=32'h0e;settle;
            repeat(12) frame;
            previous1=joy1[4];previous2=joy2[4];
            ones1=0;ones2=0;rises1=0;rises2=0;
            for(n=0;n<24;n=n+1) begin
                frame;
                ones1=ones1+joy1[4];ones2=ones2+joy2[4];
                if(joy1[4] && !previous1) rises1=rises1+1;
                if(joy2[4] && !previous2) rises2=rises2+1;
                previous1=joy1[4];previous2=joy2[4];
                if(joy1[6:5]!==2'b11 || joy2[6:5]!==2'b11)
                    $fatal(1,"Automatic Machine Gun changed manual Missile/Super Weapon");
                if(start!==0 || coin!==0 || menu) $fatal(1,"Autofire leaked into cabinet controls");
            end
            if(ones1!=12 || ones2!=12 || rises1!=edges1 || rises2!=edges2)
                $fatal(1,"Independent cadence: rates %d/%d ones %d/%d edges %d/%d",
                       rate1,rate2,ones1,ones2,rises1,rises2);
        end
    endtask

    integer b,n,count,r,h;
    initial begin
        force dut.u_llapi.buttons1_sync=p1;
        force dut.u_llapi.buttons2_sync=p2;
        force dut.u_llapi.valid1_sync=present1;
        force dut.u_llapi.valid2_sync=present2;
        force dut.u_llapi.saturn1_sync=1'b0;
        force dut.u_llapi.saturn2_sync=1'b0;
        force dut.llapi_type_changed=changed;
        settle;reset=0;change_mode(0);

        for(b=0;b<3;b=b+1) begin
            p1=1<<b;p2=1<<b;settle;
            if(joy1[6:4] !== (3'b001<<b) || joy2[6:4] !== (3'b001<<b))
                $fatal(1,"Original Machine Gun/Missile/Super Weapon mapping changed: %d",b);
        end
        p1=32'h01000000;p2=32'h08000000;settle;
        if(joy1[3:0]!==1 || joy2[3:0]!==8) $fatal(1,"Directions changed");
        p1=32'h30;p2=32'h50;settle;
        if(start!==3 || coin!==3 || menu) $fatal(1,"Original Start/Coin mapping changed");
        p1=8;p2=8;no_auto; // Off remains the default.

        // Ajax consumes all three LLAPI actions: BTN3 is never an autofire alias.
        for(h=0;h<2;h=h+1)for(r=0;r<4;r=r+1)begin
            release_buttons;
            status[8]=h;status[23]=h;status[26:25]=r;status[28:27]=3-r;
            p1=4;p2=4;settle;
            repeat(24)begin
                frame;
                if(joy1!==16'h40 || joy2!==16'h40 || start || coin || menu)
                    $fatal(1,"BTN3 lost manual Super Weapon or became Machine Gun turbo");
            end
        end
        release_buttons;
        cadence(0,1,4,2); // Normal: six frames; Slow: twelve frames.
        cadence(2,0,6,4); // Fast: four frames; P2 stays independent.
        cadence(1,2,2,6); // Each player's remaining speed is independent too.
        status[8]=0;settle;
        count=0;
        for(n=0;n<12;n=n+1) begin
            frame;
            if(joy1[4]) $fatal(1,"Disabling P1 failed");
            count=count+joy2[4];
        end
        if(count!=6) $fatal(1,"Disabling P1 affected P2");
        release_buttons;status[8]=1;settle;
        p1=7;p2=7;settle;
        repeat(12) begin frame;if(joy1[6:4]!==3'b111 || joy2[6:4]!==3'b111) $fatal(1,"Manual Machine Gun was gated");end

        release_buttons;p1=8;p2=8;settle;
        osd=1;settle;
        if(joy1!==0 || joy2!==0 || start!==0 || coin!==0) $fatal(1,"OSD input leak");
        osd=0;settle;no_auto; // Held inputs cannot restart after the menu closes.
        release_buttons;p1=8;p2=8;settle;
        reset=1;settle;reset=0;settle;no_auto;

        release_buttons;p1=8;p2=0;settle;
        present1=0;usb1=16'h70;settle;
        if(joy1!==16'h70) $fatal(1,"Disconnected P1 did not fall back to USB");
        present1=1;usb1=0;settle;no_auto;
        release_buttons;present2=0;usb1=16'h70;usb2=16'h40;settle;
        if(joy2!==16'h70) $fatal(1,"Single LLAPI P1 did not preserve P2 fallback to USB1");
        present1=0;settle;
        if(joy1!==16'h70 || joy2!==16'h40) $fatal(1,"Both absent ports did not preserve USB1/USB2");
        present1=1;present2=1;usb1=0;usb2=0;settle;
        release_buttons;p1=8;p2=8;settle;
        changed=3;settle;changed=0;settle;no_auto;
        release_buttons;p1=8;p2=8;settle;
        change_mode(4);
        if(joy1!==0 || joy2!==0) $fatal(1,"LLAPI held state leaked into SNES mode");
        change_mode(0);no_auto;
        release_buttons;

        // Manual Super Weapon resumes after OSD; it must not arm Machine Gun.
        p1=4;p2=4;settle;osd=1;settle;
        if(joy1 || joy2 || start || coin)$fatal(1,"OSD failed to inhibit Super Weapon");
        osd=0;settle;
        repeat(24)begin
            frame;
            if(joy1!==16'h40 || joy2!==16'h40)$fatal(1,"Manual BTN3 changed across OSD");
        end
        release_buttons;

        // Ajax has no lightgun. Also exercise the shared Enhanced helper
        // with LIGHTGUN defined to ensure its border uses bit31, never bit8.
        for(b=0;b<64;b=b+1) begin
            status=64'b1<<b;settle;
`ifdef JTFRAME_LIGHTGUN
            if(border !== (b==31)) $fatal(1,"Sinden border overlaps status bit %d",b);
`else
            if(border!==0) $fatal(1,"Non-lightgun core activated a border at bit %d",b);
`endif
        end
        $display("PASS: Ajax LLAPI BTN4-only P1/P2 Machine Gun cadence, BTN3 remains manual Super Weapon, manual Missile/Super Weapon, Start/Coin, USB fallback, OSD/reset/reconnect/mode-change release and Sinden separation");
        $finish;
    end
endmodule
