# What was replaced, and why

This folder contains the corrected HW5 group code. The baseline is the actual Gradescope group submission reviewed on November 30, 2026. The original Ex19/Ex20 folders are retained for comparison.

## 1. A2D_test.sv: connect the trigger

Before:

```systemverilog
.nxt(nxt)
```

After:

```systemverilog
.nxt(full)
```

The original `nxt` wire was undeclared and undriven. The interface saw Z instead of a conversion request. Simulation of the submitted wrapper produced no SPI transfers after the timer overflow.

## 2. A2D_test.sv: replace the timer block

Before:

```systemverilog
always_ff @(posedge clk) begin
    if (!rst_n) begin
        bit_cnt <= 19'd0;
    end else begin
        if (bit_cnt == {19{1'b1}}) begin
            full <= 1'b1;
            bit_cnt <= 19'd0;
        end else begin
            bit_cnt <= bit_cnt + 1;
        end
    end
end
```

After:

```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        bit_cnt <= 19'd0;
        full <= 1'b0;
    end else begin
        bit_cnt <= bit_cnt + 19'd1;
        full <= &bit_cnt;
    end
end
```

Originally `full` was never reset or cleared. The replacement resets it and generates a one-clock pulse every 2^19 clocks. Counter overflow wraps naturally.

## 3. piezo_drv.sv: reverse note durations too

Change only the `batt_low` branches:

| State | Note being loaded | Before | After |
|---|---|---|---|
| NOTE1 | E7 | `note_dur = EIGHTH;` | `note_dur = SIXTEENTH;` |
| NOTE2 | G7 | `note_dur = HALF;` | `note_dur = DOTTED;` |

The low-battery sequence now reverses both the notes and the rhythm: G7/HALF, E7/SIXTEENTH, G7/DOTTED, E7/EIGHTH, C7/EIGHTH, G6/EIGHTH.

## 4. piezo_drv.sv: overspeed bypasses WAIT_3

Before, WAIT_3 checked `~tmr_3sec_done` first and stayed there even if `too_fast` was asserted. After, it checks `too_fast` first and loads G6/EIGHTH into NOTE1. Only when overspeed is absent does it check whether the repeat timer is still running.

The exact replacement block is in piezo_drv.sv and the complete line-by-line patch is in EXACT_CHANGES.diff.

## 5. piezo_drv.sv: new overspeed-entry override

Added a register to remember the preceding overspeed input:

```systemverilog
logic too_fast_q;
always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) too_fast_q <= 1'b0;
    else too_fast_q <= too_fast;
```

Added after the FSM's `endcase`, inside `always_comb`:

```systemverilog
if (too_fast && !too_fast_q) begin
    note_freq = G6;
    note_dur = EIGHTH;
    ld_note = 1'b1;
    ld_tmr = 1'b0;
    nxt_state = NOTE1;
end
```

This detects assertion of overspeed and starts the warning at G6 from any current state. While overspeed stays asserted, the existing NOTE1/NOTE2/NOTE3 sequence repeats. Update the FSM diagram to show this highest-priority transition.

## 6. piezo_drv.sv: asynchronous reset

Before:

```systemverilog
always_ff @(posedge clk) begin
```

After:

```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
```

Applied to the existing piezo sequential blocks, retaining their reset branches. Exercise 19 specifies asynchronous reset. Misleading frequency comments were also corrected, and `default_nettype wire` is restored at the end of the file.

## 7. Replace the two testbenches

| File | Before | After |
|---|---|---|
| A2D_Intf_tb.sv | Continuous nxt, no result checks, reset/input changes on rising edges | One-clock requests on falling edges; 12 checked conversions across all four channels; frame count, retained outputs and timeout |
| piezo_drv_tb.sv | Only normal operation enabled; other phases commented out | 22 checks of note frequency/duration, normal and reversed melodies, repeat wait, overspeed transitions/priority and asynchronous reset |

The new ADC testbench module is named `A2D_Intf_tb`; select that top in the simulator.

## 8. A2D support SPI controller

The supplied SPI_main.sv is the previously tested Ex20 controller. Its input port was renamed from `wt_data` to `wrt_data` to match the submitted A2D_Intf instance. It avoids the repository controller's blocking assignments to clock/front-porch signals in clocked blocks, which caused schedule-sensitive channel results during retesting.

Use this controller for the A2D setup in this folder. Check instance port names before using it elsewhere; an inertial interface may expect `wt_data`.

## 9. Added board-wrapper regression

A2D_test_tb.sv checks two actual 19-bit timer periods, confirms one-clock triggers, checks four SPI frames, and verifies the first two captured ADC values. It is additional verification, not a required replacement for A2D_Intf_tb.sv.

## Retained behavior and verification

A2D_Intf.sv, piezoTest.sv and the two inertial-integrator files retain their submitted behavior. Support models are included to make the checks reproducible. See README.md for ModelSim compile/run commands and TEST_RESULTS.txt for the actual local Icarus results.

Passing checks: 12 ADC conversions; two board-wrapper timer periods; 22 piezo note checks; original integrator testbench. This is simulation verification, not a new FPGA demo. Gradescope was not changed.
