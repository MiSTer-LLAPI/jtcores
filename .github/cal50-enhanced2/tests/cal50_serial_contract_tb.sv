`timescale 1ns/1ps
// Integration regression against the real serial bridge, mapper and turbo RTL.
// Deliberate test boundary: pad samples are injected AFTER the reader CDC and
// LLAPI button/type/valid outputs are injected AFTER the protocol decoder.
// Pin readers and transport have separate legacy/common benches. This test
// makes no claim about physical controller timing, metastability or hardware.
module cal50_serial_contract_tb;
    reg clk=0;
    always #5 clk=~clk;
    wire clk_50=clk,clk_sys=clk,info_clk=clk;
    reg rst=1,vblank=0,osd_active=0,repoll_off=0;
    reg autofire_enable=0,autofire_toggle=0,autofire_enable2=0,autofire_toggle2=0;
    reg [1:0] autofire_rate1=0,autofire_rate2=0;
    reg loss_resume=0;
    wire loss_paused;
    wire [1:0] loss_players,loss_countdown;
    wire [19:0] controller_info;
    wire [7:0] link_diagnostics;
    wire [3:0] last_fault_reason;
    reg [2:0] mode=0;
    reg [6:0] user_in=7'h7f;
    wire [6:0] user_out;
    reg [15:0] usb1=0,usb2=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire db15_drive,osd_request;
    reg [8:0] sample1=0,sample2=0;
    reg [1:0] turn_right=0,snac_aux=0,db_aux=0;
    reg md_three=0;
    reg [31:0] raw1=0,raw2=0;
    reg [7:0] type1=27,type2=3;
    reg valid1=1,valid2=1;
    integer checks=0,highs,lows;
    jtframe_serial_arcade #(.BUTTONS(4)) dut(.*);

    task tick; begin @(posedge clk); #1; end endtask
    task settle; begin repeat(12) tick; end endtask
    task frame;
        begin vblank=1;settle;vblank=0;settle;end
    endtask
    task check(input bit ok,input string why);
        begin checks=checks+1;if(!ok)$fatal(1,"serial: %s mode=%0d pads=%h/%h right=%b joy=%h/%h start=%h osd=%b",why,mode,sample1,sample2,turn_right,joy1,joy2,start,osd_request);end
    endtask
    task choose(input [2:0] next_mode,input bit compact_md);
        begin
            sample1=0;sample2=0;turn_right=0;snac_aux=0;db_aux=0;
            raw1=0;raw2=0;osd_active=0;autofire_enable=0;autofire_enable2=0;
            md_three=compact_md;rst=1;mode=next_mode;settle;
            rst=0;repeat(7600)tick;repeat(3)frame;
            check(dut.stable,"real mode settling completed");
        end
    endtask
    task set_start(input integer player,input bit down);
        begin if(player==1)sample1[7]=down;else sample2[7]=down;settle;end
    endtask
    task program_taps(input integer player,input integer count);
        begin
            repeat(3)frame; // An action must be held BEFORE Start.
            repeat(count) begin
                set_start(player,1);
                check(!start[player-1],"programming Start must be consumed");
                repeat(3)begin frame;check(!start[player-1],"programming held Start suppressed");end
                set_start(player,0);
                check(!start[player-1],"programming release must not emit compact Start");
                repeat(3)begin frame;check(!start[player-1],"programming release remains suppressed");end
            end
        end
    endtask
    task steady(input integer player,input integer bit_index,input string why);
        begin repeat(8)begin frame;check(player==1?joy1[bit_index]:joy2[bit_index],why);end end
    endtask
    task pulsed(input integer player,input integer bit_index,input string why);
        begin
            highs=0;lows=0;
            repeat(12)begin
                frame;
                if(player==1?joy1[bit_index]:joy2[bit_index])highs=highs+1;else lows=lows+1;
            end
            check(highs>=2&&lows>=2,why);
        end
    endtask
    task compact_turn(input integer direction,input string why);
        begin
            check(joy1[1:0]===0,{why,": horizontal motion consumed"});
            check(joy1[7:6]===(direction==0?2'b01:2'b10),{why,": correct game rotary bit"});
            check(joy1[4],{why,": held Shoot remains manual"});
            check(!start[0],{why,": no Start while rotating"});
        end
    endtask

    initial begin
        force dut.pad_sys=sample1;
        force dut.pad2_sys=sample2;
        force dut.right_sys=turn_right;
        force dut.md_three_sys=md_three;
        force dut.snac_af_sys=snac_aux;
        force dut.db_af_sys=db_aux;
        force dut.u_llapi.buttons1=raw1;
        force dut.u_llapi.buttons2=raw2;
        force dut.u_llapi.type1=type1;
        force dut.u_llapi.type2=type2;
        force dut.u_llapi.valid1=valid1;
        force dut.u_llapi.valid2=valid2;
        force dut.llapi_type_changed=2'b00;

        // All four game actions remain manual by default, on both SNES ports.
        choose(4,0);sample1[6:4]=3'b111;sample2[4]=1;turn_right=2'b11;settle;
        repeat(8)begin
            frame;
            check(joy1[7:4]===4'b1111,"four manual game actions preserved");
            check(joy2[7:4]===4'b0101,"P2 manual Shoot/right independent");
        end

        choose(4,0);sample1[4]=1;sample2[4]=1;
        program_taps(1,3);
        pulsed(1,4,"P1 Shoot explicitly programmed");
        steady(2,4,"programming P1 does not affect P2");
        sample1[5]=1;settle;
        steady(1,5,"Grenade remains manual while Shoot is turbo");
        sample1[5]=0;sample1[4]=0;settle;
        check(joy1[7:4]===0,"release stops programmed Shoot");
        sample1[4]=1;settle;program_taps(1,3);
        steady(1,4,"repeating three Start taps disables Shoot turbo");

        // Grenade opt-in is its own action; it must never turn into Shoot.
        sample2[4]=0;sample2[5]=1;settle;program_taps(2,3);
        pulsed(2,5,"P2 Grenade explicitly programmed");
        repeat(8)begin frame;check(!joy2[4],"Grenade turbo never generates Shoot");check(joy1[4],"P1 remains manual during P2 Grenade turbo");end
        sample2[5]=0;settle;check(joy2[7:4]===0,"Grenade release");

        // Dedicated rotations: right is OUTSIDE pad[6:0], a crucial mask case.
        // Both directions must prevent an action+Start gesture from programming.
        for(integer serial_mode=1;serial_mode<=4;serial_mode=serial_mode+1)begin
            for(integer direction=0;direction<2;direction=direction+1)begin
                choose(serial_mode,0);sample1[4]=1;
                if(direction==0)turn_right[0]=1;else sample1[6]=1;
                repeat(3)frame;
                repeat(3)begin
                    set_start(1,1);
                    repeat(3)begin
                        frame;
                        if(!(serial_mode==3&&direction==1))begin
                            check(joy1[direction==0?6:7],"dedicated rotation remains available during Start");
                            check(joy1[4],"Shoot remains manual during dedicated rotary chord");
                            check(start[0],"noncompact rotary chord preserves physical Start");
                        end else check(osd_request,"original DB15 Start+C OSD chord preserved");
                    end
                    set_start(1,0);repeat(3)frame;
                    check(!start[0],"dedicated rotary chord has no residual Start");
                end
                turn_right=0;sample1[6]=0;settle;
                steady(1,4,"rotation must not program Shoot turbo");
            end
        end

        // MD3, PCE and NES compact modifiers: both orders and both directions.
        for(integer kind=0;kind<3;kind=kind+1)begin
            for(integer direction=0;direction<2;direction=direction+1)begin
                choose(kind==0?2:kind==1?5:6,kind==0);
                sample1[4]=1;sample1[direction]=1;repeat(3)frame;
                repeat(3)begin
                    set_start(1,1);repeat(3)begin frame;compact_turn(direction,"direction before Start");end
                    set_start(1,0);repeat(3)frame;check(!start[0],"direction-first release suppressed");
                end
                sample1[direction]=0;settle;steady(1,4,"compact direction-first cannot program Shoot");

                choose(kind==0?2:kind==1?5:6,kind==0);
                sample1[4]=1;repeat(3)frame;
                repeat(3)begin
                    // Reserve Start for Shoot first, then introduce direction.
                    set_start(1,1);frame;sample1[direction]=1;settle;
                    repeat(3)begin frame;compact_turn(direction,"Shoot then Start then direction");end
                    sample1[7]=0;settle;repeat(3)frame;
                    check(!start[0],"late direction cancels delayed Start");
                    sample1[direction]=0;repeat(3)frame;
                end
                steady(1,4,"late compact direction cannot program Shoot");

                choose(kind==0?2:kind==1?5:6,kind==0);
                sample1[4]=1;sample1[7]=1;sample1[direction]=1;settle;
                repeat(3)begin frame;compact_turn(direction,"simultaneous Shoot Start direction");end
                sample1=0;settle;repeat(3)frame;check(!start[0],"simultaneous rotary release suppressed");
            end

            choose(kind==0?2:kind==1?5:6,kind==0);
            set_start(1,1);repeat(3)begin frame;check(!start[0],"isolated compact Start withheld");end
            set_start(1,0);check(start[0],"isolated compact Start emitted at release");
            repeat(3)frame;check(!start[0],"isolated compact Start pulse ends");
            sample1[4]=1;program_taps(1,3);pulsed(1,4,"compact Shoot turbo with physical Start");
            sample1=0;settle;check(joy1[7:4]===0&&!start[0],"compact turbo release is not game Start");
        end

        choose(6,0);sample1[5]=1;sample2[4]=1;program_taps(2,3);
        pulsed(2,4,"NES P2 compact turbo independently programmed");
        steady(1,5,"NES P1 Grenade stays manual");
        sample1=0;sample2=0;settle;

        // Already-programmed Shoot becomes manual during Start+rotary and
        // resumes its cadence afterwards. Only compact pads consume Start.
        for(integer profile=0;profile<7;profile=profile+1)begin
            choose(profile==6?2:profile+1,profile==6);
            sample1[4]=1;program_taps(1,3);pulsed(1,4,"turbo established before rotary chord");
            if(profile>=4)sample1[0]=1;else turn_right[0]=1;
            set_start(1,1);
            repeat(8)begin
                frame;check(joy1[4]&&joy1[6],"programmed Shoot is manual during right-rotary chord");
                check(start[0]===(profile>=4?1'b0:1'b1),"compact versus physical Start contract");
            end
            set_start(1,0);check(!start[0],"no Start after consumed rotary chord");
            pulsed(1,4,"programmed cadence resumes when Start is released");
        end

        // Up is NOT a rotary modifier. Preserve its historical legitimate
        // Start-on-release unless the action had already reserved that Start.
        for(integer kind=0;kind<3;kind=kind+1)begin
            for(integer order=0;order<2;order=order+1)begin
                choose(kind==0?2:kind==1?5:6,kind==0);
                sample1[4]=1;repeat(3)frame;
                if(order==0)begin sample1[3]=1;repeat(3)frame;end
                sample1[3]=1;sample1[7]=1;settle;
                repeat(3)begin
                    frame;check(joy1[3]&&joy1[4]&&joy1[7:6]==0,"Up remains movement with manual Shoot");
                    check(!start[0],"compact Up chord withholds Start until release");
                end
                sample1[7]=0;settle;check(start[0],"Up-before-or-with-Start preserves legitimate release pulse");
                repeat(3)frame;check(!start[0],"legitimate vertical Start pulse ends");
                steady(1,4,"Up chord never programs Shoot");
            end

            choose(kind==0?2:kind==1?5:6,kind==0);
            sample1[4]=1;repeat(3)frame;set_start(1,1);frame;
            check(!start[0],"Shoot reserves Start before late Up");
            sample1[3]=1;repeat(3)frame;
            check(joy1[3]&&joy1[4]&&joy1[7:6]==0,"late Up remains movement, not rotation");
            sample1[7]=0;settle;check(!start[0],"previously reserved Start stays consumed after late Up");
            repeat(3)frame;steady(1,4,"late Up cancels programming without residual turbo");
        end

        // Down + Start + Shoot retains the existing OSD shortcut.
        for(integer kind=0;kind<4;kind=kind+1)begin
            choose(kind==0?2:kind==1?4:kind==2?5:6,kind==0);
            sample1[4]=1;sample1[2]=1;sample1[7]=1;settle;
            check(osd_request&&joy1===0&&joy2===0&&start===0,"Down Start Shoot opens OSD and inhibits game");
            repeat(3)frame;sample1[7]=0;sample1[2]=0;settle;
            check(!start[0],"OSD shortcut produces no compact Start on release");
            steady(1,4,"OSD shortcut cannot program Shoot");
        end
        choose(6,0);sample2[4]=1;sample2[2]=1;sample2[7]=1;settle;
        check(osd_request&&start===0,"NES P2 OSD shortcut independent of P1");
        sample2=0;settle;repeat(3)frame;check(start===0,"NES P2 OSD release has no residual Start");

        // Interrupted gestures do not carry partial tap counts across boundaries.
        choose(4,0);sample1[4]=1;program_taps(1,2);
        sample1[8]=1;repeat(3)frame;sample1[8]=0;repeat(3)frame;
        program_taps(1,1);steady(1,4,"Coin cancels partial programming");

        choose(4,0);sample1[4]=1;program_taps(1,2);
        osd_active=1;settle;check(joy1===0&&joy2===0&&start===0,"OSD inhibits game controls");
        repeat(3)frame;osd_active=0;repeat(3)frame;
        program_taps(1,1);steady(1,4,"OSD cancels partial programming");

        choose(4,0);sample1[4]=1;program_taps(1,3);pulsed(1,4,"turbo established before reset");
        rst=1;settle;rst=0;repeat(3)frame;steady(1,4,"reset clears programmed turbo");

        choose(4,0);sample1[4]=1;program_taps(1,3);pulsed(1,4,"turbo established before protocol change");
        // No reset here: the real protocol settling must deselect the helper.
        mode=5;repeat(7600)tick;repeat(3)frame;
        check(dut.stable,"new protocol settled without reset");
        steady(1,4,"protocol change clears programmed turbo");
        sample1=0;settle;

        // The legacy auxiliary LLAPI BTN4 is not game B4 (Turn Left).
        choose(0,0);raw1[3]=1;settle;
        check(dut.llapi_af===2'b01,"raw BTN4 reports auxiliary AF for P1 only");
        check(joy1[7:4]===0,"AF Off does not turn raw BTN4 into a game action");
        raw1=0;autofire_enable=1;repeat(3)frame;raw1[3]=1;settle;
        raw2[1]=1;raw2[9]=1;settle; // Saturn P2 Grenade + Turn Right.
        pulsed(1,4,"raw BTN4 AF targets Shoot");
        repeat(8)begin
            frame;check(joy1[7:5]===0,"raw BTN4 never generates Grenade/rotation");
            check(joy2[7:4]===4'b0110,"mixed Saturn P2 Grenade/right remain manual");
        end
        raw1[0]=1;raw1[6]=1;settle; // SNES B=Grenade, L=Turn Left.
        repeat(8)begin frame;check(joy1[7:5]===3'b101,"SNES Grenade/left remain independent of AF");end
        raw1[3]=0;settle;check(!joy1[4],"raw AF release stops Shoot");
        raw1[2]=1;settle;steady(1,4,"manual SNES Shoot retained");
        raw1=0;raw2=0;settle;check(joy1===0&&joy2===0,"mixed LLAPI release");

        raw1[3]=1;repeat(3)frame;osd_active=1;settle;
        check(joy1===0&&joy2===0&&start===0,"LLAPI OSD suppresses auxiliary/game actions");
        osd_active=0;repeat(3)frame;check(!joy1[4],"held auxiliary needs release after OSD");
        raw1=0;settle;raw1[3]=1;settle;pulsed(1,4,"AF re-arms only after release");
        mode=4;sample1=0;raw1=0;repeat(7600)tick;repeat(3)frame;
        check(joy1===0&&joy2===0,"protocol switch cannot leak LLAPI auxiliary into SNAC");

        $display("PASS Cal50 integrated serial contract (%0d checks): SNAC Shoot/Grenade opt-in, rotary exclusion including dedicated right, physical compact Start, release/reset/OSD/Coin/mode, mixed LLAPI raw BTN4",checks);
        $finish;
    end
endmodule
