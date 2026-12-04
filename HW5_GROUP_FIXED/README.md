# HW5 group corrections

These are complete source files prepared from the actual submitted group HDL. The original submission and GitHub repository have not been changed.

## Replace these four submitted files

| File | Change |
|---|---|
| A2D_test.sv | Reset and pulse full; connect .nxt(full). |
| A2D_Intf_tb.sv | Replace the stimulus-only bench with a 12-conversion check. Module name is now A2D_Intf_tb. |
| piezo_drv.sv | Correct backwards durations; let overspeed bypass WAIT_3; restart G6 on overspeed assertion from any state; asynchronous reset. |
| piezo_drv_tb.sv | Exercise normal/reversed tunes, exact note durations, repeat wait, overspeed priority and asynchronous reset. |

EXACT_CHANGES.diff shows every line changed relative to the original submitted source, with normalised line endings.

## A2D simulation dependency

Use the supplied SPI_main.sv for the A2D tests. It is the previously tested Ex20 controller, with its input port renamed from wt_data to wrt_data to match the submitted A2D_Intf instance. The repository controller uses blocking clock/front-porch assignments in clocked blocks; the retest produced different ADC channel results with different testbench elaborations. The supplied controller avoids those clocked blocking assignments.

This SPI_main copy is for this A2D setup. Do not replace a different project's shared SPI_main without checking its instance port names. In particular, a separate inertial interface may expect wt_data instead of wrt_data.

The support folder contains the existing ADC models, reset synchronizer and pushbutton release detector needed to reproduce these checks. A2D_test_tb.sv is an additional board-wrapper regression, not a replacement for the required interface testbench.

## Files whose behavior was retained

A2D_Intf.sv, piezoTest.sv, inertial_integrator.sv and inertial_integrator_tb.sv are included for convenience. Their behavior was not changed. The integrator passed its original testbench.

## Exact repairs to explain

1. A2D_test used an undriven implicit nxt wire. Connect the interface request to full.
2. full must be zero on reset and default low between overflows. The free-running 19-bit counter wraps naturally; full <= &bit_cnt makes a one-clock pulse every 2^19 clocks.
3. Backwards melody durations must reverse too. The first three backwards notes must be G7/HALF, E7/SIXTEENTH and G7/DOTTED.
4. WAIT_3 must check too_fast before waiting for its timer. In addition, detect a new overspeed assertion and load G6/NOTE1 from any current state. The original NOTE1->NOTE2->NOTE3 loop then continues while too_fast remains high.
5. Exercise 19 specifies asynchronous reset; the corrected piezo sequential blocks include negedge rst_n.
6. Test all modes and transitions. The old piezo bench had most input phases commented out, and the old ADC bench did not compare expected outputs.

## Linux ModelSim commands

Run from this directory. Compile the support models before the source that sets default_nettype none:

```tcl
vlib work
vlog -sv support/SPI_ADC128S.sv support/ADC128S.sv support/PB_release.sv support/rst_synch.sv SPI_main.sv A2D_test.sv A2D_test_tb.sv A2D_Intf_tb.sv A2D_Intf.sv piezo_drv.sv piezo_drv_tb.sv piezoTest.sv inertial_integrator.sv inertial_integrator_tb.sv

vsim -t 1ns -voptargs=+acc work.A2D_Intf_tb
add wave -r sim:/A2D_Intf_tb/*
run -all
```

Expected: PASS: A2D interface, 12 conversions, all four channels and retained outputs.

Run the other tests separately:

```tcl
quit -sim
vsim -t 1ns -voptargs=+acc work.A2D_test_tb
run -all

quit -sim
vsim -t 1ns -voptargs=+acc work.piezo_drv_tb
add wave -r sim:/piezo_drv_tb/*
run -all
```

The piezo test runs about 107 ms of simulated time. The board wrapper test runs about 21 ms. Both can take longer at the GUI than the core ADC test.

## Verification and submission limits

Local Icarus checks pass: 12 A2D conversions across all four channels; two real board-wrapper timer periods, one-clock triggers and ADC values; 22 piezo note checks, normal/reversed durations, repeat wait, overspeed entry and priority, differential outputs, and asynchronous reset. piezoTest also compiles with the corrected driver and existing reset synchronizer.

These are simulation results, not a fresh FPGA demo or a ModelSim run. Review the changes together, update the piezo FSM diagram for overspeed transitions, and regenerate the affected simulation proof before deciding on a group resubmission. No upload or resubmission was performed.
