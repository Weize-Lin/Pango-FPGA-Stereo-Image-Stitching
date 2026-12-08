onerror {quit -code 1 -force}
onbreak {}
vlib work
vmap work work
vlog -sv ../rtl/*.v tb_stereo.sv tb_capture_timing.sv tb_fifo.sv tb_stream.sv tb_pattern.sv tb_frame_slots.sv
vsim work.tb_stereo
onfinish stop
run -all
quit -sim
vsim work.tb_capture_timing
onfinish stop
run -all
quit -sim
vsim work.tb_fifo
onfinish stop
run -all
quit -sim
vsim work.tb_stream
onfinish stop
run -all
quit -sim
vsim work.tb_pattern
onfinish stop
run -all
quit -sim
vsim work.tb_frame_slots
onfinish stop
run -all
quit -code 0 -force
