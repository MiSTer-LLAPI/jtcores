// SPDX-License-Identifier: GPL-3.0-or-later
// Real generated definitions select the Enhanced Sinden bit and CRT port list.
module status_fields_tb;
    reg [63:0] status=0;
    reg crt_on=0;
    wire border;
    wire [3:0] voffset,hoffset;
    integer bit_index,crt_case,checks=0;
    reg expected_border;
    reg [7:0] expected_offset;
    jtframe_mister_status dut(
        .status(status),
`ifdef JTFRAME_CRT480I
        .crt_on(crt_on),
`endif
        .voffset(voffset),.hoffset(hoffset),.gun_border_en(border));
    initial begin
        for(crt_case=0;crt_case<2;crt_case=crt_case+1) begin
            crt_on=crt_case;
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
                expected_offset=status[60:53];
`ifdef JTFRAME_CRT480I
                if(crt_on) expected_offset=0;
`endif
                if(border!==expected_border)
                    $fatal(1,"Sinden/Autofire bit separation: status bit %0d CRT %0d",bit_index,crt_case);
                if({voffset,hoffset}!==expected_offset)
                    $fatal(1,"CRT port/offset contract: status bit %0d CRT %0d",bit_index,crt_case);
                checks=checks+1;
            end
        end
        status=0;
        #1;
        if(border!==0 || {voffset,hoffset}!==0) $fatal(1,"Released status has active fields");
        $display("PASS Cal50 real status helper: %0d walking-bit Sinden/CRT cases, known output comparisons",checks);
        $finish;
    end
endmodule
