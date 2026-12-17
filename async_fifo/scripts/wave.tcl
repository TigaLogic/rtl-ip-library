# Vivado XSim batch script. Run from a newly created simulation directory.
set dut /async_fifo_tb/dut

# Record DUT signal transitions from time zero into the WDB.
log_wave -r $dut

# Create a reusable waveform view with selected interface and CDC signals.
create_wave_config async_fifo

# Signals ordered by functional area, with appropriate display radices.
foreach {radix signals} {
    default  {wr_clk wr_rst_n wr_reset_n wr_rst_sync
              wr_en push full}
    hex      {wr_data}
    unsigned {wbin wbin_next}
    bin      {wgray wgray_next wq1_rgray wq2_rgray}
    default  {full_next rd_clk rd_rst_n rd_reset_n rd_rst_sync
              rd_en pop empty rd_valid}
    hex      {rd_data}
    unsigned {rbin rbin_next}
    bin      {rgray rgray_next rq1_wgray rq2_wgray}
    default  {empty_next}
} {
    foreach signal $signals {
        add_wave -radix $radix $dut/$signal
    }
}

# WCFG stores the view; WDB stores actual simulation signal transitions.
save_wave_config async_fifo.wcfg

# Testbench terminates with $finish or $fatal; a watchdog is included.
run all
quit
