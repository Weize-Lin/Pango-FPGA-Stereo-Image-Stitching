set_arch -family Logos2 -device PG2L100H -speedgrade -6 -package FBG676
foreach src [glob rtl/*.v] {add_design $src}
add_constraint constraints/pixel.fdc
compile -top_module stereo_pattern_top
synthesize -ads -selected_syn_tool_opt 2
