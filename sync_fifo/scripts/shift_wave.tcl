# Record the interface for checking FWFT visibility and occupancy.
set dut /sync_fifo_shift_tb/dut
foreach name {clk rst wr_en rd_en} {
    add_wave $dut/$name
}
foreach name {wr_data rd_data count} {
    add_wave -radix unsigned $dut/$name
}
foreach name {full empty} {
    add_wave $dut/$name
}
run all
save_wave_config fifo_shift_sim.wcfg
quit
