// SPDX-License-Identifier: GPL-3.0-or-later
// Synchronized LLAPI/SNAC -> real JTFRAME joystick path -> unchanged GAME=0
// Bionic Commando decoder, cabinet register, CPU mux, DTACK and DMA address mux.
// Only fx68k is a deterministic bus-reader double. No ROM or physical board runs.
module biocom_cpu_inputs_tb;
    reg clk=0,rst=1,vb=0,osd=0;
    reg [2:0] mode=0;
    reg hold1=0,hold2=0;
    reg [1:0] rate1=0,rate2=0;
    reg [31:0] p1=0,p2=0;
    reg present1=1,present2=1,saturn1=0,saturn2=0;
    reg [15:0] usb1=0,usb2=0;
    reg service_n=1;
    reg [8:0] pad1=0,pad2=0;
    reg mcu_dman=1,blcnten=0;
    reg [16:1] mcu_addr=0;
    wire [7:0] mcu_data;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin,game_start,game_coin;
    wire [9:0] game1,game2;
    wire menu;
    integer checks=0,dma_checks=0,negative_checks=0;
    reg [15:0] read_value;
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
    jtbiocom_main #(.GAME(0)) main(
        .rst(rst),.clk(clk),.V(9'd0),.LHBL(1'b1),.LVBL(1'b1),
        .char_dout(16'hffff),.char_busy(1'b0),
        .scr1_dout(8'hff),.scr2_dout(8'hff),.scr1_busy(1'b0),.scr2_busy(1'b0),
        .joystick1(game1[5:0]),.joystick2(game2[5:0]),
        .cab_1p(game_start[1:0]),.coin(game_coin[1:0]),
        .obj_AB(13'd0),.obj_br(1'b0),.blcnten(blcnten),
        .mcu_cen(1'b1),.mcu_brn(1'b1),.mcu_dout(8'hff),.mcu_din(mcu_data),
        .mcu_addr(mcu_addr),.mcu_wr(1'b0),.mcu_DMAn(mcu_dman),
        .rom_data(16'h36c9),.rom_ok(1'b1),.service(service_n),.dip_pause(1'b1),
        .dipsw_a(8'ha5),.dipsw_b(8'h5a));

    task settle; repeat(24) @(negedge clk); endtask
    task frame; begin vb=1;settle;vb=0;settle;end endtask
    task change_mode(input [2:0] value);
        begin mode=value;repeat(7600) @(negedge clk);settle;end
    endtask
    task release_all;
        begin p1=0;p2=0;usb1=0;usb2=0;pad1=0;pad2=0;settle;end
    endtask
    task read_cpu(input [23:0] address,input bit expect_io);
        integer waited;
        begin
            @(negedge clk);main.u_cpu.test_active=0;
            repeat(12) @(negedge clk);
            if(main.io_cs!==0 || main.DTACKn!==1)
                $fatal(1,"Inactive 68000 strobes retained an I/O select or acknowledgement");
            main.u_cpu.test_address=address;main.u_cpu.test_active=1;
            repeat(3) @(negedge clk);
            waited=0;
            while(main.DTACKn!==0 && waited<160) begin
                @(negedge clk);waited=waited+1;
            end
            if(main.DTACKn!==0)$fatal(1,"68000 read timed out at %h",address);
            read_value=main.u_cpu.iEdb;
            if(main.io_cs!==expect_io || main.ASn!==0 || main.RnW!==1 || !main.CPUbus)
                $fatal(1,"Read did not use the real GAME=0 68000 decode at %h",address);
            if(expect_io && (main.rom_cs || main.owram_cs || main.video_cs || main.col_cs))
                $fatal(1,"Cabinet read also selected a different device");
            if(!expect_io && !main.rom_cs)$fatal(1,"Negative I/O test did not reach ROM");
            checks=checks+1;
            main.u_cpu.test_active=0;
        end
    endtask
    task expect_cpu(input [23:0] address,input [15:0] expected);
        begin
            read_cpu(address,1'b1);
            if(read_value!==expected)
                $fatal(1,"Bionic 68000 address %h expected %h got %h",address,expected,read_value);
        end
    endtask

    // Independent active-low cabinet ABI, expressed as fixed bit masks:
    // P1 directions 0100..0800, Shoot 0080, Arm 0040; P2 0004..0020/0002/0001;
    // Start1/2 2000/1000 and Coin1/2 8000/4000. No service bit in GAME=0.
    function [15:0] cabinet_word(input [5:0] asserted1,asserted2,input [1:0] starts,coins);
        integer b;
        reg [15:0] word_value;
        begin
            word_value=16'hffff;
            for(b=0;b<4;b=b+1)begin
                if(asserted1[b])word_value=word_value & ~(16'h0100<<b);
                if(asserted2[b])word_value=word_value & ~(16'h0004<<b);
            end
            if(asserted1[4])word_value=word_value & 16'hff7f;
            if(asserted1[5])word_value=word_value & 16'hffbf;
            if(asserted2[4])word_value=word_value & 16'hfffd;
            if(asserted2[5])word_value=word_value & 16'hfffe;
            if(starts[0])word_value=word_value & 16'hdfff;
            if(starts[1])word_value=word_value & 16'hefff;
            if(coins[0])word_value=word_value & 16'h7fff;
            if(coins[1])word_value=word_value & 16'hbfff;
            cabinet_word=word_value;
        end
    endfunction
    task expect_game(input [5:0] asserted1,asserted2,input [1:0] starts,coins);
        expect_cpu(24'h0e4000,cabinet_word(asserted1,asserted2,starts,coins));
    endtask
    task cadence(input [1:0] r1,r2,input integer expected_rises1,expected_rises2);
        integer n,ones1,ones2,rises1,rises2;
        reg previous1,previous2,current1,current2;
        begin
            release_all;hold1=1;hold2=1;rate1=r1;rate2=r2;settle;
            p1=32'h0a;p2=32'h06;settle;repeat(12)frame;
            read_cpu(24'h0e4000,1);previous1=!read_value[7];previous2=!read_value[1];
            ones1=0;ones2=0;rises1=0;rises2=0;
            for(n=0;n<24;n=n+1)begin
                frame;read_cpu(24'h0e4000,1);
                current1=!read_value[7];current2=!read_value[1];
                if((read_value|16'h0082)!==16'hffbe)
                    $fatal(1,"Shoot autofire altered manual Arm, direction, Start or Coin at CPU");
                ones1=ones1+current1;ones2=ones2+current2;
                if(current1 && !previous1)rises1=rises1+1;
                if(current2 && !previous2)rises2=rises2+1;
                previous1=current1;previous2=current2;
            end
            if(ones1!=12 || ones2!=12 || rises1!=expected_rises1 || rises2!=expected_rises2)
                $fatal(1,"BTN4/BTN3 independent 68000 cadence rates %d/%d: ones %d/%d rises %d/%d",r1,r2,ones1,ones2,rises1,rises2);
        end
    endtask
    task triple_start(input integer player);
        integer n;
        begin
            for(n=0;n<3;n=n+1)begin
                if(player==1)pad1[7]=1;else pad2[7]=1;
                repeat(3)frame;read_cpu(24'h0e4000,1);
                if(read_value[15:12]!==4'hf || menu)$fatal(1,"SNAC programming leaked Start/Coin/OSD");
                if(player==1)pad1[7]=0;else pad2[7]=0;
                repeat(3)frame;read_cpu(24'h0e4000,1);
                if(read_value[15:12]!==4'hf)$fatal(1,"SNAC programming release leaked Start/Coin");
            end
        end
    endtask
    task mcu_read(input [16:1] word_address,input [15:0] expected);
        begin
            mcu_addr=word_address;settle;
            if(main.CPUbus || !main.io_cs || main.rom_cs || main.owram_cs || main.video_cs)
                $fatal(1,"MCU input read bypassed the real shared address decoder");
            if(main.cpu_din!==expected || mcu_data!==expected[7:0])
                $fatal(1,"MCU cabinet/DIP byte expected %h/%h got %h/%h",expected,expected[7:0],main.cpu_din,mcu_data);
            dma_checks=dma_checks+1;
        end
    endtask

    integer a,b,button,n,m,ones1,ones2,cpu_bit1,cpu_bit2;
    reg [5:0] mask1,mask2;
    reg [15:0] allowed;
    reg dual;
    initial begin
        if(`JTFRAME_BUTTONS!=2)$fatal(1,"Wrong Bionic action count");
`ifdef JOIN_JOYSTICKS
        $fatal(1,"Bionic must preserve its separate joystick ports without JOIN_JOYSTICKS");
`endif
`ifndef JTFRAME_CLK24
        $fatal(1,"The original Bionic JTFRAME_CLK24 declaration must remain");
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
        // Exhaust both manual action bits and both spare trigger bits per socket.
        for(a=0;a<16;a=a+1)for(b=0;b<16;b=b+1)begin
            p1=a;p2=b;settle;expect_game({a[1:0],4'd0},{b[1:0],4'd0},0,0);
        end
        release_all;
        for(b=0;b<4;b=b+1)begin
            p1=32'b1<<(24+b);p2=32'b1<<(24+(3-b));settle;
            expect_game(6'b1<<b,6'b1<<(3-b),0,0);
        end
        release_all;
        p1=32'h20;settle;expect_game(0,0,1,0);
        p1=32'h40;settle;expect_game(0,0,2,0);
        p1=0;p2=32'h20;settle;expect_game(0,0,1,0);
        p2=32'h40;settle;expect_game(0,0,2,0);
        p1=32'h10;p2=0;settle;expect_game(0,0,0,1);
        p1=0;p2=32'h10;settle;expect_game(0,0,0,2);
        p1=32'h10;p2=32'h10;settle;expect_game(0,0,0,3);
        release_all;saturn1=1;saturn2=1;
        p1=32'h20;p2=32'h20;settle;expect_game(0,0,3,0);
        p1=32'h40;p2=32'h40;settle;expect_game(0,0,0,3);
        release_all;saturn1=0;saturn2=0;
        expect_cpu(24'h0e4002,16'h5aa5);
        service_n=0;settle;expect_game(0,0,0,0);service_n=1;settle;
        // Same low address bits, wrong upper decode: must not expose controls.
        p1=3;p2=3;settle;read_cpu(24'h004000,0);
        if(read_value!==16'h36c9)$fatal(1,"Cabinet state leaked to the ROM read");
        negative_checks=negative_checks+1;
        main.u_cpu.test_address=24'h0e4000;main.u_cpu.test_active=0;settle;
        if(main.io_cs!==0 || main.cpu_din!==16'h36c9)$fatal(1,"Inactive AS selected cabinet inputs");
        negative_checks=negative_checks+1;
        // Verify the actual MCU address mux, including Aeff[1] DIP selection.
        p1=1;p2=2;settle;mcu_dman=0;
        mcu_read(16'h2000,16'hff7e);mcu_read(16'h2001,16'h5aa5);
        main.u_cpu.test_address=24'h004000;
        mcu_read(16'h2000,16'hff7e);
        mcu_dman=1;blcnten=1;mcu_read(16'h2001,16'h5aa5);
        blcnten=0;release_all;expect_game(0,0,0,0);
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
        // Six-mode SNAC per-action turbo must reach the real cabinet CPU word.
        for(m=1;m<=6;m=m+1)begin
            change_mode(0);change_mode(m);dual=(m==3 || m==4 || m==6);
            for(button=4;button<=5;button=button+1)begin
                release_all;pad1=9'b1<<button;if(dual)pad2=9'b1<<button;settle;
                mask1=6'b1<<button;mask2=dual?mask1:0;
                cpu_bit1=11-button;cpu_bit2=5-button;
                allowed=(16'h1<<cpu_bit1) | (dual?(16'h1<<cpu_bit2):16'h0);
                repeat(8)begin frame;expect_game(mask1,mask2,0,0);end
                triple_start(1);if(dual)triple_start(2);
                ones1=0;ones2=0;
                for(n=0;n<12;n=n+1)begin
                    frame;read_cpu(24'h0e4000,1);
                    if((read_value|allowed)!==16'hffff)$fatal(1,"SNAC changed another CPU cabinet bit");
                    if(!read_value[cpu_bit1])ones1=ones1+1;
                    if(!read_value[cpu_bit2])ones2=ones2+1;
                end
                if(ones1!=6 || ones2!=(dual?6:0))$fatal(1,"SNAC cadence missing at CPU mode %d action %d",m,button);
                triple_start(1);if(dual)triple_start(2);
                repeat(8)begin frame;expect_game(mask1,mask2,0,0);end
                release_all;expect_game(0,0,0,0);
            end
        end
        $display("PASS Bionic Commando: %0d actual 68000 bus reads, %0d MCU/DMA mux checks, %0d negative decode checks; Shoot/Arm, independent P1/P2, BTN4/B3 cadence, Start/Coin/Saturn, USB mixed fallback and six-mode SNAC programming",checks,dma_checks,negative_checks);
        $finish;
    end
endmodule

// Deterministic 68000 data-read requester. The game decoder, cabinet register,
// read mux, DTACK and DMA logic remain real. This is not CPU or ROM emulation.
module fx68k(
    input clk,extReset,pwrUp,enPhi1,enPhi2,HALTn,
    output [23:1] eab,input [15:0] iEdb,output [15:0] oEdb,
    output eRWn,LDSn,UDSn,ASn,input VPAn,output FC0,FC1,FC2,
    input BERRn,BRn,BGACKn,output BGn,input DTACKn,IPL0n,IPL1n,IPL2n,
    output oRESETn,oHALTEDn,VMAn,E
);
    reg [23:0] test_address=0;
    reg test_active=0;
    assign eab=test_address[23:1];
    assign oEdb=0;assign eRWn=1;
    assign ASn=~test_active;assign UDSn=~test_active;assign LDSn=~test_active;
    assign FC0=1;assign FC1=0;assign FC2=1;
    assign BGn=1;assign oRESETn=1;assign oHALTEDn=1;assign VMAn=1;assign E=0;
endmodule
