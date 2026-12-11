add wave -noupdate -divider {axi_skid_tb}
add wave -position insertpoint sim:/axis_norm2_tb/*
add wave -noupdate -divider {dut_inst}
add wave -position insertpoint sim:/axis_norm2_tb/dut_inst/*
config wave -signalnamewidth 1