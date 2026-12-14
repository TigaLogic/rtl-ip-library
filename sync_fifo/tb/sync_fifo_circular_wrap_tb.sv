`timescale 1ns/1ps

module sync_fifo_circular_wrap_tb #(
    parameter integer DATA_WIDTH = 8
);
    typedef logic [DATA_WIDTH-1:0] word_t;
    localparam word_t TOP_BIT_WORD = word_t'(1) << (DATA_WIDTH - 1);

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic wr_en = 1'b0;
    logic rd_en = 1'b0;
    word_t din = '0;
    word_t dout, count_dout;
    logic full, empty, count_full, count_empty;

    sync_fifo_circular_wrap #(.DATA_WIDTH(DATA_WIDTH)) dut (.*);
    sync_fifo_circular_count #(.DATA_WIDTH(DATA_WIDTH)) count_fifo (
        .clk, .rst, .wr_en, .rd_en, .din,
        .dout(count_dout), .full(count_full), .empty(count_empty)
    );

    always #5 clk = ~clk;

    task automatic check_state(input logic [2:0] expected_wr, expected_rd);
        if ({full, empty, dout} !== {count_full, count_empty, count_dout})
            $fatal(1, "%0t: expected full/empty/dout=%b/%b/%0d, got %b/%b/%0d",
                   $time, count_full, count_empty, count_dout, full, empty, dout);
        if ({dut.wr_ptr, dut.rd_ptr} !== {expected_wr, expected_rd})
            $fatal(1, "%0t: expected write/read pointers %b/%b, got %b/%b",
                   $time, expected_wr, expected_rd, dut.wr_ptr, dut.rd_ptr);
    endtask

    task automatic cycle(input bit reset, write_request, read_request,
                         input word_t data = '0);
        logic [2:0] next_wr, next_rd;
        logic [DATA_WIDTH+1:0] previous_outputs;

        @(negedge clk);
        previous_outputs = {full, empty, dout};
        next_wr = reset ? 3'd0 : dut.wr_ptr + 3'(write_request && !count_full);
        next_rd = reset ? 3'd0 : dut.rd_ptr + 3'(read_request && !count_empty);
        {rst, wr_en, rd_en, din} = {reset, write_request, read_request, data};
        #1;
        if ({full, empty, dout} !== previous_outputs)
            $fatal(1, "%0t: flags or registered output changed before the rising edge", $time);

        @(posedge clk);
        #1;
        check_state(next_wr, next_rd);
    endtask

    initial begin
        #50000;
        $fatal(1, "Simulation watchdog expired");
    end

    initial begin
        $timeformat(-9, 0, " ns", 0);
        @(posedge clk);
        #1;
        check_state(3'd0, 3'd0);

        // Keep the initial fill and drain easy to compare in the waveform.
        for (int word_value = 1; word_value <= 5; word_value++)
            cycle(0, 1, 0, word_t'(word_value));
        repeat (5) cycle(0, 0, 1);
        $display("PASS fill, blocked write, drain, and blocked read");

        // Every reachable pointer pair is defined by the read pointer and occupancy.
        for (int read_position = 0; read_position < 8; read_position++) begin
            for (int occupancy = 0; occupancy <= 4; occupancy++) begin
                for (int requests = 0; requests < 4; requests++) begin
                    cycle(1, 0, 0);
                    for (int i = 0; i < read_position; i++) begin
                        cycle(0, 1, 0, word_t'(160 + i));
                        cycle(0, 0, 1);
                    end
                    for (int i = 0; i < occupancy; i++)
                        cycle(0, 1, 0, word_t'(32 + i));

                    check_state(3'(read_position + occupancy), 3'(read_position));
                    cycle(0, requests[1], requests[0], word_t'(254));
                    repeat (4) cycle(0, 0, 1);
                end
            end
        end
        $display("PASS 160 pointer/occupancy/request combinations");

        cycle(0, 1, 0, '1);
        cycle(1, 1, 1, TOP_BIT_WORD);
        cycle(0, 0, 1);
        $display("PASS synchronous reset with pending requests");

        cycle(0, 1, 0, TOP_BIT_WORD);
        cycle(0, 0, 1);
        if ((dout !== TOP_BIT_WORD) || (count_dout !== TOP_BIT_WORD))
            $fatal(1, "DATA_WIDTH=%0d: expected highest data bit on readback", DATA_WIDTH);
        $display("PASS DATA_WIDTH=%0d highest data bit readback", DATA_WIDTH);

        $display("ALL TESTS PASSED");
        $finish;
    end
endmodule
