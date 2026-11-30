// SPDX-License-Identifier: GPL-3.0-or-later
module check_profiles;
    reg clk=0,rom=1,wr=1; reg [26:0] addr; reg [7:0] data;
    wire [2:0] profile; wire single_player,native_hold,profile_valid;
    cps1_autofire_header dut(clk,rom,wr,addr,data,profile,single_player,native_hold,profile_valid);
    task put(input integer a,input integer d); begin addr=a;data=d;#1;clk=1;#1;clk=0;end endtask
    task check_game(input [23:0] header,input [2:0] players,input native, input [8*16-1:0] name);
        begin
            put(0,0);
            if(profile!==0 || native_hold!==0 || profile_valid!==0 || single_player!==0)
                $fatal(1,"Stale profile at game start: %s",name);
            put(16,header[23:16]);put(34,header[15:8]);put(39,header[7:0]);
            if(profile!==players || native_hold!==native || profile_valid!==1)
                $fatal(1,"Wrong player/Hold profile: %s",name);
        end
    endtask
    initial begin
        check_game(24'hff1801,3'd0,1'b1,"cworld2j");
        check_game(24'hff0404,3'd6,1'b0,"captcomm");
        check_game(24'h202400,3'd0,1'b0,"dynwar");
        check_game(24'h201e00,3'd0,1'b0,"ffight");
        check_game(24'hff0e00,3'd0,1'b0,"forgottn");
        check_game(24'hff0a00,3'd0,1'b0,"ghouls");
        check_game(24'h322800,3'd0,1'b0,"gulunpa");
        check_game(24'hff0d02,3'd4,1'b0,"knights");
        check_game(24'h2e1100,3'd0,1'b0,"msword");
        check_game(24'h322000,3'd0,1'b0,"mpumpkin");
        check_game(24'h321b01,3'd0,1'b0,"megaman");
        check_game(24'h1e0600,3'd0,1'b0,"mtwins");
        check_game(24'h201302,3'd4,1'b0,"mercs");
        check_game(24'h0e1200,3'd0,1'b0,"nemo");
        check_game(24'h3214c1,3'd0,1'b0,"pang3");
        check_game(24'h321501,3'd0,1'b0,"pnickj");
        check_game(24'h321600,3'd0,1'b0,"pokonyan");
        check_game(24'hff1a01,3'd0,1'b1,"qad");
        check_game(24'h322601,3'd0,1'b1,"qtono2j");
        check_game(24'h322308,3'd0,1'b1,"sf2");
        check_game(24'h321f09,3'd0,1'b1,"sf2ce");
        check_game(24'h321f09,3'd0,1'b1,"sf2cre");
        check_game(24'h321f09,3'd0,1'b1,"sf2hf");
        check_game(24'h321f09,3'd0,1'b1,"sf2hfsce");
        check_game(24'h322011,3'd0,1'b1,"sfzch");
        check_game(24'hff2200,3'd0,1'b0,"strider");
        check_game(24'hff0b03,3'd4,1'b0,"kod");
        check_game(24'h321d00,3'd0,1'b0,"3wonders");
        check_game(24'h320100,3'd0,1'b0,"unsquad");
        check_game(24'h202801,3'd0,1'b0,"varth");
        check_game(24'hff2900,3'd0,1'b0,"willow");
        put(0,0);put(16,50);put(34,32);put(39,0);put(40,254);
        if(single_player!==1) $fatal(1,"Magical Pumpkin needs P1 only");
        put(0,0);if(single_player!==0)$fatal(1,"Stale player count");
        put(40,254);if(single_player!==0)$fatal(1,"Partial single-player header");
        put(0,0);put(16,50);put(39,8'h08);
        if(profile!==0 || native_hold!==0 || profile_valid!==0)$fatal(1,"Incomplete Hold header");
        check_game(24'h322308,3'd0,1'b1,"sf2");
        rom=0;put(0,0);rom=1;put(39,8'h08);
        if(profile!==0 || native_hold!==0 || profile_valid!==0)$fatal(1,"Stale received bytes after download end");
        $display("PASS: 31 MRA headers, native/spare Hold policy, player count, game change and incomplete header");
        $finish;
    end
endmodule
