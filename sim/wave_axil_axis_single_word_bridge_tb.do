add wave -noupdate -divider {=====================}
add wave -noupdate -divider {         TB          }
add wave -noupdate -divider {=====================}

add wave -noupdate -divider {axi_lite_interconnect_tb}
add wave -position insertpoint sim:/axil_axis_single_word_bridge_tb/*

add wave -noupdate -divider {=====================}
add wave -noupdate -divider {         DUT         }
add wave -noupdate -divider {=====================}

add wave -noupdate -divider {axil_axis_single_word_bridge_inst}
add wave -position insertpoint sim:/axil_axis_single_word_bridge_tb/axil_axis_single_word_bridge_inst/*