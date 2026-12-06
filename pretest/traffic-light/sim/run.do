onerror {quit -code 1 -force}
onbreak {quit -code 1 -force}
transcript file simulation.log
if {![file exists work]} {vlib work}
vmap work work
vlog -sv ../source/traffic_light_core.v ../source/traffic_light_top.v ../source/traffic_light_module3.v tb_traffic_light_module3.sv
vsim -voptargs=+acc work.tb_traffic_light_module3
log -r /*
run -all
quit -code 0 -force
