module sync_fifo_shift_tb #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 4
);
    timeunit 1ns;
    timeprecision 1ps;

    localparam int COUNT_WIDTH = $clog2(DEPTH + 1);
    typedef logic [DATA_WIDTH-1:0] word_t;
    typedef logic [COUNT_WIDTH-1:0] count_t;

    logic clk = 0;
    logic rst = 1;
    logic wr_en = 0;
    logic rd_en = 0;
    word_t wr_data = '0;
    wire [DATA_WIDTH-1:0] rd_data;
    wire full, empty;
    wire [COUNT_WIDTH-1:0] count;

    sync_fifo_shift #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) dut (.*);

    always #5 clk = ~clk;

    word_t queue[$];
    string test_name, case_id;
    int unsigned seed = 1;
    int unsigned rng_state;
    int random_cycles = 10000;
    int cycle = 0, writes = 0, reads = 0, discarded = 0;
    bit initialized;

    bit [3:0] occupancy_requests [0:DEPTH];
    bit [3:0] reset_requests [0:2]; // Empty, interior, full.
    bit [3:0] accepted_pairs, transitions;
    bit [4:0] pattern_coverage;
    int fill_drains = 0;

    task automatic fail(input string phase, input string message);
        $display("Reference queue, oldest first (%0d entries):", queue.size());
        for (int i = 0; i < queue.size(); i++)
            $display("  [%0d] %h", i, queue[i]);
        $fatal(1,
            "%s W=%0d D=%0d seed=%0d cycle=%0d %s %s rst=%b wr=%b rd=%b data=%h: %s",
            test_name, DATA_WIDTH, DEPTH, seed, cycle, case_id, phase,
            rst, wr_en, rd_en, wr_data, message);
    endtask

    task automatic check_outputs(input string phase);
        int n;
        word_t head;
        n = queue.size();
        head = '0;
        if (n != 0)
            head = queue[0];

        if (n < 0 || n > DEPTH || count !== count_t'(n) ||
            full !== (n == DEPTH) || empty !== (n == 0) || rd_data !== head)
            fail(phase, $sformatf("expected count/full/empty/head=%0d/%b/%b/%h, got %0d/%b/%b/%h",
                                  n, n == DEPTH, n == 0, head, count, full, empty, rd_data));

        if (writes != reads + discarded + n)
            fail(phase, "queue accounting mismatch");
    endtask

    // One driven cycle. Capture before nonblocking assignments and check again
    // after they and the combinational outputs have settled.
    task automatic step(input bit reset, input bit write_req, input bit read_req,
                        input word_t data = '0);
        int n, next_n, reset_class;
        bit take_write, take_read;
        word_t consumed;
        // Drive the startup reset at time zero so the first edge is checked.
        if (initialized)
            @(negedge clk);
        rst = reset;
        wr_en = write_req;
        rd_en = read_req;
        wr_data = data;

        #1;
        if (initialized)
            check_outputs("before rising edge");

        @(posedge clk);
        cycle++;
        n = queue.size();
        take_write = !rst && wr_en && n < DEPTH;
        take_read = !rst && rd_en && n > 0;
        if (rst) begin
            if (initialized) begin
                reset_class = (n == 0) ? 0 : ((n == DEPTH) ? 2 : 1);
                reset_requests[reset_class] |= 4'b0001 << {wr_en, rd_en};
            end
            discarded += n;
            queue.delete();
            initialized = 1;
        end else begin
            occupancy_requests[n] |= 4'b0001 << {wr_en, rd_en};
            accepted_pairs[{take_write, take_read}] = 1;
            if (take_read) begin
                consumed = queue[0];
                if (rd_data !== consumed)
                    fail("at rising edge", $sformatf("expected consumed %h, got %h", consumed, rd_data));
                consumed = queue.pop_front();
                reads++;
            end
            if (take_write) begin
                queue.push_back(wr_data);
                writes++;
            end

            next_n = queue.size();
            transitions[0] |= (n == 0 && next_n > 0);
            transitions[1] |= (n > 0 && next_n == 0);
            transitions[2] |= (n < DEPTH && next_n == DEPTH);
            transitions[3] |= (n == DEPTH && next_n < DEPTH);
        end
        #1;
        check_outputs("after rising edge");
    endtask

    task automatic fill_to(input int entries);
        step(1, 0, 0);
        for (int i = 0; i < entries; i++)
            step(0, 1, 0, word_t'(i + 1));
    endtask

    task automatic drain;
        repeat (queue.size())
            step(0, 0, 1);
        step(0, 0, 1);
        step(0, 0, 0);
    endtask

    task automatic check_coverage;
        for (int n = 0; n <= DEPTH; n++)
            if (occupancy_requests[n] !== 4'b1111)
                fail("coverage", $sformatf("occupancy %0d request bins: %b", n, occupancy_requests[n]));
        if (accepted_pairs !== ((DEPTH == 1) ? 4'b0111 : 4'b1111) ||
            transitions !== 4'b1111 ||
            reset_requests[0] !== 4'b1111 || reset_requests[2] !== 4'b1111 ||
            (DEPTH > 1 && reset_requests[1] !== 4'b1111) ||
            pattern_coverage !== 5'b11111 || fill_drains < 3)
            fail("coverage", $sformatf("accept=%b transitions=%b reset=%b/%b/%b patterns=%b fill_drains=%0d",
                accepted_pairs, transitions, reset_requests[0], reset_requests[1],
                reset_requests[2], pattern_coverage, fill_drains));

        $display("COVERAGE PASS occupancy/request=%0d accepted_pairs=%0d transitions=4 reset/request=%0d patterns=5 fill_drains=%0d",
                 4 * (DEPTH + 1), DEPTH == 1 ? 3 : 4, DEPTH == 1 ? 8 : 12, fill_drains);
        if (DEPTH == 1)
            $display("COVERAGE N/A interior reset and dual acceptance at depth one");
        if (DATA_WIDTH == 1)
            $display("COVERAGE NOTE width-one pattern categories share values");
    endtask

    task automatic directed;
        word_t alternating, patterns [0:4];

        if (DATA_WIDTH == 8 && DEPTH == 4) begin
            case_id = "D01";
            fill_to(4);
            step(0, 1, 0, word_t'(5));
            step(0, 0, 0);
            drain();
            $display("PASS %s", case_id);
        end else $display("N/A D01 (default configuration only)");

        case_id = "D02";
        for (int pair = 0; pair < 4; pair++) begin
            repeat (2) step(1, pair[1], pair[0], '1);
            step(0, 0, 0);
        end
        $display("PASS %s", case_id);

        case_id = "D03";
        step(1, 0, 0);
        step(0, 0, 0);
        repeat (4) step(0, 0, 1);
        $display("PASS %s", case_id);

        case_id = "D04";
        step(0, 1, 0, '1);
        step(0, 0, 1);
        $display("PASS %s", case_id);

        case_id = "D05";
        repeat (3) begin
            fill_to(DEPTH);
            for (int i = 0; i < 3; i++)
                step(0, 1, 0, word_t'(i));
            drain();
            fill_drains++;
        end
        $display("PASS %s", case_id);

        case_id = "D06";
        fill_to(1);
        step(0, 0, 0);
        for (int i = 1; i < DEPTH; i++)
            step(0, 1, 0, word_t'(i + 1));
        drain();
        $display("PASS %s", case_id);

        case_id = "D07";
        fill_to(0);
        step(0, 1, 1, '1);
        drain();
        fill_to(DEPTH);
        step(0, 1, 1, '0);
        drain();
        $display("PASS %s", case_id);

        if (DEPTH > 1) begin
            case_id = "D08";
            for (int n = 1; n < DEPTH; n++) begin
                fill_to(n);
                step(0, 1, 1, '0);
                drain();
            end
            $display("PASS %s", case_id);
        end else $display("N/A D08 (depth one)");

        case_id = "D09";
        fill_to(0);
        for (int i = 0; i < 4 * DEPTH + 4; i++)
            step(0, 1, 1, word_t'(i >> 1));
        drain();
        $display("PASS %s", case_id);

        case_id = "D10";
        for (int n = 0; n <= DEPTH; n++) begin
            for (int pair = 0; pair < 4; pair++) begin
                fill_to(n);
                step(1, pair[1], pair[0], '1);
                step(0, 1, 0, '0);
                drain();
            end
        end
        $display("PASS %s", case_id);

        case_id = "D11";
        for (int i = 0; i < DATA_WIDTH; i++)
            alternating[i] = i[0];
        patterns[0] = '0;
        patterns[1] = '1;
        patterns[2] = alternating;
        patterns[3] = ~alternating;
        patterns[4] = word_t'(3);
        for (int i = 0; i < 5; i++) begin
            step(0, 1, 0, patterns[i]);
            step(0, 0, 1);
            pattern_coverage[i] = 1;
        end
        for (int i = 0; i < 2 * DEPTH + 2; i++) begin
            step(0, 1, 0, word_t'(i));
            step(0, 0, 1);
        end
        $display("PASS %s", case_id);

        case_id = "D12";
        for (int n = 0; n <= DEPTH; n++) begin
            for (int pair = 0; pair < 4; pair++) begin
                fill_to(n);
                step(0, pair[1], pair[0], '0);
                drain();
            end
        end
        $display("PASS %s", case_id);
        check_coverage();
    endtask

    // Local xorshift32 sequence. The seed determines stimulus across simulator runs.
    function automatic int unsigned next_random();
        rng_state ^= rng_state << 13;
        rng_state ^= rng_state >> 17;
        rng_state ^= rng_state << 5;
        return rng_state;
    endfunction

    function automatic word_t random_word();
        int unsigned chunk;
        for (int i = 0; i < DATA_WIDTH; i++) begin
            if (i % 32 == 0)
                chunk = next_random();
            random_word[i] = chunk[i % 32];
        end
    endfunction

    task automatic randomized;
        int phase, write_quarters, read_quarters, burst;
        bit write_req, read_req;
        word_t data;
        case_id = "random";
        rng_state = (seed == 0) ? 32'h6d2b79f5 : seed;
        step(1, 0, 0);
        for (int i = 0; i < random_cycles; i++) begin
            phase = i / (random_cycles / 4);
            case (phase)
                0: begin write_quarters = 2; read_quarters = 2; end
                1: begin write_quarters = 3; read_quarters = 1; end
                2: begin write_quarters = 1; read_quarters = 3; end
                default: begin write_quarters = 4; read_quarters = 4; end
            endcase
            if (next_random() % 200 == 0) begin
                burst = 1 + int'(next_random() % 3);
                repeat (burst) begin
                    write_req = (next_random() % 2 == 1);
                    read_req = (next_random() % 2 == 1);
                    data = random_word();
                    step(1, write_req, read_req, data);
                end
            end
            write_req = (next_random() % 4 < write_quarters);
            read_req = (next_random() % 4 < read_quarters);
            data = random_word();
            step(0, write_req, read_req, data);
        end
        drain();
    endtask

    initial begin
        repeat (100_000 + 100 * DEPTH) @(posedge clk);
        fail("watchdog", "cycle limit reached");
    end

    initial begin
        if (!$value$plusargs("test=%s", test_name)) test_name = "directed";
        if (!$value$plusargs("seed=%d", seed)) seed = 1;
        if (!$value$plusargs("cycles=%d", random_cycles)) random_cycles = 10000;
        if ($bits(dut.count) != COUNT_WIDTH)
            fail("setup", "DUT count width mismatch");
        if ($bits(dut.wr_data) != DATA_WIDTH || $bits(dut.rd_data) != DATA_WIDTH)
            fail("setup", "DUT data width mismatch");

        if (test_name == "directed") begin
            random_cycles = 0;
            directed();
        end else if (test_name == "random") begin
            if (random_cycles < 4 || random_cycles % 4 != 0)
                fail("setup", "random cycles must be a positive multiple of four");
            randomized();
        end else begin
            fail("setup", "unknown test suite");
        end

        $display("PASS suite=%s W=%0d D=%0d seed=%0d normal_cycles=%0d checked_edges=%0d writes=%0d reads=%0d discarded=%0d",
                 test_name, DATA_WIDTH, DEPTH, seed,
                 random_cycles, cycle, writes, reads, discarded);
        $finish;
    end
endmodule
