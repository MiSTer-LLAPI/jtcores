`timescale 1ns/1ps
// The raw protocol button space is distinct from the game's four action inputs.
module cal50_llapi_map_contract_tb;
    reg [31:0] buttons1=0,buttons2=0;
    reg valid1=1,valid2=1,osd_active=0,saturn1=0,saturn2=0;
    reg [1:0] snes=0;
    reg [15:0] usb1=0,usb2=0;
    wire [15:0] joy1,joy2;
    wire [3:0] start,coin;
    wire osd_request;
    integer checks=0;
    jtframe_llapi_arcade_map #(.BUTTONS(4)) dut(.*);
    task check(input bit ok,input string why);
        begin #1; checks=checks+1; if(!ok) $fatal(1,"LLAPI mapping: %s joy=%h/%h start=%h coin=%h",why,joy1,joy2,start,coin); end
    endtask
    task settle; begin #2; end endtask
    task clear;
        begin buttons1=0;buttons2=0;osd_active=0;valid1=1;valid2=1;saturn1=0;saturn2=0;snes=0;usb1=0;usb2=0;settle;end
    endtask

    initial begin
        clear;
        // SNES P1 versus generic P2: Shoot and Grenade are intentionally different raw bits.
        snes=2'b01;buttons1[2]=1;buttons2[0]=1;settle;
        check(joy1[7:4]===4'b0001&&joy2[7:4]===4'b0001,"mixed SNES/generic Shoot");
        buttons1[0]=1;buttons2[1]=1;settle;
        check(joy1[7:4]===4'b0011&&joy2[7:4]===4'b0011,"Grenade remains independent, never remapped to Shoot");
        buttons1[6]=1;buttons2[7]=1;settle;
        check(joy1[7:6]===2'b10&&joy2[7:6]===2'b01,"mixed left/right rotary");
        check(start===0,"L/R never start P2");
        buttons1[5]=1;settle;check(start===4'b0001,"P1 Start independent");
        buttons1[5]=0;buttons2[5]=1;settle;check(start===4'b0010,"P2 Start independent");
        buttons1[4]=1;buttons2[4]=1;settle;check(coin===4'b0011,"independent coin inputs");

        clear;saturn1=1;snes=2'b10;
        buttons1[0]=1;buttons1[9]=1;buttons1[6]=1;
        buttons2[2]=1;buttons2[6]=1;buttons2[4]=1;settle;
        check(joy1[7:4]===4'b0101&&joy2[7:4]===4'b1001,"mixed Saturn/SNES action/rotary profile");
        check(coin===4'b0011&&start===0,"Saturn coin bit does not rotate or start");
        buttons1[9]=0;buttons1[8]=1;settle;
        check(joy1[7:6]===2'b10,"Saturn L uses its own raw bit");

        clear;
        buttons1[3]=1;buttons2[3]=1;settle;
        check(joy1===0&&joy2===0&&start===0&&coin===0,"raw BTN4 is auxiliary, not game B4/Turn Left");
        buttons1[7]=1;buttons2[6]=1;settle;
        check(joy1[7:6]===2'b01&&joy2[7:6]===2'b10,"auxiliary held alongside independent rotations");

        clear;buttons1[0]=1;buttons1[1]=1;buttons1[6]=1;osd_active=1;settle;
        check(joy1===0&&joy2===0&&start===0&&coin===0,"OSD suppresses mapped game controls");
        osd_active=0;buttons1=0;buttons2=0;settle;
        check(joy1===0&&joy2===0,"all LLAPI controls release");

        clear;valid1=0;valid2=0;usb1=16'h00d5;usb2=16'h002a;settle;
        check(joy1===usb1&&joy2===usb2,"two USB fallback slots preserved");
        valid1=1;buttons1[0]=1;settle;
        check(joy1[4]&&joy2===usb1,"one LLAPI port preserves existing USB allocation");
        $display("PASS Cal50 LLAPI layer mapping (%0d checks): mixed SNES/generic/Saturn per port, raw BTN4 separation, Shoot/Grenade, rotary, Start/Coin, OSD, USB fallback",checks);
        $finish;
    end
endmodule
