module turbo_default_tb;
reg [63:0] status=0;wire turbo;
`include "turbo.vh"
initial begin #1;if(turbo!==1) $fatal(1,"CPU Turbo default");status[13]=1;#1;if(turbo!==0) $fatal(1,"CPU Turbo Off");status[13]=0;#1;if(turbo!==1) $fatal(1,"CPU Turbo On");$display("PASS CPU Turbo On default and Off/On selection");$finish;end
endmodule
