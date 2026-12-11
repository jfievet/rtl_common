add wave -noupdate -divider {axi_skid_tb}
add wave -position insertpoint sim:/axi_skid_tb/*
add wave -noupdate -divider {axi_skid_inst}
add wave -position insertpoint sim:/axi_skid_tb/axi_skid_inst/*
config wave -signalnamewidth 1