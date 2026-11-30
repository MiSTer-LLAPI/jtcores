// SPDX-License-Identifier: GPL-3.0-or-later
// Independent digital controller models drive only USER pins. No reader state
// is forced. This verifies logical wiring, not adapters, electrical timing or pads.
module snac_wires_tb;
    reg clk=0,rst=1,vb=0;
    reg [2:0] mode=0,actions1=0,actions2=0;
    reg start1=0,start2=0,hold1=0,hold2=0;
    reg [6:0] pins=7'h7f;
    wire [6:0] outpins;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire menu;
    always #5 clk=~clk;
    jtframe_serial_arcade #(.BUTTONS(`JTFRAME_BUTTONS)) dut(
        .clk_50(clk),.clk_sys(clk),.rst(rst),.vblank(vb),.osd_active(1'b0),
        .repoll_off(1'b0),.mode(mode),.usb1(16'd0),.usb2(16'd0),.user_in(pins),
        .user_out(outpins),.info_clk(clk),.autofire_enable(hold1),.autofire_enable2(hold2),
        .autofire_toggle(1'b0),.autofire_toggle2(1'b0),.autofire_rate1(2'd1),
        .autofire_rate2(2'd2),.loss_resume(1'b0),
        .joy1(joy1),.joy2(joy2),.start(start),.coin(coin),.osd_request(menu));
    defparam dut.u_snac.TICK_CYCLES=5,dut.u_snac.SCAN_TICKS=42;

    // SNES order B,Y,Select,Start,Up,Down,Left,Right,A,X,L,R,1,1,1,1.
    // NES order A,B,Select,Start,Up,Down,Left,Right; there is no third action.
    function [15:0] shift_register(input [2:0] actions,input st,input snes);
        reg [15:0] value;
        begin
            value=16'hffff;value[0]=!actions[0];value[3]=!st;
            if(snes)begin value[8]=!actions[1];value[1]=!actions[2];end
            else value[1]=!actions[1];
            shift_register=value;
        end
    endfunction
    reg [15:0] bits1=16'hffff,bits2=16'hffff;
    reg [6:0] prev=7'h7f;
    // SNES changes serial bits on falling clock edges, NES on rising edges.
    always @(negedge clk)begin
        prev<=outpins;
        if(outpins[0])begin
            bits1<=shift_register(actions1,start1,mode==4);
            bits2<=shift_register(actions2,start2,mode==4);
        end else begin
            if((mode==4 && prev[1] && !outpins[1]) || (mode==6 && !prev[1] && outpins[1]))
                bits1<={1'b1,bits1[15:1]};
            if((mode==4 && prev[3] && !outpins[3]) || (mode==6 && !prev[3] && outpins[3]))
                bits2<={1'b1,bits2[15:1]};
        end
    end
    // Villena splitter data referenced only to its external LOAD and CLK.
    reg [4:0] db_index=0;
    always @(posedge outpins[1])begin
        if(!outpins[0])db_index<=2;
        else db_index<=db_index+1'b1;
    end
    reg [3:0] nibble;
    reg [5:0] db9;
    always @* begin
        pins=7'h7f;nibble=4'hf;db9=6'h3f;
        case(mode)
            1:begin // Saturn TH/TR selects ID, directions, main or extra keys.
                case({outpins[4],outpins[6]})
                    2'b10:nibble={!start1,!actions1[2],!actions1[1],!actions1[0]};
                    2'b11:nibble=4'b1100;
                    default:nibble=4'hf;
                endcase
                {pins[3],pins[5],pins[0],pins[1]}=nibble;
            end
            2:begin // MD3 high: C,B,R,L,D,U; low: Start,A,0,0,D,U.
                db9=outpins[4] ? {!actions1[2],!actions1[0],4'hf} :
                                     {!start1,!actions1[1],4'b0011};
                {pins[6],pins[2],pins[3],pins[5],pins[0],pins[1]}=db9;
            end
            3:case(db_index)
                5:pins[5]=!actions1[0];4:pins[5]=!actions1[1];3:pins[5]=!actions1[2];
                17:pins[5]=!start1;21:pins[5]=!start2;
                25:pins[5]=!actions2[0];24:pins[5]=!actions2[1];23:pins[5]=!actions2[2];
                default:pins[5]=1;
            endcase
            4,6:begin pins[5]=bits1[0];pins[6]=bits2[0];end
            5:begin // PCE two-button: Start,Select,II,I; no third game action.
                nibble=outpins[2] ? 4'hf : {!start1,1'b1,!actions1[1],!actions1[0]};
                {pins[3],pins[5],pins[0],pins[1]}=nibble;
            end
        endcase
    end
    task one_frame;
        begin
            repeat(mode==5 ? 9000 : 650)@(negedge clk);
            vb=1;repeat(5)@(negedge clk);vb=0;repeat(5)@(negedge clk);
        end
    endtask
    integer m,n,player,button,count1,count2,action_count,cases=0;
    task gesture;
        integer j;
        begin
            for(j=0;j<3;j=j+1)begin
                if(player==1)start1=1;else start2=1;
                repeat(3)one_frame;
                if(start!==0 || menu!==0 || coin!==0)
                    $fatal(1,"Button-first programming leaked Start/OSD/Coin mode %d P%d action %d",mode,player,button);
                start1=0;start2=0;repeat(3)one_frame;
            end
        end
    endtask
    task sample(input integer expected1,expected2);
        integer j;
        reg [15:0] allowed;
        begin
            allowed=16'b1<<(button+4);
            count1=0;count2=0;
            for(j=0;j<8;j=j+1)begin
                one_frame;count1=count1+joy1[button+4];count2=count2+joy2[button+4];
                if((joy1 & ~allowed) || (joy2 & ~allowed) || start || coin || menu)
                    $fatal(1,"Physical model changed an unrelated control mode %d action %d",mode,button);
            end
            if(count1!==expected1 || count2!==expected2)
                $fatal(1,"Mode %d P%d action %d expected %d/%d got %d/%d",mode,player,button,expected1,expected2,count1,count2);
        end
    endtask
    initial begin
        repeat(10)@(negedge clk);rst=0;
        for(m=1;m<=6;m=m+1)begin
            mode=m;repeat(16000)@(negedge clk);
            // Saved Hold and distinct Slow/Fast rates must not alias the third
            // manual action, nor change the per-action SNAC four-frame cadence.
            hold1=1;hold2=1;
            action_count=(m==5 || m==6)?2:3;
            for(button=0;button<action_count;button=button+1)begin
                player=1;actions1=3'b1<<button;repeat(2)one_frame;sample(8,0);
                gesture;sample(4,0);
                if(m==3 || m==4 || m==6)begin
                    player=2;actions2=3'b1<<button;repeat(2)one_frame;sample(4,8);
                    gesture;sample(4,4);
                    actions2=0;one_frame;sample(4,0);player=1;
                end
                gesture;sample(8,0);actions1=0;one_frame;sample(0,0);
                cases=cases+1;
                $display("USER pins verified mode %0d action %0d",m,button+1);
            end
            if(m==5 || m==6)begin
                actions1=3'b100;actions2=3'b100;repeat(2)one_frame;
                repeat(8)begin
                    one_frame;
                    if(joy1 || joy2)$fatal(1,"Two-button PCE/NES model invented Super Weapon");
                end
                actions1=0;actions2=0;one_frame;
            end
        end
        $display("PASS end-to-end digital USER-pin simulations: %0d mode/action cases, Saturn/MD3/DB15/SNES three actions, PCE/NES two actions with third explicitly absent; saved Hold, Start x3 on/off and independent available P2",cases);
        $finish;
    end
endmodule
