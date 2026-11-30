`timescale 1ns/1ps
// Behavioural regression for the existing compact-pad rotary contract.
// Exercises the real jtframe_rotary_pad. This is not a physical-pad test.
module cal50_rotary_contract_tb;
    reg clk=0;
    always #5 clk=~clk;
    reg rst=1, enable=1, inhibit=0, vblank=0, right_button=0;
    reg [8:0] pad=0;
    wire [7:0] game;
    wire start;
    integer checks=0;
    jtframe_rotary_pad dut(.*);

    task tick;
        begin @(posedge clk); #1; end
    endtask
    task settle;
        begin tick; tick; tick; end
    endtask
    task frame;
        begin vblank=0; settle; vblank=1; settle; vblank=0; settle; end
    endtask
    task check(input bit ok,input string why);
        begin checks=checks+1; if(!ok) $fatal(1,"rotary: %s pad=%h game=%h start=%b",why,pad,game,start); end
    endtask
    task neutral;
        begin pad=0; right_button=0; inhibit=0; rst=1; settle; rst=0; settle; end
    endtask
    task rotated(input bit right,input string why);
        begin
            check(game[1:0]===2'b00,{why,": no horizontal movement"});
            check(game[7:6]===(right?2'b10:2'b01),{why,": correct independent direction"});
            check(game[5:4]===pad[5:4],{why,": Shoot/Grenade unchanged"});
            check(game[3:2]===pad[3:2],{why,": vertical movement unchanged"});
            check(start===1'b0,{why,": modifier must not start game"});
        end
    endtask
    task no_residual_start(input string why);
        begin
            pad=0; settle; check(!start,{why,": no Start on release"});
            repeat(3) begin frame; check(!start,{why,": no delayed Start"}); end
        end
    endtask

    initial begin
        neutral;
        // A standalone compact Start is withheld on press and emitted on release.
        pad[7]=1; settle; check(!start,"isolated Start withheld while down");
        repeat(3) begin frame; check(!start,"held isolated Start not leaked"); end
        pad[7]=0; tick; check(start,"isolated Start emitted on release");
        repeat(3) frame;
        check(!start,"isolated Start pulse eventually ends");

        // Both key orders, both directions, with both actions held throughout.
        for(integer dir=0;dir<2;dir=dir+1) begin
            neutral; pad[5:4]=2'b11; pad[3]=1; pad[7]=1; settle;
            pad[dir]=1; settle; rotated(dir==0,"Start first");
            repeat(3) begin frame; rotated(dir==0,"held Start-first chord"); end
            no_residual_start("Start-first rotary chord");

            neutral; pad[5:4]=2'b11; pad[3]=1; pad[dir]=1; settle;
            check(game[dir],"direction first remains ordinary movement");
            pad[7]=1; settle; rotated(dir==0,"direction first");
            // Releasing Start before direction returns to movement, without Start.
            pad[7]=0; settle;
            check(!start,"direction-first rotary must not emit Start");
            check(game[dir]&&game[7:6]==0,"release modifier restores movement");
            no_residual_start("direction-first rotary chord");
        end

        neutral; pad[7]=1; pad[8]=1; settle;
        no_residual_start("Coin uses Start without starting game");

        neutral; pad[7]=1; settle; inhibit=1; settle;
        check(!start,"OSD inhibits pending compact Start");
        inhibit=0; pad=0; settle;
        check(!start,"closing OSD does not emit held Start");

        neutral; pad[7]=1; settle; rst=1; settle; pad=0; rst=0; settle;
        check(!start,"reset cancels pending compact Start");

        neutral; pad[7]=1; settle; enable=0; settle;
        pad=0; settle; enable=1; settle;
        check(!start,"protocol change cancels pending compact Start");

        // The noncompact path keeps independent actions/rotation/Start.
        enable=0; pad=9'b011110101; right_button=1; settle;
        check(game==={right_button,pad[6:0]},"noncompact passthrough");
        check(start===pad[7],"noncompact Start passthrough");
        pad=0; right_button=0; settle;
        check(game==0&&!start,"noncompact release");
        $display("PASS Cal50 compact rotary contract (%0d checks): both orders/directions, held Shoot+Grenade, isolated Start release, Coin/OSD/reset/protocol cancellation",checks);
        $finish;
    end
endmodule
