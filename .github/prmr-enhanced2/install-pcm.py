"""Install the public K054539 replacement in the Premier Soccer build."""
from pathlib import Path
import shutil
import sys

assets = Path(sys.argv[1])
hdl = Path('cores/prmr/hdl')
pcm = (assets/'k054539.v').read_text()
assert "assign timeout = 1'b0;" in pcm
pcm = pcm.replace("assign timeout = 1'b0;", """
// K054539 timer, active-low at the Premier Soccer Z80 NMI pin.
// At native clock, the output toggles every 2764800/(38+value) enables.
// The accumulator avoids synthesizing a programmable divider.
reg [21:0] timer_phase=0;
reg [8:0] timer_step=0;
reg timer_out=0, timer_enabled=0;
wire [22:0] timer_next = {1'b0,timer_phase} + {14'd0,timer_step};
always @(posedge clk) begin
    if (rst) begin
        timer_phase <= 0;
        timer_step <= 0;
        timer_out <= 0;
        timer_enabled <= 0;
    end else if (cs && we && addr == 9'h127) begin
        timer_phase <= 0;
        timer_step <= 9'd38 + {1'b0,din};
        timer_out <= 0;
    end else begin
        if (cs && we && addr == 9'h12f) begin
            timer_enabled <= din[5];
            if (!din[5]) timer_out <= 0;
        end
        if (cen && timer_step != 0) begin
            if (timer_next >= 23'd2764800) begin
                timer_phase <= timer_next - 23'd2764800;
                if (timer_enabled && !(cs && we && addr == 9'h12f && !din[5]))
                    timer_out <= ~timer_out;
            end else timer_phase <= timer_next[21:0];
        end
    end
end
assign timeout = ~timer_out;""")
# Declare these signals before use for strict Verilog elaborators.
b1 = "wire [8:0] b1 = {1'b0, ch, 5'b0};"
assert pcm.count(b1) == 1
pcm = pcm.replace(b1, "").replace("wire [12:0] rrd", b1 + "\nwire [12:0] rrd")
pcm = pcm.replace("wire [12:0] rd_addr", "wire [12:0] widx;\nwire [12:0] rd_addr")
pcm = pcm.replace("wire [12:0] widx =", "assign widx =")
for name in ('voltab.hex','pantab.hex','rram_zero.hex'):
    shutil.copyfile(assets/name,hdl/name)
    pcm = pcm.replace(f'"{name}"',f'"../hdl/{name}"')
(hdl/'k054539.v').write_text(pcm)

def edit(path, old, new):
    data = path.read_text()
    assert data.count(old) == 1, (path, old)
    path.write_text(data.replace(old,new))

cfg = Path('cores/prmr/cfg/files.yaml')
edit(cfg, 'jt539:', '')
game = hdl/'jtprmr_game.v'
edit(game, '    .pcma_data      ( pcm_data      ),',
           '    .pcma_data      ( pcm_data      ),\n    .pcma_ok        ( pcm_ok        ),')
sound = Path('cores/rungun/hdl/jtrungun_sound.v')
edit(sound, '    input           cen_pcm,', '    input           cen_pcm,\n    input           pcma_ok,')
edit(sound, 'jt539_single #(.VOLSHIFT(VOLSHIFT))', 'k054539 #(.VOLSHIFT(VOLSHIFT))')
edit(sound, '        .aux_l      ( 16\'d0    ),\n        .aux_r      ( 16\'d0    ),',
            '        .rom_ok     ( pcma_ok   ),')
