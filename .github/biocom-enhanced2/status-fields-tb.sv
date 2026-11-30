// SPDX-License-Identifier: GPL-3.0-or-later
// Bionic Commando's b222 interface has no CRT480i port. Use the actual generated defines.
module status_fields_tb;
    reg [63:0] status=0;
    wire border;
    wire [3:0] voffset,hoffset;
    integer bit_index,checks=0;
    reg expected_border;
    jtframe_mister_status dut(.status(status),.voffset(voffset),.hoffset(hoffset),.gun_border_en(border));
    initial begin
        for(bit_index=0;bit_index<64;bit_index=bit_index+1) begin
            status=64'b1<<bit_index;
            #1;
            expected_border=0;
`ifdef JTFRAME_LIGHTGUN
`ifdef JTFRAME_ENHANCED_CONTROLS
            expected_border=(bit_index==31);
`else
            expected_border=(bit_index==8);
`endif
`endif
            if(border!==expected_border)
                $fatal(1,"Sinden/Autofire bit separation: status bit %0d",bit_index);
            if({voffset,hoffset}!==status[60:53])
                $fatal(1,"Original offset contract: status bit %0d",bit_index);
            checks=checks+1;
        end
        status=0;
        #1;
        if(border!==0 || {voffset,hoffset}!==0) $fatal(1,"Released status has active fields");
        $display("PASS Bionic Commando real status helper: %0d walking-bit Sinden/offset cases",checks);
        $finish;
    end
endmodule
