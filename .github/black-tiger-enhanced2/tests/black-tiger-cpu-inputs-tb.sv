// SPDX-License-Identifier: GPL-3.0-or-later
// LLAPI/SNAC synchronized input -> actual JTFRAME joystick path -> actual
// Black Tiger input decode and combinational CPU data input. Only the Z80 is a
// deterministic bus-reader test double; no game ROM or physical board is run.
module black_tiger_cpu_inputs_tb;
    reg clk=0,rst=1,vb=0,osd=0;
    reg [2:0] mode=0;
    reg hold1=0,hold2=0;
    reg [1:0] rate1=0,rate2=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1,saturn1=0,saturn2=0;
    reg [15:0] usb1=0,usb2=0;
    reg service_n=1;
    reg [8:0] pad1=0,pad2=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin,game_start,game_coin;
    wire [9:0] game1,game2;
    wire menu;
    integer checks=0;
    reg [7:0] read_value;
    always #5 clk=~clk;

    jtframe_serial_arcade #(.BUTTONS(`JTFRAME_BUTTONS)) serial(
        .clk_50(clk),.clk_sys(clk),.rst(rst),.vblank(vb),.osd_active(osd),
        .repoll_off(1'b0),.mode(mode),.usb1(usb1),.usb2(usb2),.user_in(7'h7f),
        .info_clk(clk),.autofire_enable(hold1),.autofire_enable2(hold2),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),
        .autofire_rate1(rate1),.autofire_rate2(rate2),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    jtframe_joysticks inputs(
        .rst(rst),.clk(clk),.vs(vb),.locked(1'b0),.rot(1'b0),.rot_ccw(1'b0),.joy1_pos(2'd0),
        .board_coin(coin),.board_start(start),.key_coin(4'd0),.key_start(4'd0),
        .joy_coin(4'd0),.joy_start(4'd0),.key_service(1'b0),.key_tilt(1'b0),.key_reset(1'b0),
        .ana1(16'd0),.ana2(16'd0),.board_joy1(joy1),.board_joy2(joy2),
        .board_joy3(16'd0),.board_joy4(16'd0),.key_joy1(10'd0),.key_joy2(10'd0),
        .key_joy3(10'd0),.key_joy4(10'd0),.joy_test(1'b0),.key_test(1'b0),
        .mouse_but_1p(3'd0),.mouse_but_2p(3'd0),.game_joy1(game1),.game_joy2(game2),
        .game_coin(game_coin),.game_start(game_start));
    jtbtiger_main main(
        .rst(rst),.clk(clk),.cen6(1'b1),.cen3(1'b1),
        .V(9'd0),.LHBL(1'b1),.LVBL(1'b1),.H1(1'b0),
        .char_dout(8'hff),.char_busy(1'b0),.scr_dout(8'hff),.scr_busy(1'b0),
        .joystick1(game1[5:0]),.joystick2(game2[5:0]),
        .cab_1p(game_start[1:0]),.coin(game_coin[1:0]),
        .obj_AB(9'd0),.bus_req(1'b0),.blcnten(1'b0),
        .rom_data(8'hff),.rom_ok(1'b1),.mcu_dout(8'hff),
        .service(service_n),.dip_pause(1'b1),.dipsw_a(8'ha5),.dipsw_b(8'h5a));

    task settle; repeat(24) @(negedge clk); endtask
    task frame; begin vb=1;settle;vb=0;settle;end endtask
    task change_mode(input [2:0] value);
        begin mode=value;repeat(7600) @(negedge clk);settle;end
    endtask
    task release_all;
        begin p1=0;p2=0;usb1=0;usb2=0;pad1=0;pad2=0;settle;end
    endtask
    task read_cpu(input [2:0] port);
        begin
            @(negedge clk);main.u_cpu.test_address={13'd0,port};
            repeat(3) @(negedge clk);
            read_value=main.u_cpu.din;
            if(main.cpu_din!==read_value || !main.in_cs || main.rom_cs || main.iorq_n!==0 || main.mreq_n!==1)
                $fatal(1,"CPU cabinet read did not use the real input decode");
            checks=checks+1;
        end
    endtask
    task expect_cpu(input [2:0] port,input [7:0] expected);
        begin
            read_cpu(port);
            if(read_value!==expected)
                $fatal(1,"Black Tiger CPU port %d expected %h got %h",port,expected,read_value);
        end
    endtask
    task expect_game(input [5:0] asserted1,asserted2,input [1:0] starts,coins);
        begin
            expect_cpu(1,~{2'b0,asserted1});
            expect_cpu(2,~{2'b0,asserted2});
            expect_cpu(0,~{coins,4'b0,starts});
        end
    endtask
    task cadence(input [1:0] r1,r2,input integer expected_rises1,expected_rises2);
        integer n,ones1,ones2,rises1,rises2;
        reg previous1,previous2,current1,current2;
        begin
            release_all;hold1=1;hold2=1;rate1=r1;rate2=r2;settle;
            p1=32'h0a;p2=32'h06;settle;repeat(12)frame;
            read_cpu(1);previous1=!read_value[4];read_cpu(2);previous2=!read_value[4];
            ones1=0;ones2=0;rises1=0;rises2=0;
            for(n=0;n<24;n=n+1)begin
                frame;
                read_cpu(1);current1=!read_value[4];
                if((read_value|8'h10)!==8'hdf)$fatal(1,"P1 AF altered Jump/another CPU input");
                read_cpu(2);current2=!read_value[4];
                if((read_value|8'h10)!==8'hdf)$fatal(1,"P2 AF altered Jump/another CPU input");
                ones1=ones1+current1;ones2=ones2+current2;
                if(current1 && !previous1)rises1=rises1+1;
                if(current2 && !previous2)rises2=rises2+1;
                previous1=current1;previous2=current2;
                expect_cpu(0,8'hff);
            end
            if(ones1!=12 || ones2!=12 || rises1!=expected_rises1 || rises2!=expected_rises2)
                $fatal(1,"BTN4/BTN3 independent CPU cadence rates %d/%d: ones %d/%d rises %d/%d",r1,r2,ones1,ones2,rises1,rises2);
        end
    endtask
    task triple_start(input integer player);
        integer n;
        begin
            for(n=0;n<3;n=n+1)begin
                if(player==1)pad1[7]=1;else pad2[7]=1;
                repeat(3)frame;expect_cpu(0,8'hff);
                if(menu)$fatal(1,"SNAC programming leaked OSD");
                if(player==1)pad1[7]=0;else pad2[7]=0;
                repeat(3)frame;expect_cpu(0,8'hff);
            end
        end
    endtask

    integer a,b,player,button,n,m,ones1,ones2;
    reg [5:0] mask1,mask2;
    reg dual;
    initial begin
        if(`JTFRAME_BUTTONS!=2)$fatal(1,"Wrong real Black Tiger action count");
`ifndef JOIN_JOYSTICKS
        $fatal(1,"The historical JOIN_JOYSTICKS declaration must remain in real macros");
`endif
`ifndef JTFRAME_CLK24
        $fatal(1,"The original 24 MHz MCU clock declaration must remain in real macros");
`endif
        // JOIN_JOYSTICKS has no consumer in this pinned framework. Exercise
        // the actual separate joystick ports; do not invent an input merge.
        force serial.u_llapi.buttons1_sync=p1;
        force serial.u_llapi.buttons2_sync=p2;
        force serial.u_llapi.valid1_sync=present1;
        force serial.u_llapi.valid2_sync=present2;
        force serial.u_llapi.saturn1_sync=saturn1;
        force serial.u_llapi.saturn2_sync=saturn2;
        force serial.llapi_type_changed=2'd0;
        force serial.port1=pad1;force serial.port2=pad2;
        force serial.snac_af=2'b0;force serial.db_af=2'b0;
        settle;rst=0;change_mode(0);
        // The original two actions and spare trigger isolation, on both sockets.
        for(a=0;a<16;a=a+1)for(b=0;b<16;b=b+1)begin
            p1=a;p2=b;settle;expect_game({a[1:0],4'd0},{b[1:0],4'd0},0,0);
        end
        release_all;
        for(b=0;b<4;b=b+1)begin
            p1=32'b1<<(24+b);p2=32'b1<<(24+(3-b));settle;
            expect_game(6'b1<<b,6'b1<<(3-b),0,0);
        end
        release_all;
        // Preserve the historical cross-socket Start1/Start2 conventions.
        p1=32'h20;settle;expect_game(0,0,1,0);
        p1=32'h40;settle;expect_game(0,0,2,0);
        p1=0;p2=32'h20;settle;expect_game(0,0,1,0);
        p2=32'h40;settle;expect_game(0,0,2,0);
        p1=32'h10;p2=32'h10;settle;expect_game(0,0,0,3);
        release_all;saturn1=1;saturn2=1;
        p1=32'h20;p2=32'h20;settle;expect_game(0,0,3,0);
        p1=32'h40;p2=32'h40;settle;expect_game(0,0,0,3);
        release_all;saturn1=0;saturn2=0;
        // Black Tiger I/O ports reverse the Commando DIP ordering.
        expect_cpu(3,8'h5a);expect_cpu(4,8'ha5);expect_cpu(5,8'hff);
        service_n=0;settle;expect_cpu(0,8'hdf);service_n=1;settle;expect_cpu(0,8'hff);
        cadence(0,1,4,2);cadence(2,0,6,4);cadence(1,2,2,6);
        release_all;p1=3;p2=3;settle;
        repeat(12)begin frame;expect_game(6'h30,6'h30,0,0);end
        release_all;expect_game(0,0,0,0);
        p1=3;p2=3;osd=1;settle;expect_game(0,0,0,0);osd=0;release_all;
        // USB stays manual with saved Hold, including mixed LLAPI/USB allocation.
        present1=0;present2=0;usb1=16'h10;usb2=16'h20;settle;
        repeat(12)begin frame;expect_game(6'h10,6'h20,0,0);end
        present1=1;p1=1;usb1=16'h20;settle;expect_game(6'h10,6'h20,0,0);
        present1=0;present2=1;p1=0;p2=1;usb1=16'h20;settle;expect_game(6'h20,6'h10,0,0);
        release_all;present1=1;present2=1;
        // The canonical two-action helper reaches both real CPU input ports.
        for(m=1;m<=6;m=m+1)begin
            change_mode(0);change_mode(m);dual=(m==3 || m==4 || m==6);
            for(button=4;button<=5;button=button+1)begin
                release_all;pad1=9'b1<<button;if(dual)pad2=9'b1<<button;settle;
                mask1=6'b1<<button;mask2=dual?mask1:0;
                repeat(8)begin frame;expect_game(mask1,mask2,0,0);end
                triple_start(1);if(dual)triple_start(2);
                ones1=0;ones2=0;
                for(n=0;n<12;n=n+1)begin
                    frame;read_cpu(1);
                    if((read_value|{2'b0,mask1})!==8'hff)$fatal(1,"SNAC changed another P1 CPU action");
                    if(!read_value[button])ones1=ones1+1;
                    read_cpu(2);
                    if((read_value|{2'b0,mask2})!==8'hff)$fatal(1,"SNAC changed another P2 CPU action");
                    if(!read_value[button])ones2=ones2+1;
                    expect_cpu(0,8'hff);
                end
                if(ones1!=6 || ones2!=(dual?6:0))$fatal(1,"SNAC cadence missing at CPU mode %d action %d",m,button);
                triple_start(1);if(dual)triple_start(2);
                repeat(8)begin frame;expect_game(mask1,mask2,0,0);end
                release_all;expect_game(0,0,0,0);
            end
        end
        $display("PASS Black Tiger: %0d real I/O CPU input reads, Attack/Jump/manual/release, raw BTN4 plus BTN3 alias cadence, historical Start/Coin/Saturn, USB mixed fallback and six-mode SNAC action programming",checks);
        $finish;
    end
endmodule

// This fixture requests cabinet reads. The real jtbtiger_main decode,
// cabinet_input and combinational cpu_din are compiled unchanged; no Z80 ROM is emulated.
module jtframe_z80(
    input rst_n,clk,cen,wait_n,int_n,nmi_n,busrq_n,
    output m1_n,mreq_n,iorq_n,rd_n,wr_n,rfsh_n,halt_n,busak_n,
    output [15:0] A,input [7:0] din,output [7:0] dout
);
    reg [15:0] test_address=16'h0000;
    assign A=test_address;
    assign m1_n=1;assign mreq_n=1;assign iorq_n=0;assign rd_n=0;assign wr_n=1;
    assign rfsh_n=1;assign halt_n=1;assign busak_n=1;assign dout=0;
endmodule
