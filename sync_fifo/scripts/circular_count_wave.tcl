# Log DUT signals before running and save a reusable waveform view.
set dut /sync_fifo_circular_count_tb/dut
foreach name {clk rst wr_en rd_en} {
    add_wave $dut/$name
}
foreach name {din dout} {
    add_wave -radix unsigned $dut/$name
}
foreach name {full empty push pop} {
    add_wave $dut/$name
}
foreach name {wr_ptr rd_ptr count mem} {
    add_wave -radix unsigned $dut/$name
}
run all
save_wave_config fifo_sim.wcfg
quit
