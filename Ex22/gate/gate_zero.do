# After synthesis, run from Ex22/gate:
# printf 'do gate_zero.do\n' | mentor-run vsim -c
onerror {quit -code 1}
if {![file exists modelsim.ini]} {vmap -c}
if {![file isdirectory work]} {vlib work}
set cells [file join $env(HOME) ece551 SAED32_lib_RVT]
if {![file isdirectory $cells]} {
    set cells /userspace/jhsiao5/ece551/public/SAED32_lib_RVT
}
if {![file isdirectory $cells]} {
    puts stderr "ERROR: SAED32 simulation library missing at $cells"
    quit -code 1
}
vmap SAED32_lib_RVT $cells
vlog -sv ../Segway_retry.vg segway_gate_smoke.sv
vsim -t 1ps +notimingchecks +delay_mode_zero -L SAED32_lib_RVT work.segway_gate_smoke
run -all
quit -f
