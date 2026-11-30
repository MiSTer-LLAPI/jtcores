// SPDX-License-Identifier: GPL-3.0-or-later
// Synchronized LLAPI/SNAC -> real JTFRAME merge/rotation/DURL -> unchanged
// Ajax cabinet decoder/register and CPU read mux. Only jtkcpu is a deterministic
// read requester. This fixture executes no ROM and is not a hardware test.
module ajax_cpu_inputs_tb;
    reg clk=0,rst=1,vb=0,osd=0;
    reg [2:0] mode=0;
    reg hold1=0,hold2=0,rot=0,rot_ccw=0,key_service=0;
    reg [1:0] rate1=0,rate2=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1,saturn1=0,saturn2=0;
    reg [15:0] usb1=0,usb2=0;
    reg [8:0] pad1=0,pad2=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin,game_start,game_coin;
    wire [9:0] game1,game2;
    wire menu,game_service;
    integer checks=0,negative_checks=0,orientation_checks=0;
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
        .rst(rst),.clk(clk),.vs(vb),.locked(1'b0),.rot(rot),.rot_ccw(rot_ccw),.joy1_pos(2'd0),
        .board_coin(coin),.board_start(start),.key_coin(4'd0),.key_start(4'd0),
        .joy_coin(4'd0),.joy_start(4'd0),.key_service(key_service),.key_tilt(1'b0),.key_reset(1'b0),
        .ana1(16'd0),.ana2(16'd0),.board_joy1(joy1),.board_joy2(joy2),
        .board_joy3(16'd0),.board_joy4(16'd0),.key_joy1(10'd0),.key_joy2(10'd0),
        .key_joy3(10'd0),.key_joy4(10'd0),.joy_test(1'b0),.key_test(1'b0),
        .mouse_but_1p(3'd0),.mouse_but_2p(3'd0),.game_joy1(game1),.game_joy2(game2),
        .game_coin(game_coin),.game_start(game_start),.game_service(game_service));
    jtajax_main main(
        .rst(rst),.clk(clk),.cen_ref(1'b1),.cen12(1'b1),
        .rom_data(8'h36),.rom_ok(1'b1),.ram_dout(8'hb6),.com_dout(8'hc7),
        .cab_1p(game_start[1:0]),.coin(game_coin[1:0]),.joystick1(game1[6:0]),
        .service(game_service),.rst8(1'b0),.irq_n(1'b1),
        .objsys_dout(8'hd8),.pal_dout(8'he9),.dip_pause(1'b1),
        .dipsw(20'hd5aa5),.debug_bus(8'd0));

    task settle; repeat(24) @(negedge clk); endtask
    task frame; begin vb=1;settle;vb=0;settle;end endtask
    task change_mode(input [2:0] value);
        begin mode=value;repeat(7600) @(negedge clk);settle;end
    endtask
    task release_all;
        begin p1=0;p2=0;usb1=0;usb2=0;pad1=0;pad2=0;settle;end
    endtask
    task read_cpu(input [15:0] address,input bit expect_cabinet);
        begin
            @(negedge clk);main.u_cpu.test_address={8'd0,address};
            // Cabinet data is registered in the real main module.
            repeat(4) @(negedge clk);
            read_value=main.u_cpu.din;
            if(main.cab_cs!==expect_cabinet || main.cpu_we!==0 || main.dtack!==1)
                $fatal(1,"Ajax CPU read did not use the unchanged decode at %h",address);
            if(expect_cabinet && (main.rom_cs || main.ram_cs || main.pal_cs || main.com_cs || main.objsys_cs))
                $fatal(1,"Cabinet address selected another device");
            checks=checks+1;
        end
    endtask
    task expect_cpu(input [15:0] address,input [7:0] expected);
        begin
            read_cpu(address,1'b1);
            if(read_value!==expected)
                $fatal(1,"Ajax CPU address %h expected %h got %h",address,expected,read_value);
        end
    endtask
    // Cabinet ABI: idle 1f, Coin1/2 bits0/1, Service2, Start1/2 bits3/4.
    // Joystick ABI: idle 7f, Machine Gun4, Missile5, Super Weapon6.
    task expect_cab(input [1:0] starts,coins,input bit service_pressed);
        reg [7:0] expected;
        begin
            expected=8'h1f;
            if(coins[0])expected=expected&8'hfe;
            if(coins[1])expected=expected&8'hfd;
            if(service_pressed)expected=expected&8'hfb;
            if(starts[0])expected=expected&8'hf7;
            if(starts[1])expected=expected&8'hef;
            expect_cpu(16'h0180,expected);
        end
    endtask
    task expect_actions(input [6:0] asserted);
        expect_cpu(16'h0181,8'h7f & ~{1'b0,asserted});
    endtask
    // Independent direction masks for raw Right/Left/Down/Up in the game ABI.
    // Tables state the intended DURL and two rotation results, not the RTL mux.
    function [7:0] direction_mask(input integer orientation,direction);
        begin
            case(orientation*4+direction)
                0:direction_mask=8'h02; 1:direction_mask=8'h01;
                2:direction_mask=8'h08; 3:direction_mask=8'h04;
                4:direction_mask=8'h08; 5:direction_mask=8'h04;
                6:direction_mask=8'h01; 7:direction_mask=8'h02;
                8:direction_mask=8'h04; 9:direction_mask=8'h08;
                10:direction_mask=8'h02;11:direction_mask=8'h01;
                default:direction_mask=8'hxx;
            endcase
        end
    endfunction
    task negative_read(input [15:0] address,input [7:0] expected);
        begin
            read_cpu(address,1'b0);
            if(read_value!==expected)$fatal(1,"Non-cabinet read %h expected %h got %h",address,expected,read_value);
            negative_checks=negative_checks+1;
        end
    endtask
    task cadence(input [1:0] r1,r2,input integer expected_rises1,expected_rises2);
        integer n,ones1,ones2,rises1,rises2;
        reg previous1,previous2,current1,current2;
        begin
            release_all;hold1=1;hold2=1;rate1=r1;rate2=r2;settle;
            // BTN2/3 stay manual; only spare BTN4 requests Machine Gun.
            p1=32'h0e;p2=32'h0e;settle;repeat(12)frame;
            read_cpu(16'h0181,1);previous1=!read_value[4];previous2=joy2[4];
            ones1=0;ones2=0;rises1=0;rises2=0;
            for(n=0;n<24;n=n+1)begin
                frame;read_cpu(16'h0181,1);
                current1=!read_value[4];current2=joy2[4];
                if((read_value|8'h10)!==8'h1f || joy2[6:5]!==2'b11)
                    $fatal(1,"Machine Gun autofire altered manual Missile/Super Weapon or directions");
                ones1=ones1+current1;ones2=ones2+current2;
                if(current1 && !previous1)rises1=rises1+1;
                if(current2 && !previous2)rises2=rises2+1;
                previous1=current1;previous2=current2;
                expect_cab(0,0,0);
            end
            if(ones1!=12 || ones2!=12 || rises1!=expected_rises1 || rises2!=expected_rises2)
                $fatal(1,"Ajax BTN4 cadence rates %d/%d: ones %d/%d rises %d/%d",r1,r2,ones1,ones2,rises1,rises2);
        end
    endtask
    task triple_start(input integer player);
        integer n;
        begin
            for(n=0;n<3;n=n+1)begin
                if(player==1)pad1[7]=1;else pad2[7]=1;
                repeat(3)frame;expect_cab(0,0,0);
                if(menu)$fatal(1,"Button-first SNAC programming opened OSD");
                if(player==1)pad1[7]=0;else pad2[7]=0;
                repeat(3)frame;expect_cab(0,0,0);
            end
        end
    endtask

    integer a,b,button,n,m,orientation,ones1,ones2;
    reg dual;
    reg [6:0] action_mask;
    initial begin
        if(`JTFRAME_BUTTONS!=3)$fatal(1,"Ajax requires three game actions");
`ifdef JOIN_JOYSTICKS
        $fatal(1,"Ajax must preserve the original single game joystick input");
`endif
`ifndef JTFRAME_JOY_DURL
        $fatal(1,"Ajax requires its original DURL ordering");
`endif
`ifdef JTFRAME_CLK24
        $fatal(1,"Do not inherit Bionic's CLK24 macro into Ajax");
`endif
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
        // All three manual bits plus spare BTN4, independently on both sockets.
        // The unchanged game consumes joystick1 only; P2 must not leak into it.
        for(a=0;a<16;a=a+1)for(b=0;b<16;b=b+1)begin
            p1=a;p2=b;settle;expect_actions({a[2:0],4'd0});
            if(joy2[6:4]!==b[2:0])$fatal(1,"P2 wrapper lost a manual action");
        end
        release_all;
        for(orientation=0;orientation<3;orientation=orientation+1)begin
            rot=(orientation!=0);rot_ccw=(orientation==2);
            for(b=0;b<4;b=b+1)begin
                p1=32'b1<<(24+b);p2=32'b1<<(24+(3-b));settle;
                expect_cpu(16'h0181,8'h7f & ~direction_mask(orientation,b));
                orientation_checks=orientation_checks+1;
            end
        end
        rot=0;rot_ccw=0;release_all;
        p1=32'h20;settle;expect_cab(1,0,0);
        p1=32'h40;settle;expect_cab(2,0,0);
        p1=0;p2=32'h20;settle;expect_cab(1,0,0);
        p2=32'h40;settle;expect_cab(2,0,0);
        p1=32'h10;p2=0;settle;expect_cab(0,1,0);
        p1=0;p2=32'h10;settle;expect_cab(0,2,0);
        p1=32'h10;p2=32'h10;settle;expect_cab(0,3,0);
        release_all;saturn1=1;saturn2=1;
        p1=32'h20;p2=32'h20;settle;expect_cab(3,0,0);
        p1=32'h40;p2=32'h40;settle;expect_cab(0,3,0);
        release_all;saturn1=0;saturn2=0;
        key_service=1;settle;expect_cab(0,0,1);key_service=0;settle;expect_cab(0,0,0);
        expect_cpu(16'h0182,8'ha5);expect_cpu(16'h0183,8'h5a);
        for(a='h01c0;a<='h01ff;a=a+1)expect_cpu(a,8'hfd);
        p1=1;p2=7;settle;
        // Bits2..5 are not decoded inside the lower cabinet bank.
        expect_cpu(16'h0184,8'h1f);expect_cpu(16'h01bd,8'h6f);
        expect_cpu(16'h01be,8'ha5);expect_cpu(16'h01bf,8'h5a);
        // The original Jotego implementation leaves 0100 unused: no P2 joystick
        // register is invented here. Other wrong addresses select their real mux.
        negative_read(16'h0100,8'hff);negative_read(16'h017f,8'hff);
        negative_read(16'h0200,8'hff);negative_read(16'h8180,8'h36);
        negative_read(16'h4181,8'hb6);negative_read(16'h2181,8'hc7);
        negative_read(16'h1181,8'he9);negative_read(16'h0981,8'hd8);
        release_all;
        cadence(0,1,4,2);cadence(2,0,6,4);cadence(1,2,2,6);
        release_all;p1=4;p2=8;settle;
        // P2 automatic Machine Gun is real at the wrapper, but has no second
        // game joystick register in this preserved Ajax source.
        repeat(24)begin frame;expect_actions(7'h40);expect_cab(0,0,0);end
        release_all;p1=7;p2=7;settle;
        repeat(12)begin frame;expect_actions(7'h70);end
        osd=1;settle;expect_actions(0);expect_cab(0,0,0);osd=0;release_all;
        // Manual USB remains independent of saved Hold and mixed LLAPI allocation.
        present1=0;present2=0;usb1=16'h70;usb2=16'h40;settle;
        repeat(12)begin frame;expect_actions(7'h70);end
        present1=1;p1=1;usb1=16'h40;settle;expect_actions(7'h10);
        present1=0;present2=1;p1=0;p2=1;usb1=16'h60;settle;expect_actions(7'h60);
        release_all;present1=1;present2=1;
        // Generic normalized SNAC helper coverage for all three actions/modes.
        // The pin-model test separately limits PCE/NES to their two real buttons.
        for(m=1;m<=6;m=m+1)begin
            change_mode(0);change_mode(m);dual=(m==3 || m==4 || m==6);
            for(button=4;button<=6;button=button+1)begin
                release_all;pad1=9'b1<<button;if(dual)pad2=9'b1<<button;settle;
                action_mask=7'b1<<button;
                repeat(8)begin frame;expect_actions(action_mask);end
                triple_start(1);if(dual)triple_start(2);
                ones1=0;ones2=0;
                for(n=0;n<12;n=n+1)begin
                    frame;read_cpu(16'h0181,1);
                    if((read_value|{1'b0,action_mask})!==8'h7f)
                        $fatal(1,"SNAC turbo changed another Ajax CPU control bit");
                    if(!read_value[button])ones1=ones1+1;
                    if(joy2[button])ones2=ones2+1;
                    expect_cab(0,0,0);
                end
                if(ones1!=6 || ones2!=(dual?6:0))
                    $fatal(1,"SNAC cadence missing at CPU/wrapper mode %d action %d",m,button);
                triple_start(1);if(dual)triple_start(2);
                repeat(8)begin frame;expect_actions(action_mask);end
                release_all;expect_actions(0);
            end
            if(dual)begin pad2[7]=1;settle;expect_cab(2,0,0);pad2=9'h100;settle;expect_cab(0,2,0);end
            release_all;
        end
        $display("PASS Ajax: %0d actual cabinet CPU reads, %0d negative decode reads including original 0100 gap, %0d DURL/rotation cases; three actions, BTN3 manual/BTN4 cadence, single game joystick with P2 Start/Coin, USB mixed fallback and six-mode normalized SNAC programming",checks,negative_checks,orientation_checks);
        $finish;
    end
endmodule

// Deterministic reader only. Decoder, cabinet register and CPU mux are production
// jtajax_main; no test double is provided for any other game/input module.
module jtkcpu(
    input rst,clk,cen2,halt,dtack,nmi_n,irq_n,firq_n,
    output cen_out,output [15:0] pcbad,output buserror,
    input [7:0] din,output [7:0] dout,output [23:0] addr,output we
);
    reg [23:0] test_address=24'h000180;
    assign addr=test_address;
    assign dout=8'd0;assign we=1'b0;
    assign pcbad=16'd0;assign buserror=1'b0;
    assign cen_out=cen2 && !rst;
endmodule
