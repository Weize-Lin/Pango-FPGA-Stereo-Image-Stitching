set_arch -family Logos2 -device PG2L200H -speedgrade -6 -package FBB676
add_design {source/traffic_light_core.v}
add_design {source/traffic_light_top.v}
add_design {source/traffic_light_module3.v}
add_constraint {source/traffic_light_module3.fdc}
compile -top_module traffic_light_module3
synthesize -ads -selected_syn_tool_opt 2
dev_map
place
route
route_optimize
report_timing
gen_bit_stream -scbv {High Voltage}
