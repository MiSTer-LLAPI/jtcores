`timescale 1ns/1ps
module controller_differential_tb;
reg  rst=0;
reg  clk=0;
reg [22-1:0] ba0_addr=0;
reg [22-1:0] ba1_addr=0;
reg [22-1:0] ba2_addr=0;
reg [22-1:0] ba3_addr=0;
reg [3:0] rd=0;
reg [3:0] wr=0;
reg [15:0] ba0_din=0;
reg [ 1:0] ba0_dsn=0;
reg [15:0] ba1_din=0;
reg [ 1:0] ba1_dsn=0;
reg [15:0] ba2_din=0;
reg [ 1:0] ba2_dsn=0;
reg [15:0] ba3_din=0;
reg [ 1:0] ba3_dsn=0;
reg  prog_en=0;
reg [22-1:0] prog_addr=0;
reg  prog_rd=0;
reg  prog_wr=0;
reg [15:0] prog_din=0;
reg [ 1:0] prog_dsn=0;
reg [ 1:0] prog_ba=0;
reg  rfsh=0;
reg [31:0] lfsr=32'h72b961ca;reg [15:0] memory_data=0;integer cycle;integer valid_transactions=0;integer active_commands=0;integer read_commands=0;integer write_commands=0;integer refresh_commands=0;integer known_selector_cycles=0;
wire [15:0] dq_original=memory_data,dq_candidate=memory_data;
wire  original_init;
wire  original_prog_dst;
wire  original_prog_dok;
wire  original_prog_rdy;
wire  original_prog_ack;
wire [3:0] original_ack;
wire [3:0] original_dst;
wire [3:0] original_dok;
wire [3:0] original_rdy;
wire [15:0] original_dout;
wire [15:0] original_sdram_din;
wire [12:0] original_sdram_a;
wire  original_sdram_dqml;
wire  original_sdram_dqmh;
wire [ 1:0] original_sdram_ba;
wire  original_sdram_nwe;
wire  original_sdram_ncas;
wire  original_sdram_nras;
wire  original_sdram_ncs;
wire  original_sdram_cke;
jtframe_sdram64_baseline #(.HF(1),.MISTER(1),.SHIFTED(0),.BA0_LEN(64),.BA1_LEN(32),.BA2_LEN(64),.BA3_LEN(64),.PROG_LEN(32),.BA0_AUTOPRECH(1)) original(.rst(rst),.clk(clk),.ba0_addr(ba0_addr),.ba1_addr(ba1_addr),.ba2_addr(ba2_addr),.ba3_addr(ba3_addr),.rd(rd),.wr(wr),.ba0_din(ba0_din),.ba0_dsn(ba0_dsn),.ba1_din(ba1_din),.ba1_dsn(ba1_dsn),.ba2_din(ba2_din),.ba2_dsn(ba2_dsn),.ba3_din(ba3_din),.ba3_dsn(ba3_dsn),.prog_en(prog_en),.prog_addr(prog_addr),.prog_rd(prog_rd),.prog_wr(prog_wr),.prog_din(prog_din),.prog_dsn(prog_dsn),.prog_ba(prog_ba),.rfsh(rfsh),.init(original_init),.prog_dst(original_prog_dst),.prog_dok(original_prog_dok),.prog_rdy(original_prog_rdy),.prog_ack(original_prog_ack),.ack(original_ack),.dst(original_dst),.dok(original_dok),.rdy(original_rdy),.dout(original_dout),.sdram_din(original_sdram_din),.sdram_a(original_sdram_a),.sdram_dqml(original_sdram_dqml),.sdram_dqmh(original_sdram_dqmh),.sdram_ba(original_sdram_ba),.sdram_nwe(original_sdram_nwe),.sdram_ncas(original_sdram_ncas),.sdram_nras(original_sdram_nras),.sdram_ncs(original_sdram_ncs),.sdram_cke(original_sdram_cke),.sdram_dq(dq_original));
wire  candidate_init;
wire  candidate_prog_dst;
wire  candidate_prog_dok;
wire  candidate_prog_rdy;
wire  candidate_prog_ack;
wire [3:0] candidate_ack;
wire [3:0] candidate_dst;
wire [3:0] candidate_dok;
wire [3:0] candidate_rdy;
wire [15:0] candidate_dout;
wire [15:0] candidate_sdram_din;
wire [12:0] candidate_sdram_a;
wire  candidate_sdram_dqml;
wire  candidate_sdram_dqmh;
wire [ 1:0] candidate_sdram_ba;
wire  candidate_sdram_nwe;
wire  candidate_sdram_ncas;
wire  candidate_sdram_nras;
wire  candidate_sdram_ncs;
wire  candidate_sdram_cke;
jtframe_sdram64 #(.HF(1),.MISTER(1),.SHIFTED(0),.BA0_LEN(64),.BA1_LEN(32),.BA2_LEN(64),.BA3_LEN(64),.PROG_LEN(32),.BA0_AUTOPRECH(1)) candidate(.rst(rst),.clk(clk),.ba0_addr(ba0_addr),.ba1_addr(ba1_addr),.ba2_addr(ba2_addr),.ba3_addr(ba3_addr),.rd(rd),.wr(wr),.ba0_din(ba0_din),.ba0_dsn(ba0_dsn),.ba1_din(ba1_din),.ba1_dsn(ba1_dsn),.ba2_din(ba2_din),.ba2_dsn(ba2_dsn),.ba3_din(ba3_din),.ba3_dsn(ba3_dsn),.prog_en(prog_en),.prog_addr(prog_addr),.prog_rd(prog_rd),.prog_wr(prog_wr),.prog_din(prog_din),.prog_dsn(prog_dsn),.prog_ba(prog_ba),.rfsh(rfsh),.init(candidate_init),.prog_dst(candidate_prog_dst),.prog_dok(candidate_prog_dok),.prog_rdy(candidate_prog_rdy),.prog_ack(candidate_prog_ack),.ack(candidate_ack),.dst(candidate_dst),.dok(candidate_dok),.rdy(candidate_rdy),.dout(candidate_dout),.sdram_din(candidate_sdram_din),.sdram_a(candidate_sdram_a),.sdram_dqml(candidate_sdram_dqml),.sdram_dqmh(candidate_sdram_dqmh),.sdram_ba(candidate_sdram_ba),.sdram_nwe(candidate_sdram_nwe),.sdram_ncas(candidate_sdram_ncas),.sdram_nras(candidate_sdram_nras),.sdram_ncs(candidate_sdram_ncs),.sdram_cke(candidate_sdram_cke),.sdram_dq(dq_candidate));
initial begin
for(cycle=0;cycle<100000;cycle=cycle+1) begin
clk=0;
lfsr={lfsr[30:0],lfsr[31]^lfsr[21]^lfsr[1]^lfsr[0]};
rst=(cycle<8)||(cycle>=60000 && cycle<60008);
rfsh=(cycle%733)==0;
prog_en=(cycle>=24000 && cycle<48000)||(cycle>=82000);
ba0_addr=lfsr ^ 32'h043f1f3d;
ba1_addr=lfsr ^ 32'h044092ce;
ba2_addr=lfsr ^ 32'h0442065f;
ba3_addr=lfsr ^ 32'h044379f0;
rd=lfsr[7:4];
wr={3'b000,lfsr[12]};
ba0_din=lfsr ^ 32'h03b3c8dd;
ba0_dsn=lfsr ^ 32'h03c24c87;
ba1_din=lfsr ^ 32'h03b53c6e;
ba1_dsn=lfsr ^ 32'h03c3c018;
ba2_din=lfsr ^ 32'h03b6afff;
ba2_dsn=lfsr ^ 32'h03c533a9;
ba3_din=lfsr ^ 32'h03b82390;
ba3_dsn=lfsr ^ 32'h03c6a73a;
prog_addr=lfsr ^ 32'h055d0dd2;
prog_rd=lfsr[9] & ~lfsr[10];
prog_wr=lfsr[10];
prog_din=lfsr ^ 32'h04d1b772;
prog_dsn=lfsr ^ 32'h04e03b1c;
prog_ba=lfsr ^ 32'h04238b7a;
memory_data=lfsr[31:16];
#4.208;clk=1;#1;
if({original_init,original_prog_dst,original_prog_dok,original_prog_rdy,original_prog_ack,original_ack,original_dst,original_dok,original_rdy,original_dout,original_sdram_din,original_sdram_a,original_sdram_dqml,original_sdram_dqmh,original_sdram_ba,original_sdram_nwe,original_sdram_ncas,original_sdram_nras,original_sdram_ncs,original_sdram_cke} !== {candidate_init,candidate_prog_dst,candidate_prog_dok,candidate_prog_rdy,candidate_prog_ack,candidate_ack,candidate_dst,candidate_dok,candidate_rdy,candidate_dout,candidate_sdram_din,candidate_sdram_a,candidate_sdram_dqml,candidate_sdram_dqmh,candidate_sdram_ba,candidate_sdram_nwe,candidate_sdram_ncas,candidate_sdram_nras,candidate_sdram_ncs,candidate_sdram_cke}) $fatal(1,"Whole controller mismatch cycle=%0d",cycle);

if(cycle>=2)begin
    if((^candidate.source_select)===1'bx)$fatal(1,"Unknown selector after reset sampling cycle=%0d",cycle);
    known_selector_cycles=known_selector_cycles+1;
end
if(!rst && original_init===1'b0)begin
    case({original_sdram_ncs,original_sdram_nras,original_sdram_ncas,original_sdram_nwe})
        4'h3:active_commands=active_commands+1;
        4'h4:write_commands=write_commands+1;
        4'h5:read_commands=read_commands+1;
        4'h1:refresh_commands=refresh_commands+1;
    endcase
    if({original_sdram_ncs,original_sdram_nras,original_sdram_ncas,original_sdram_nwe}===4'h3 ||
       {original_sdram_ncs,original_sdram_nras,original_sdram_ncas,original_sdram_nwe}===4'h4 ||
       {original_sdram_ncs,original_sdram_nras,original_sdram_ncas,original_sdram_nwe}===4'h5)begin
        if((^{candidate_sdram_a,candidate_sdram_ba,candidate_sdram_dqml,candidate_sdram_dqmh})===1'bx)
            $fatal(1,"Unknown pin in valid SDRAM transaction cycle=%0d",cycle);
        valid_transactions=valid_transactions+1;
    end
end
#5.208;end
if(valid_transactions<100 || active_commands==0 || read_commands==0 || write_commands==0 || refresh_commands==0)
    $fatal(1,"Insufficient functional transaction coverage");
$display("COVER known selectors=%0d valid transactions=%0d ACTIVE=%0d READ=%0d WRITE=%0d REFRESH=%0d",known_selector_cycles,valid_transactions,active_commands,read_commands,write_commands,refresh_commands);

$display("PASS whole controller differential: 100000 cycles, reset/normal/program/refresh, all outputs");$finish;end
endmodule
