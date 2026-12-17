`timescale 1ns/1ps

module async_fifo_tb;
    localparam integer DATA_WIDTH = 8;
    localparam integer DEPTH = 8;
    localparam integer PTR_WIDTH = $clog2(DEPTH) + 1;

    typedef logic [DATA_WIDTH-1:0] data_t;

    logic wr_clk = 0, rd_clk = 0;
    logic wr_rst_n = 1, rd_rst_n = 1;
    logic wr_en = 0, rd_en = 0;
    data_t wr_data = '0, rd_data;
    logic full, empty, rd_valid;

    time wr_half_period = 5;
    time rd_half_period = 7;

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .wr_clk(wr_clk), .wr_rst_n(wr_rst_n),
        .wr_en(wr_en), .wr_data(wr_data), .full(full),
        .rd_clk(rd_clk), .rd_rst_n(rd_rst_n),
        .rd_en(rd_en), .rd_data(rd_data),
        .rd_valid(rd_valid), .empty(empty)
    );

    // Independent clocks. With integer-ns half-periods, the 250 ps
    // offset ensures that write and read rising edges never coincide.
    initial forever #(wr_half_period) wr_clk = ~wr_clk;
    initial begin
        #0.25;
        forever #(rd_half_period) rd_clk = ~rd_clk;
    end

    // Reference queue and coverage counters.
    // The two monitors access the queue on noncoincident clock edges.
    data_t expected_q[$];
    bit monitor_enable = 0;
    int n_writes = 0, n_reads = 0;
    int blocked_writes = 0, blocked_reads = 0;

    // Write monitor: sample acceptance BEFORE the DUT's NBA updates.
    always @(posedge wr_clk) begin : monitor_write
        bit accepted;
        logic [PTR_WIDTH-1:0] old_ptr;

        if (monitor_enable) begin
            if (full !== 1'b0 && full !== 1'b1)
                $fatal(1, "Unknown full flag at %0t", $time);

            accepted = wr_en && !full;
            old_ptr = dut.wbin;

            if (accepted) begin
                if (expected_q.size() >= DEPTH)
                    $fatal(1, "Accepted write when model FIFO is full");
                expected_q.push_back(wr_data);
                n_writes++;
            end else if (wr_en && full) begin
                blocked_writes++;
            end

            // Sample registered results after the NBA region.
            #1ps;
            if (dut.wbin !== (old_ptr + PTR_WIDTH'(accepted)))
                $fatal(1, "Write pointer update error at %0t", $time);
            if (dut.wgray !== ((dut.wbin >> 1) ^ dut.wbin))
                $fatal(1, "Write Gray pointer mismatch at %0t", $time);
        end
    end

    // Read monitor: independently predict the word and rd_valid.
    always @(posedge rd_clk) begin : monitor_read
        bit accepted;
        data_t expected_data, old_data;
        logic [PTR_WIDTH-1:0] old_ptr;

        if (monitor_enable) begin
            if (empty !== 1'b0 && empty !== 1'b1)
                $fatal(1, "Unknown empty flag at %0t", $time);

            accepted = rd_en && !empty;
            old_ptr = dut.rbin;
            old_data = rd_data;

            if (accepted) begin
                if (expected_q.size() == 0)
                    $fatal(1, "Accepted read when model FIFO is empty");
                expected_data = expected_q.pop_front();
                n_reads++;
            end else if (rd_en && empty) begin
                blocked_reads++;
            end

            #1ps;
            if (rd_valid !== accepted)
                $fatal(1, "rd_valid mismatch at %0t", $time);

            if (accepted) begin
                if (rd_data !== expected_data)
                    $fatal(1, "Data mismatch at %0t: expected=%h actual=%h",
                           $time, expected_data, rd_data);
            end else if (rd_data !== old_data) begin
                $fatal(1, "rd_data changed without an accepted read");
            end

            if (dut.rbin !== (old_ptr + PTR_WIDTH'(accepted)))
                $fatal(1, "Read pointer update error at %0t", $time);
            if (dut.rgray !== ((dut.rbin >> 1) ^ dut.rbin))
                $fatal(1, "Read Gray pointer mismatch at %0t", $time);
        end
    end

    // Both clock domains must be reset together. Only call while
    // stimulus is stopped; outstanding FIFO data is discarded.
    task automatic reset_fifo(input time w_half, input time r_half);
        monitor_enable = 0;
        wr_en = 0;
        rd_en = 0;
        wr_data = '0;
        #1;
        wr_rst_n = 0;
        rd_rst_n = 0;
        wr_half_period = w_half;
        rd_half_period = r_half;
        expected_q.delete();
        n_writes = 0;
        n_reads = 0;
        blocked_writes = 0;
        blocked_reads = 0;

        // Reset must assert without waiting for a clock edge.
        #1ps;
        if (full !== 1'b0 || empty !== 1'b1 ||
            rd_valid !== 1'b0 || rd_data !== '0)
            $fatal(1, "Asynchronous reset assertion failed");

        repeat (4) @(negedge wr_clk);
        repeat (4) @(negedge rd_clk);

        if (full !== 1'b0 || empty !== 1'b1 ||
            rd_valid !== 1'b0 || rd_data !== '0 ||
            dut.wbin !== '0 || dut.rbin !== '0)
            $fatal(1, "Reset state mismatch");

        // Release away from clock edges and wait for both domains.
        #1ps;
        wr_rst_n = 1;
        rd_rst_n = 1;
        repeat (4) @(negedge wr_clk);
        repeat (4) @(negedge rd_clk);

        if (full !== 1'b0 || empty !== 1'b1 ||
            rd_valid !== 1'b0 || rd_data !== '0)
            $fatal(1, "Post-reset state mismatch");

        monitor_enable = 1;
    endtask

    // Drive stimulus at falling edges; DUT samples rising edges.
    // These tasks issue requests, not necessarily accepted transfers.
    task automatic write_attempts(input int count, input int base);
        for (int i = 0; i < count; i++) begin
            @(negedge wr_clk);
            wr_en = 1;
            wr_data = data_t'(base + i);
        end
        @(negedge wr_clk);
        wr_en = 0;
    endtask

    task automatic read_attempts(input int count);
        for (int i = 0; i < count; i++) begin
            @(negedge rd_clk);
            rd_en = 1;
        end
        @(negedge rd_clk);
        rd_en = 0;
    endtask

    // With both sides idle, allow pointer synchronizers and registered
    // flags to catch up. Never equate flags with instant global occupancy
    // during ongoing concurrent traffic.
    task automatic settle_flags();
        repeat (4) @(negedge wr_clk);
        repeat (4) @(negedge rd_clk);
    endtask

    task automatic drain_and_check();
        int remaining;
        // Writer is stopped, so its last pointer can reach the reader.
        repeat (4) @(negedge rd_clk);
        remaining = expected_q.size();
        read_attempts(remaining);
        settle_flags();

        if (expected_q.size() != 0 || n_writes != n_reads ||
            empty !== 1'b1 || full !== 1'b0 || rd_valid !== 1'b0)
            $fatal(1, "Drain failed: queue=%0d writes=%0d reads=%0d",
                   expected_q.size(), n_writes, n_reads);
    endtask

    task automatic random_writer(input int cycles);
        for (int i = 0; i < cycles; i++) begin
            @(negedge wr_clk);
            wr_en = ($urandom_range(99, 0) < 70);
            wr_data = data_t'($urandom());
        end
        @(negedge wr_clk);
        wr_en = 0;
    endtask

    task automatic random_reader(input int cycles);
        for (int i = 0; i < cycles; i++) begin
            @(negedge rd_clk);
            rd_en = ($urandom_range(99, 0) < 60);
        end
        @(negedge rd_clk);
        rd_en = 0;
    endtask

    // Directed and randomized test cases.
    initial begin : run_tests
        int before_writes, before_reads, before_blocked;

        // TC01: reset.
        reset_fifo(5, 7);
        $display("[PASS] TC01: reset");

        // TC02: ordinary FIFO operation.
        write_attempts(3, 1);
        if (n_writes != 3)
            $fatal(1, "Expected three successful writes");
        drain_and_check();
        if (n_reads != 3)
            $fatal(1, "Expected three successful reads");
        $display("[PASS] TC02: basic write/read");

        // TC03: DEPTH usable words (not DEPTH-1).
        before_writes = n_writes;
        write_attempts(DEPTH, 16);
        if (full !== 1'b1 || expected_q.size() != DEPTH ||
            n_writes != before_writes + DEPTH)
            $fatal(1, "FIFO did not fill to its specified capacity");
        $display("[PASS] TC03: full");

        // TC05: extra writes must not corrupt queued data.
        before_writes = n_writes;
        before_blocked = blocked_writes;
        write_attempts(3, 200);
        if (full !== 1'b1 || n_writes != before_writes ||
            blocked_writes != before_blocked + 3)
            $fatal(1, "Overflow protection failed");
        $display("[PASS] TC05: overflow protection");

        // TC04: all valid words must drain in the correct order.
        drain_and_check();
        $display("[PASS] TC04: empty");

        // TC06: empty reads must not advance the read pointer.
        before_reads = n_reads;
        before_blocked = blocked_reads;
        read_attempts(3);
        if (empty !== 1'b1 || rd_valid !== 1'b0 ||
            n_reads != before_reads ||
            blocked_reads != before_blocked + 3)
            $fatal(1, "Underflow protection failed");
        $display("[PASS] TC06: underflow protection");

        // TC07: repeat without reset to wrap addresses and pointers.
        before_writes = n_writes;
        for (int round = 0; round < 4; round++) begin
            write_attempts(DEPTH, 32 + round * DEPTH);
            if (full !== 1'b1 || expected_q.size() != DEPTH)
                $fatal(1, "Unexpected capacity after pointer wrap");
            drain_and_check();
        end
        if (n_writes != before_writes + 4 * DEPTH)
            $fatal(1, "Insufficient successful wraparound transfers");
        $display("[PASS] TC07: multiple pointer wraps");

        // TC01 extension: coordinated reset discards unread data.
        write_attempts(2, 240);
        if (expected_q.size() != 2)
            $fatal(1, "Reset-with-data setup failed");
        settle_flags();
        if (empty !== 1'b0)
            $fatal(1, "Reset-with-data FIFO was unexpectedly empty");

        // TC08: faster writer (125 MHz) than reader (~55.56 MHz).
        reset_fifo(4, 9);
        $display("[PASS] TC01 extension: coordinated reset with unread data");
        fork
            write_attempts(12 * DEPTH, 100);
            read_attempts(16 * DEPTH);
        join
        drain_and_check();
        if (n_writes <= DEPTH || blocked_writes == 0)
            $fatal(1, "Faster-writer scenario did not exercise backpressure");
        $display("[PASS] TC08: writer faster, accepted=%0d blocked=%0d",
                 n_writes, blocked_writes);

        // TC09: faster reader (125 MHz) than writer (~55.56 MHz).
        reset_fifo(9, 4);
        fork
            write_attempts(12 * DEPTH, 180);
            read_attempts(16 * DEPTH);
        join
        drain_and_check();
        if (n_reads <= DEPTH || blocked_reads == 0)
            $fatal(1, "Faster-reader scenario did not exercise empty reads");
        $display("[PASS] TC09: reader faster, accepted=%0d blocked=%0d",
                 n_reads, blocked_reads);

        // TC10: random requests and payloads in both domains.
        reset_fifo(5, 7);
        fork
            random_writer(400);
            random_reader(400);
        join
        drain_and_check();
        if (n_writes <= 2 * DEPTH)
            $fatal(1, "Insufficient random transfer coverage");
        $display("[PASS] TC10: random traffic, writes=%0d reads=%0d",
                 n_writes, n_reads);

        $display("ALL ASYNC FIFO TESTS PASSED");
        $finish;
    end

    // Fail rather than hang if a test fails to make progress.
    initial begin
        #1000000;
        $fatal(1, "Testbench watchdog timeout");
    end
endmodule
