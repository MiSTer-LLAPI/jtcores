// SPDX-License-Identifier: GPL-3.0-or-later
// Real header -> serial wrapper -> JTFRAME joystick path -> CPS1 CPU data input.
// The fx68k test double below issues reads; it does not execute game ROMs.
module cps1_quiz_controls_tb;
    reg clk=0,rst=1,vb=0,osd=0,rom=0,wr=0;
    reg [26:0] addr=0;
    reg [7:0] data=0;
    reg [2:0] mode=0;
    reg hold1=0,hold2=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1;
    reg [15:0] usb1=0,usb2=0;
    reg [8:0] pad1=0,pad2=0;
    reg [2:0] extra1=0,extra2=0;
    wire [2:0] profile;
    wire single_player,native_hold,profile_valid;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin,game_start,game_coin;
    wire [9:0] game1,game2;
    wire menu;
    always #5 clk=~clk;
    cps1_autofire_header header(clk,rom,wr,addr,data,profile,single_player,native_hold,profile_valid);
    jtframe_serial_arcade #(.BUTTONS(6)) serial(
        .clk_50(clk),.clk_sys(clk),.rst(rst),.vblank(vb),.osd_active(osd),
        .repoll_off(1'b0),.mode(mode),.usb1(usb1),.usb2(usb2),.user_in(7'h7f),
        .info_clk(clk),.second_action(profile[0]),.native_hold(native_hold),.profile_valid(profile_valid),
        .autofire_enable(hold1),.autofire_enable2(hold2),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),
        .autofire_rate1(2'd0),.autofire_rate2(2'd0),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    jtframe_joysticks inputs(
        .rst(rst),.clk(clk),.vs(vb),.locked(1'b0),.rot(1'b0),.rot_ccw(1'b0),.joy1_pos(2'd0),
        .board_coin(coin),.board_start(start),.key_coin(4'd0),.key_start(4'd0),
        .joy_coin(4'd0),.joy_start(4'd0),.key_service(1'b0),.joy_service(1'b0),
        .key_tilt(1'b0),.key_reset(1'b0),.cab_active(1'b0),.cab_inputs(21'd0),
        .ana1(16'd0),.ana2(16'd0),.board_joy1(joy1),.board_joy2(joy2),
        .board_joy3(16'd0),.board_joy4(16'd0),.key_joy1(10'd0),.key_joy2(10'd0),
        .key_joy3(10'd0),.key_joy4(10'd0),.joy_test(1'b0),.key_test(1'b0),
        .mouse_but_1p(3'd0),.mouse_but_2p(3'd0),.game_joy1(game1),.game_joy2(game2),
        .game_coin(game_coin),.game_start(game_start));
    jtcps1_main main(
        .rst(rst),.clk(clk),.turbo(1'b0),.V(9'd0),.LVBL(1'b1),.LHBL(1'b1),
        .mmr_dout(16'hffff),.joymode(2'd1),.charger(1'b0),
        .joystick1(game1),.joystick2(game2),.dial_x(2'd0),.dial_y(2'd0),
        .cab_1p(game_start[1:0]),.coin(game_coin[1:0]),.service(1'b1),.tilt(1'b1),
        .busreq(1'b0),.ram_data(16'hffff),.ram_ok(1'b1),.rom_data(16'hffff),.rom_ok(1'b1),
        .dip_pause(1'b1),.dip_test(1'b1),.dipsw_a(8'hff),.dipsw_b(8'hff),.dipsw_c(8'hff));

    task settle; repeat(24) @(negedge clk); endtask
    task frame; begin vb=1;settle;vb=0;settle;end endtask
    task put(input integer a,input integer d);
        begin @(negedge clk);addr=a;data=d;wr=1;@(negedge clk);wr=0;settle;end
    endtask
    task load_game(input [23:0] h);
        begin
            rom=1;put(0,0);put(16,h[23:16]);put(34,h[15:8]);put(39,h[7:0]);
            rom=0;settle;
            if(!native_hold || !profile_valid || profile!=0 || single_player)
                $fatal(1,"Quiz did not select its native four-answer profile: %h",h);
        end
    endtask
    task change_mode(input [2:0] value);
        begin mode=value;repeat(7600) @(negedge clk);settle;end
    endtask
    task release_all;
        begin p1=0;p2=0;usb1=0;usb2=0;pad1=0;pad2=0;extra1=0;extra2=0;settle;frame;end
    endtask
    task expect_cpu(input [15:0] asserted);
        begin
            if(main.u_cpu.iEdb !== ~asserted || main.cpu_din !== ~asserted)
                $fatal(1,"CPU answer read expected %h, got %h",~asserted,main.u_cpu.iEdb);
            if(menu || coin!=0) $fatal(1,"Answer input leaked into menu/coin");
        end
    endtask
    task serial_action(input integer player,button);
        begin
            if(button<4) begin
                if(player==1)pad1=9'b1<<(button+3);else pad2=9'b1<<(button+3);
            end else begin
                if(player==1)extra1=1;else extra2=1;
            end
            settle;
        end
    endtask
    task triple_start;
        integer n;
        begin
            for(n=0;n<3;n=n+1)begin
                // The preserved helper debounces down/up over two frames each.
                pad1[7]=1;pad2[7]=1;repeat(2)frame;
                if(start!=0)$fatal(1,"SNAC turbo gesture leaked Start");
                pad1[7]=0;pad2[7]=0;repeat(2)frame;
            end
        end
    endtask

    integer g,h,player,button,n,ones,mode_index,ones1,ones2;
    reg [15:0] mask;
    reg [23:0] quiz[0:1];
    initial begin
        quiz[0]=24'hff1801;quiz[1]=24'h322601;
        force serial.u_llapi.buttons1_sync=p1;
        force serial.u_llapi.buttons2_sync=p2;
        force serial.u_llapi.valid1_sync=present1;
        force serial.u_llapi.valid2_sync=present2;
        force serial.u_llapi.saturn1_sync=1'b0;
        force serial.u_llapi.saturn2_sync=1'b0;
        force serial.llapi_type_changed=2'd0;
        force serial.pad_sys=pad1;force serial.pad2_sys=pad2;
        force serial.extra1_sys=extra1;force serial.extra2_sys=extra2;
        force serial.snac_af_sys=2'b11;force serial.db_af_sys=2'b11;
        settle;rst=0;change_mode(0);
        for(g=0;g<2;g=g+1)begin
            release_all;present1=1;present2=1;change_mode(0);load_game(quiz[g]);
            for(h=0;h<2;h=h+1)begin
                release_all;hold1=h;hold2=h;settle;release_all;
                for(player=1;player<=2;player=player+1)begin
                    for(button=1;button<=4;button=button+1)begin
                        release_all;mask=16'b1<<(button+3+(player-1)*8);
                        if(player==1)p1=32'b1<<(button-1);else p2=32'b1<<(button-1);
                        settle;ones=0;
                        for(n=0;n<12;n=n+1)begin
                            frame;
                            if(h && button==1)begin
                                if((main.u_cpu.iEdb | mask)!==16'hffff)
                                    $fatal(1,"Hold changed another CPU answer/player: game %d P%d data %h mask %h",g,player,main.u_cpu.iEdb,mask);
                                if((~main.u_cpu.iEdb & mask)!=0)ones=ones+1;
                            end else expect_cpu(mask);
                        end
                        if(h && button==1 && ones!=6)$fatal(1,"Native B1 cadence did not reach CPU");
                        release_all;expect_cpu(0);
                    end
                end
            end
            // Saved Hold must not transform disconnected USB actions.
            release_all;present1=0;present2=0;hold1=1;hold2=1;settle;
            for(player=1;player<=2;player=player+1)begin
                for(button=1;button<=4;button=button+1)begin
                    release_all;mask=16'b1<<(button+3+(player-1)*8);
                    if(player==1)usb1=16'b1<<(button+3);else usb2=16'b1<<(button+3);
                    settle;repeat(12)begin frame;expect_cpu(mask);end
                    release_all;expect_cpu(0);
                end
            end
            // Two-player SNAC interfaces which expose four manual answers.
            for(mode_index=3;mode_index<=4;mode_index=mode_index+1)begin
                release_all;change_mode(mode_index);
                for(player=1;player<=2;player=player+1)begin
                    for(button=1;button<=4;button=button+1)begin
                        release_all;serial_action(player,button);
                        mask=16'b1<<(button+3+(player-1)*8);
                        repeat(12)begin frame;expect_cpu(mask);end
                        release_all;expect_cpu(0);
                    end
                end
                // Start x3 still programs B4 independently of saved LLAPI Hold.
                release_all;extra1=1;extra2=1;settle;triple_start;
                ones1=0;ones2=0;
                for(n=0;n<12;n=n+1)begin
                    frame;
                    if((~main.u_cpu.iEdb & 16'h7f7f)!=0)$fatal(1,"SNAC B4 turbo changed other CPU answers");
                    if(!main.u_cpu.iEdb[7])ones1=ones1+1;
                    if(!main.u_cpu.iEdb[15])ones2=ones2+1;
                end
                if(ones1!=6 || ones2!=6)$fatal(1,"SNAC B4 Start x3 cadence missing at CPU");
                triple_start;
                repeat(12)begin frame;expect_cpu(16'h8080);end
                release_all;expect_cpu(0);
            end
        end
        $display("PASS: both historical quizzes, P1/P2 B1-B4 to real CPS1 CPU input, Off/native Hold/B4 isolation/release, manual USB fallback, DB15/SNES and B4 Start x3");
        $finish;
    end
endmodule

// Deterministic CPU bus reader, used only by this test. The actual game input
// decode and sys_data/cpu_din registers are the unmodified jtcps1_main module.
module fx68k(
    input clk,extReset,pwrUp,enPhi1,enPhi2,
    output [23:1] eab,input [15:0] iEdb,output [15:0] oEdb,
    output eRWn,LDSn,UDSn,ASn,input VPAn,output FC0,FC1,FC2,
    input BERRn,HALTn,BRn,BGACKn,output BGn,
    input DTACKn,IPL0n,IPL1n,IPL2n,output oRESETn,oHALTEDn,VMAn,E
);
    assign eab=23'h400000; // Byte address 0x800000: P1/P2 controls.
    assign oEdb=0;
    assign eRWn=1;assign LDSn=0;assign UDSn=0;assign ASn=0;
    assign FC0=1;assign FC1=0;assign FC2=1;assign BGn=1;
    assign oRESETn=1;assign oHALTEDn=1;assign VMAn=1;assign E=0;
endmodule
