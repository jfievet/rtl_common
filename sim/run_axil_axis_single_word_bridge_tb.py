from pathlib import Path                                  
from vunit import VUnit                                  
                                  
ROOT = Path(__file__).parent / "../"     
                                  
# Call Vunit addons
VU = VUnit.from_argv()
VU.add_vhdl_builtins()

# Source files                                
LIB = VU.add_library("lib")
LIB.add_source_files( ROOT / "src" / "axil_axis_single_word_bridge.vhd")

#Libraries
LIB.add_source_files( ROOT / "tb" / "axi_tb_pkg.vhd")
LIB.add_source_files( ROOT / "tb" / "axil_axis_single_word_bridge_tb.vhd")

# Modelsim options
VU.set_sim_option('modelsim.init_files.after_load', [str(ROOT / 'sim' / 'wave_axil_axis_single_word_bridge_tb.do')])
VU.set_sim_option('modelsim.vsim_flags', ["-voptargs=\"+acc\""])

VU.main()