"""Prepare a local-only 100H HDMI candidate from a supplied reference tree."""
import argparse
import csv
import hashlib
import json
import re
import shutil
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--reference', required=True, type=Path)
parser.add_argument('--out', required=True, type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
out = args.out.resolve()
if out.exists() and any(out.iterdir()):
    raise SystemExit('Output must be an empty directory')
(out / 'source').mkdir(parents=True, exist_ok=True)
files = {}
for name in ['ms72xx_ctl.v', 'ms7200_ctl.v', 'ms7210_ctl.v', 'iic_dri.v']:
    src = args.reference / 'source/rtl' / name
    files[name] = hashlib.sha256(src.read_bytes()).hexdigest()
    shutil.copy2(src, out / 'source' / name)
pll_src = args.reference / 'ipcore/pll/pll.v'
pll = pll_src.read_text(encoding='utf-8')
for pattern, replacement in [
    (r'\bmodule\s+pll\b', 'module hdmi_demo_pll'),
    (r'(STATIC_RATIO0\s*=\s*)28\.0', r'\g<1>14.0'),
    (r'(STATIC_DUTY0\s*=\s*)28\b', r'\g<1>14'),
]:
    pll, count = re.subn(pattern, replacement, pll, count=1)
    if count != 1:
        raise SystemExit(f'Unexpected PLL source: {pattern}')
if not re.search(r'CLKIN_FREQ\s*=\s*27\.0', pll):
    raise SystemExit('Reference is not the checked 27MHz PLL')
(out / 'source/hdmi_demo_pll.v').write_text(pll, encoding='utf-8')
files['pll_original'] = hashlib.sha256(pll_src.read_bytes()).hexdigest()
for source in [root/'board/hdmi_colorbar_top.v', root/'rtl/video_colorbars.v', root/'rtl/video_timing.v']:
    shutil.copy2(source, out/'source'/source.name)
ports = {'sys_clk': 1, 'pix_clk': 1, 'hs_out': 1, 'vs_out': 1, 'de_out': 1,
         'r_out': 8, 'g_out': 8, 'b_out': 8, 'rstn_out': 1, 'iic_tx_scl': 1,
         'iic_tx_sda': 1, 'heart_beat_led': 1, 'hdmi_int_led': 1}
allowed = {f'{p}[{i}]' if width > 1 else p for p, width in ports.items() for i in range(width)}
lines = []
pins = {}
fdc = (args.reference/'HDMI_DDR3_OV5640_test.fdc').read_text(encoding='utf-8')
for line in fdc.splitlines():
    m = re.match(r'define_attribute\s+\{p:([^}]+)\}', line)
    if m and m[1] in allowed:
        lines.append(line)
        loc = re.search(r'\{PAP_IO_LOC\}\s+\{([^}]+)\}', line)
        if loc:
            pins[m[1]] = loc[1]
if pins.keys() != allowed or len(set(pins.values())) != len(pins):
    raise SystemExit(f'Pin coverage/uniqueness failed; missing={allowed-pins.keys()}')
lines += [
    'create_clock -name sys_clk -period 37.037037 [get_ports sys_clk]',
    'create_generated_clock -name pixel_clk -source [get_ports sys_clk] -multiply_by 11 -divide_by 4 [get_pins u_pll/clkout0]',
    'create_generated_clock -name cfg_clk -source [get_ports sys_clk] -multiply_by 77 -divide_by 208 [get_pins u_pll/clkout1]',
    'create_generated_clock -name hdmi_forward -source [get_pins u_pll/clkout0] -divide_by 1 -invert [get_ports pix_clk]',
    # Initial external budget, to be checked against the board and receiver.
    'set_output_delay -clock [get_clocks hdmi_forward] -max 2.0 [get_ports {r_out[*] g_out[*] b_out[*] hs_out vs_out de_out}]',
    'set_output_delay -clock [get_clocks hdmi_forward] -min 0.5 [get_ports {r_out[*] g_out[*] b_out[*] hs_out vs_out de_out}]',
]
(out/'candidate.fdc').write_text('\n'.join(lines)+'\n', encoding='utf-8')
(out/'build.tcl').write_text('''set_arch -family Logos2 -device PG2L100H -speedgrade -6 -package FBG676
foreach src [glob source/*.v] {add_design $src}
add_constraint candidate.fdc
compile -top_module hdmi_colorbar_top
synthesize -ads -selected_syn_tool_opt 2
dev_map
place
route
route_optimize
report_timing
gen_bit_stream -scbv {High Voltage}
''', encoding='utf-8')
with (out/'candidate-pins.csv').open('w', newline='', encoding='utf-8') as f:
    writer = csv.writer(f)
    writer.writerow(['signal', 'reference_pin'])
    writer.writerows(sorted(pins.items()))
(out/'reference-manifest.json').write_text(json.dumps({
    'status': 'CANDIDATE - confirm board model, 27MHz clock, MS7210, pin map before download',
    'input_mhz': 27, 'pixel_mhz': 74.25, 'pll_vco_mhz': 1039.5, 'cfg_mhz': 1039.5/104,
    'pll_change': 'ODIV0 28 -> 14, STATIC_DUTY0 28 -> 14, other settings retained',
    'external_delay_budget_ns': {'max': 2.0, 'min': 0.5}, 'source_sha256': files,
}, ensure_ascii=False, indent=2), encoding='utf-8')
print(f'Prepared candidate: {out}; {len(pins)} reference pins; 27MHz -> 74.25MHz')
