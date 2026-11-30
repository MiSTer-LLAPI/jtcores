// SPDX-License-Identifier: GPL-3.0-or-later
// Exercise the real header, mapper and serial wrapper at synchronized reader
// inputs. Serial-wire timing and physical controllers still require hardware.
module cps1_hold_profile_tb;
    reg clk=0,reset=1,vb=0,osd=0;
    reg [2:0] mode=0;
    reg [63:0] status=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1,saturn=0;
    reg [1:0] changed=0;
    reg [15:0] usb1=0,usb2=0;
    reg rom=0,wr=0;
    reg [26:0] addr=0;
    reg [7:0] data=0;
    wire [2:0] profile;
    wire single_player,native_hold,profile_valid;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire menu,border;
    always #5 clk=~clk;
    cps1_autofire_header header(clk,rom,wr,addr,data,profile,single_player,native_hold,profile_valid);
    jtframe_serial_arcade #(.BUTTONS(6)) dut(
        .clk_50(clk),.clk_sys(clk),.rst(reset),.vblank(vb),.osd_active(osd),
        .repoll_off(1'b0),.mode(mode),.usb1(usb1),.usb2(usb2),.user_in(7'h7f),
        .info_clk(clk),.second_action(profile[0]),.native_hold(native_hold),.profile_valid(profile_valid),
        .autofire_enable(status[8]),.autofire_enable2(status[23] && !single_player),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),
        .autofire_rate1(status[26:25]),.autofire_rate2(status[28:27]),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    jtframe_mister_status menu_status(.status(status),.gun_border_en(border));
    task settle;repeat(10) @(negedge clk);endtask
    task frame;begin vb=1;settle;vb=0;settle;end endtask
    task put(input integer a,input integer d);
        begin @(negedge clk);addr=a;data=d;wr=1;@(negedge clk);wr=0;settle;end
    endtask
    task load_game(input [23:0] h);
        begin
            rom=1;put(0,0);put(16,h[23:16]);put(34,h[15:8]);put(39,h[7:0]);
            put(40,255);rom=0;settle;
        end
    endtask
    task change_mode(input [2:0] value);
        begin mode=value;repeat(7600) @(negedge clk);end
    endtask
    task release_buttons;begin p1=0;p2=0;settle;end endtask
    task no_auto;
        integer n;
        begin
            for(n=0;n<12;n=n+1) begin
                frame;
                if(joy1[4] || joy2[4]) $fatal(1,"Unexpected automatic B1");
                if(dut.af1.count!==0 || dut.af2.count!==0 || !dut.af1.phase || !dut.af2.phase)
                    $fatal(1,"Stale cadence counter after release/clear");
            end
        end
    endtask
    function [31:0] action(input integer b,input use_saturn);
        begin
            case(b)
                4: action=use_saturn ? 32'h100 : 32'h40;
                5: action=use_saturn ? 32'h200 : 32'h80;
                default: action=32'b1<<b;
            endcase
        end
    endfunction
    task native_cadence(input [1:0] rate1,rate2,input integer edges1,edges2);
        integer n,ones1,ones2,rises1,rises2;
        reg previous1,previous2;
        begin
            release_buttons;
            status[8]=1;status[23]=1;status[26:25]=rate1;status[28:27]=rate2;settle;
            // All game actions held: only B1 may pulse.
            p1=saturn ? 32'h30f : 32'hcf;p2=p1;settle;
            repeat(12) frame;
            previous1=joy1[4];previous2=joy2[4];
            ones1=0;ones2=0;rises1=0;rises2=0;
            for(n=0;n<24;n=n+1) begin
                frame;
                ones1=ones1+joy1[4];ones2=ones2+joy2[4];
                if(joy1[4] && !previous1) rises1=rises1+1;
                if(joy2[4] && !previous2) rises2=rises2+1;
                previous1=joy1[4];previous2=joy2[4];
                if(joy1[9:5]!==5'b11111 || joy2[9:5]!==5'b11111)
                    $fatal(1,"Native Hold changed B2-B6");
                if(start!==0 || coin!==0 || menu) $fatal(1,"Hold leaked into cabinet controls");
            end
            if(ones1!=12 || ones2!=12 || rises1!=edges1 || rises2!=edges2)
                $fatal(1,"Native cadence: rates %d/%d ones %d/%d edges %d/%d",rate1,rate2,ones1,ones2,rises1,rises2);
        end
    endtask
    reg [23:0] high_profiles[0:5];
    integer g,s,b,n,ones;
    initial begin
        high_profiles[0]=24'hff1a01;high_profiles[1]=24'h322308;
        high_profiles[2]=24'h321f09;high_profiles[3]=24'h322011;
        high_profiles[4]=24'hff1801;high_profiles[5]=24'h322601;
        force dut.u_llapi.buttons1_sync=p1;
        force dut.u_llapi.buttons2_sync=p2;
        force dut.u_llapi.valid1_sync=present1;
        force dut.u_llapi.valid2_sync=present2;
        force dut.u_llapi.saturn1_sync=saturn;
        force dut.u_llapi.saturn2_sync=saturn;
        force dut.llapi_type_changed=changed;
        settle;reset=0;change_mode(0);
        for(g=0;g<6;g=g+1) begin
            release_buttons;load_game(high_profiles[g]);
            if(!native_hold || !profile_valid) $fatal(1,"Native profile missing");
            for(s=0;s<2;s=s+1) begin
                saturn=s;status[8]=0;status[23]=0;settle;
                for(b=0;b<6;b=b+1) begin
                    p1=action(b,saturn);p2=p1;settle;
                    repeat(12) begin
                        frame;
                        if(joy1[9:4] !== (6'b1<<b) || joy2[9:4] !== (6'b1<<b))
                            $fatal(1,"Off changed native manual action %d in profile %d",b+1,g);
                    end
                end
                release_buttons;status[8]=1;status[23]=1;settle;
                // Regression: B4 is a game action and MUST NEVER create B1.
                p1=8;p2=8;settle;
                repeat(24) begin
                    frame;
                    if(joy1[9:4]!==6'b001000 || joy2[9:4]!==6'b001000)
                        $fatal(1,"B4 created B1 or changed other game actions");
                end
            end
        end
        native_cadence(0,1,4,2);
        native_cadence(2,0,6,4);
        native_cadence(3,2,4,6); // Reserved rate has the documented normal cadence.
        saturn=0;native_cadence(0,1,4,2);
        p1=32'hce;settle;ones=0;
        for(n=0;n<24;n=n+1) begin
            frame;if(joy1[4]) $fatal(1,"Released native B1 remains active");ones=ones+joy2[4];
        end
        if(ones!=12) $fatal(1,"P1 release changed P2 cadence");
        p1=1;status[8]=0;settle;ones=0;
        for(n=0;n<24;n=n+1) begin
            frame;if(!joy1[4]) $fatal(1,"Off must preserve manual B1");ones=ones+joy2[4];
        end
        if(ones!=12) $fatal(1,"P1 Off changed P2 cadence");
        release_buttons;status[8]=1;status[26:25]=0;status[28:27]=1;settle;
        p1=1;p2=1;settle;repeat(12) frame;
        changed=1;settle;changed=0;settle;ones=0;
        for(n=0;n<24;n=n+1) begin
            frame;
            if(joy1[4] || dut.af1.count!==0) $fatal(1,"P1 type change did not clear P1");
            ones=ones+joy2[4];
        end
        if(ones!=12) $fatal(1,"P1 type change disturbed P2");
        release_buttons;status[8]=1;status[23]=1;settle;p1=1;p2=1;settle;
        status[26:25]=2;status[28:27]=2;settle;no_auto;
        release_buttons;p1=1;p2=1;settle;
        osd=1;settle;
        if(joy1!==0 || joy2!==0 || start!==0 || coin!==0) $fatal(1,"OSD input leak");
        osd=0;settle;no_auto;
        release_buttons;p1=1;p2=1;settle;
        reset=1;settle;reset=0;settle;no_auto;
        release_buttons;p1=1;p2=0;settle;
        present1=0;usb1=16'h3f;settle;
        repeat(12) begin frame;if(joy1!==16'h3f) $fatal(1,"Disconnected USB fallback changed");end
        present1=1;usb1=0;settle;no_auto;
        release_buttons;p1=1;p2=1;settle;
        changed=3;settle;changed=0;settle;no_auto;
        release_buttons;p1=1;p2=1;settle;
        // Same policy and saved status across games must still clear the counter.
        load_game(24'h321f09);no_auto;
        release_buttons;p1=1;p2=1;settle;
        load_game(24'h322308);no_auto;
        release_buttons;p1=1;p2=1;settle;
        change_mode(4);
        force dut.pad_sys=9'h070;
        force dut.pad2_sys=9'h070;
        force dut.extra1_sys=3'b111;
        force dut.extra2_sys=3'b111;
        force dut.snac_af_sys=2'b11;
        settle;
        repeat(24) begin
            frame;
            if(joy1[9:4]!==6'b111111 || joy2[9:4]!==6'b111111)
                $fatal(1,"LLAPI Hold setting changed manual SNAC actions");
        end
        force dut.pad_sys=9'h000;force dut.pad2_sys=9'h000;
        force dut.extra1_sys=3'b001;force dut.extra2_sys=3'b001;
        repeat(24) begin
            frame;
            if(joy1[9:4]!==6'b001000 || joy2[9:4]!==6'b001000)
                $fatal(1,"SNAC B4 created B1 with saved LLAPI Hold");
        end
        release dut.pad_sys;release dut.pad2_sys;
        release dut.extra1_sys;release dut.extra2_sys;release dut.snac_af_sys;
        change_mode(0);no_auto;
        // The existing spare-B4 policy remains active for one, two, three actions.
        for(g=0;g<3;g=g+1) begin
            release_buttons;
            case(g)
                0: load_game(24'h3214c1); // Pang: one action
                1: load_game(24'hff0404); // Captain Commando: two actions/four players
                2: load_game(24'h201e00); // Final Fight: three actions
            endcase
            if(native_hold || !profile_valid) $fatal(1,"Spare profile changed");
            status[26:25]=0;status[28:27]=0;settle;p1=8;p2=8;settle;ones=0;
            for(n=0;n<24;n=n+1) begin frame;ones=ones+joy1[4];end
            if(ones!=12) $fatal(1,"Spare B4 cadence changed");
            load_game(24'h201e00);no_auto; // low-action to low-action, same saved settings
            release_buttons;p1=1;p2=1;settle;
            repeat(12) begin frame;if(!joy1[4] || !joy2[4])$fatal(1,"Spare policy consumed manual B1");end
        end
        release_buttons;p1=8;p2=8;settle;load_game(24'h322308);no_auto;
        release_buttons;p1=0;p2=0;settle;
        // Actual mapper Start/Coin/OSD and Sinden remain separate from native Hold.
        p1=32'h30;p2=32'h30;settle;
        if(start!==3 || coin!==3 || menu) $fatal(1,"Start/Coin mapping changed");
        p1=32'h04000021;p2=0;settle;
        if(!menu || joy1!==0 || start!==0 || coin!==0) $fatal(1,"LLAPI menu combo leaked controls");
        release_buttons;
        for(b=0;b<64;b=b+1) begin
            status=64'b1<<b;settle;
`ifdef JTFRAME_LIGHTGUN
            if(border !== (b==31)) $fatal(1,"Sinden border overlaps status bit %d",b);
`else
            if(border!==0) $fatal(1,"Non-lightgun core activated border at bit %d",b);
`endif
        end
        $display("PASS: CPS1 native/spare Hold, all six native headers, P1/P2 six manual actions and Saturn mapping, B4 isolation, independent cadence/Off/release, saved settings/game changes, OSD/reset/reconnect/mode/SNAC passthrough, menu combo and Sinden");
        $finish;
    end
endmodule
