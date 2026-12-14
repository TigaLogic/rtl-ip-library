set dut /sync_fifo_circular_wrap_tb/dut
foreach name {clk rst wr_en rd_en} {
    add_wave $dut/$name
}
foreach name {din dout} {
    add_wave -radix unsigned $dut/$name
}
foreach name {full empty push pop} {
    add_wave $dut/$name
}
foreach name {wr_ptr rd_ptr} {
    add_wave -radix bin $dut/$name
}
foreach name {wr_addr rd_addr} {
    add_wave -radix unsigned $dut/$name
}
run all
save_wave_config fifo_wrap_sim.wcfg
quit
