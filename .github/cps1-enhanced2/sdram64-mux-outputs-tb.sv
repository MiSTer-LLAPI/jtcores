`timescale 1ns/1ps
module mux_outputs_tb;
reg clk=0,prog_en=0;
reg [6:0] controls=0;
reg [1:0] prog_ba=0,write_mask=0;
reg write_cycle=0;
reg [16:0] word[0:6];
integer sel,pattern,bitno,n,command,mask,w,upper,bank;
integer binary_cases=0,bank_cases=0,registered_cases=0;
integer source_hits[0:6];
reg [15:0] command_seen=0;
reg [3:0] address_high_seen=0,dqm_seen=0;
jtframe_sdram64_baseline #(.MISTER(1)) original(.clk(clk),.rst(1'b1),.prog_en(prog_en),.prog_ba(prog_ba));
jtframe_sdram64 #(.MISTER(1)) candidate(.clk(clk),.rst(1'b1),.prog_en(prog_en),.prog_ba(prog_ba));
wire init_control=controls[0],refresh_control=controls[1];
wire [3:0] grants=controls[6:3];
wire [3:0] command_0=word[0][16:13];wire [12:0] address_0=word[0][12:0];
wire [3:0] command_1=word[1][16:13];wire [12:0] address_1=word[1][12:0];
wire [3:0] command_2=word[2][16:13];wire [12:0] address_2=word[2][12:0];
wire [3:0] command_3=word[3][16:13];wire [12:0] address_3=word[3][12:0];
wire [3:0] command_4=word[4][16:13];wire [12:0] address_4=word[4][12:0];
wire [3:0] command_5=word[5][16:13];wire [12:0] address_5=word[5][12:0];
wire [3:0] command_6=word[6][16:13];wire [12:0] address_6=word[6][12:0];
task check_binary_mux;
integer total,i;
begin
    #1;
    if((^{original.next_ba,original.next_cmd,original.next_a})===1'bx)
        $fatal(1,"Original unknown during binary exhaustion");
    if((^candidate.source_select)===1'bx)
        $fatal(1,"Candidate selector unknown during binary exhaustion");
    total=0;
    for(i=0;i<7;i=i+1) begin
        total=total+candidate.source_select[i];
        if(candidate.source_select[i])source_hits[i]=source_hits[i]+1;
    end
    if(total!=1)$fatal(1,"Priority masks not complete/exclusive for controls=%b",controls);
    if({original.next_ba,original.next_cmd,original.next_a} !==
       {candidate.next_ba,candidate.next_cmd,candidate.next_a})
        $fatal(1,"19-bit mux mismatch controls=%b bits=%0d bitno=%0d old=%h new=%h",controls,pattern,bitno,
                   {original.next_ba,original.next_cmd,original.next_a},{candidate.next_ba,candidate.next_cmd,candidate.next_a});
end
endtask
task check_registered;
begin
    check_binary_mux();
    clk=1;#1;
    if({original.cmd,original.sdram_a,original.sdram_ba,original.sdram_dqmh,original.sdram_dqml} !==
       {candidate.cmd,candidate.sdram_a,candidate.sdram_ba,candidate.sdram_dqmh,candidate.sdram_dqml})
        $fatal(1,"Registered command/address/bank/DQM mismatch");
    if((^{candidate.cmd,candidate.sdram_a,candidate.sdram_ba,candidate.sdram_dqmh,candidate.sdram_dqml})===1'bx)
        $fatal(1,"Unknown registered output during binary test");
    command_seen[original.cmd]=1;
    address_high_seen[original.next_a[12:11]]=1;
    dqm_seen[{original.sdram_dqmh,original.sdram_dqml}]=1;
    clk=0;
end
endtask
initial begin
    for(n=0;n<7;n=n+1)source_hits[n]=0;
force original.init=init_control;force original.rfshing=refresh_control;force original.bg=grants;
force original.wr_cycle=write_cycle;force original.mask_mux=write_mask;
force original.bx0_cmd=command_0;force original.bx0_a=address_0;
force original.bx1_cmd=command_1;force original.bx1_a=address_1;
force original.bx2_cmd=command_2;force original.bx2_a=address_2;
force original.bx3_cmd=command_3;force original.bx3_a=address_3;
force original.pre_cmd=command_4;force original.pre_a=address_4;
force original.rfsh_cmd=command_5;force original.rfsh_a=address_5;
force original.init_cmd=command_6;force original.init_a=address_6;
force candidate.init=init_control;force candidate.rfshing=refresh_control;force candidate.bg=grants;
force candidate.wr_cycle=write_cycle;force candidate.mask_mux=write_mask;
force candidate.bx0_cmd=command_0;force candidate.bx0_a=address_0;
force candidate.bx1_cmd=command_1;force candidate.bx1_a=address_1;
force candidate.bx2_cmd=command_2;force candidate.bx2_a=address_2;
force candidate.bx3_cmd=command_3;force candidate.bx3_a=address_3;
force candidate.pre_cmd=command_4;force candidate.pre_a=address_4;
force candidate.rfsh_cmd=command_5;force candidate.rfsh_a=address_5;
force candidate.init_cmd=command_6;force candidate.init_a=address_6;

// Every selector (including bg0), every seven-source bit pattern and every
// variable bit position. Independent positions compose into the full vector.
for(sel=0;sel<128;sel=sel+1) begin
    controls=sel;prog_en=controls[2];prog_ba=sel[4:3];
    for(bitno=0;bitno<17;bitno=bitno+1)
    for(pattern=0;pattern<128;pattern=pattern+1) begin
        for(n=0;n<7;n=n+1) begin word[n]=0;word[n][bitno]=(pattern>>n)&1;end
        check_binary_mux();binary_cases=binary_cases+1;
    end
end
$display("PASS exhaustive actual binary 19-bit mux: %0d control/source-bit/position cases",binary_cases);
// The remaining two vector bits contain constant bank numbers and prog_ba.
for(sel=0;sel<128;sel=sel+1)for(bank=0;bank<4;bank=bank+1)begin
    controls=sel;prog_en=controls[2];prog_ba=bank;
    check_binary_mux();bank_cases=bank_cases+1;
end
$display("PASS all program-bank values under all controls: %0d cases",bank_cases);
// Full command encodings, DQM masks, write phases and both high address bits
// through the actual unchanged register logic. Lower bits distinguish sources.
for(sel=0;sel<128;sel=sel+1)for(command=0;command<16;command=command+1)
for(mask=0;mask<4;mask=mask+1)for(w=0;w<2;w=w+1)for(upper=0;upper<4;upper=upper+1)begin
    controls=sel;prog_en=controls[2];prog_ba=sel[4:3];write_cycle=w;write_mask=mask;
    for(n=0;n<7;n=n+1)begin
        word[n][16:13]=command[3:0];
        word[n][12:11]=upper[1:0];
        word[n][10:0]=11'h015^(n*11'h137);
        if(word[n][16:13]!==command[3:0] || word[n][12:11]!==upper[1:0])
            $fatal(1,"Test stimulus field width mismatch");
    end
    check_registered();registered_cases=registered_cases+1;
end
$display("PASS actual registered command/address/bank/DQM: %0d cases",registered_cases);
if(command_seen!==16'hffff || address_high_seen!==4'hf || dqm_seen!==4'hf)
    $fatal(1,"Missing actual command/address/DQM coverage");
$display("COVER command bitmap=%h address-high bitmap=%h DQM bitmap=%h",command_seen,address_high_seen,dqm_seen);
for(n=0;n<7;n=n+1)begin
    if(source_hits[n]==0)$fatal(1,"Uncovered source %0d",n);
    $display("COVER source %0d selected %0d times",n,source_hits[n]);
end
// A deliberately nonbinary control exposes the OR-tree's X pessimism.
controls=0;controls[0]=1'bx;prog_en=0;prog_ba=0;
for(n=0;n<7;n=n+1)word[n]={4'b0111,13'h1fff};
write_cycle=0;write_mask=0;#1;
if(original.next_a!==13'h1fff || candidate.next_a===13'h1fff || (^candidate.next_a)!==1'bx)
    $fatal(1,"Expected four-state counterexample not observed");
$display("EXPECTED FOUR-STATE DIFFERENCE: init=X all source addresses=1fff; original next_a=%h candidate next_a=%h",original.next_a,candidate.next_a);
clk=1;#1;
$display("EXPECTED FOUR-STATE REGISTERED: original cmd=%b addr=%h candidate cmd=%b addr=%h",original.cmd,original.sdram_a,candidate.cmd,candidate.sdram_a);
clk=0;controls[0]=1'bz;#1;
if(original.next_a!==13'h1fff || (^candidate.next_a)!==1'bx)
    $fatal(1,"Expected Z-selector counterexample not observed");
$display("EXPECTED FOUR-STATE DIFFERENCE: init=Z equal source addresses; original next_a=%h candidate next_a=%h",original.next_a,candidate.next_a);
controls=1;prog_en=0;
word[6]={4'b0111,{13{1'bz}}};#1;
if(original.next_a!=={13{1'bz}} || candidate.next_a!=={13{1'bx}})
    $fatal(1,"Expected selected-Z-data counterexample not observed");
$display("EXPECTED FOUR-STATE DIFFERENCE: binary init=1 selected address=Z; original next_a=%h candidate next_a=%h",original.next_a,candidate.next_a);
$display("PASS documented four-state counterexample (not four-state equivalence)");
$finish;
end
endmodule
