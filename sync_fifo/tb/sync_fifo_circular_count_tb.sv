`timescale 1ns/1ps

module sync_fifo_circular_count_tb;
    logic clk = 1'b0;
    logic rst = 1'b1;
    logic wr_en = 1'b0;
    logic rd_en = 1'b0;
    logic [7:0] din = 8'd0;
    logic [7:0] dout;
    logic full;
    logic empty;

    sync_fifo_circular_count dut (
        .clk(clk),
        .rst(rst),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .din(din),
        .dout(dout),
        .full(full),
        .empty(empty)
    );

    always #5 clk = ~clk;

    string test_id;

    task automatic check_status(
        input logic expected_full,
        input logic expected_empty,
        input logic [7:0] expected_dout
    );
        if ({full, empty, dout} !== {expected_full, expected_empty, expected_dout})
            $fatal(1, "%s at %0t: expected full/empty/dout=%b/%b/%0d, got %b/%b/%0d",
                   test_id, $time, expected_full, expected_empty, expected_dout,
                   full, empty, dout);
    endtask

    task automatic cycle(
        input logic reset,
        input logic write_request,
        input logic read_request,
        input logic [7:0] data,
        input logic expected_full,
        input logic expected_empty,
        input logic [7:0] expected_dout
    );
        logic before_full;
        logic before_empty;
        logic [7:0] before_dout;

        @(negedge clk);
        {before_full, before_empty, before_dout} = {full, empty, dout};
        {rst, wr_en, rd_en, din} = {reset, write_request, read_request, data};

        // Inputs, including reset, cannot change the outputs before the edge.
        #1;
        check_status(before_full, before_empty, before_dout);

        @(posedge clk);
        #1; // Check once nonblocking assignments and flag updates have settled.
        check_status(expected_full, expected_empty, expected_dout);
    endtask

    task automatic write_word(
        input logic [7:0] data,
        input logic expected_full,
        input logic [7:0] held_dout
    );
        cycle(1'b0, 1'b1, 1'b0, data, expected_full, 1'b0, held_dout);
    endtask

    task automatic read_word(
        input logic [7:0] expected_dout,
        input logic expected_empty
    );
        cycle(1'b0, 1'b0, 1'b1, 8'd0, 1'b0, expected_empty, expected_dout);
    endtask

    initial begin
        #2000;
        $fatal(1, "Simulation watchdog expired during %s", test_id);
    end

    initial begin
        $timeformat(-9, 0, " ns", 0);
        test_id = "TC01";
        @(posedge clk);
        #1;
        check_status(1'b0, 1'b1, 8'd0);
        $display("PASS TC01: synchronous reset clears occupancy and output");

        test_id = "TC02";
        for (int word_value = 1; word_value <= 4; word_value++)
            write_word(8'(word_value), word_value == 4, 8'd0);
        $display("PASS TC02: accepted writes 1, 2, 3, 4");

        test_id = "TC03";
        check_status(1'b1, 1'b0, 8'd0);
        $display("PASS TC03: full after four writes");

        test_id = "TC04";
        write_word(8'd5, 1'b1, 8'd0);
        $display("PASS TC04: write 5 while full has no visible effect");

        test_id = "TC05";
        for (int word_value = 1; word_value <= 4; word_value++)
            read_word(8'(word_value), word_value == 4);
        $display("PASS TC05: observed read sequence 1, 2, 3, 4");

        test_id = "TC06";
        check_status(1'b0, 1'b1, 8'd4);
        $display("PASS TC06: empty after four reads");

        test_id = "TC07";
        read_word(8'd4, 1'b1);
        $display("PASS TC07: empty read holds previous output and flags");

        test_id = "TC08";
        write_word(8'd161, 1'b0, 8'd4);
        read_word(8'd161, 1'b1);
        $display("PASS TC08: storage reused after pointer wrap-around");

        test_id = "TC09";
        write_word(8'd10, 1'b0, 8'd161);
        write_word(8'd11, 1'b0, 8'd161);
        cycle(1'b0, 1'b1, 1'b1, 8'd12, 1'b0, 1'b0, 8'd10);
        read_word(8'd11, 1'b0);
        read_word(8'd12, 1'b1);
        $display("PASS TC09: simultaneous read/write preserves ordering and occupancy");

        test_id = "TC10";
        for (int word_value = 21; word_value <= 24; word_value++)
            write_word(8'(word_value), word_value == 24, 8'd12);
        cycle(1'b0, 1'b1, 1'b1, 8'd99, 1'b0, 1'b0, 8'd21);
        for (int word_value = 22; word_value <= 24; word_value++)
            read_word(8'(word_value), word_value == 24);
        $display("PASS TC10: simultaneous requests at full accept only the read");

        test_id = "TC11";
        cycle(1'b0, 1'b1, 1'b1, 8'd31, 1'b0, 1'b0, 8'd24);
        read_word(8'd31, 1'b1);
        $display("PASS TC11: simultaneous requests at empty accept only the write");

        test_id = "TC01 (reset under load)";
        write_word(8'd40, 1'b0, 8'd31);
        cycle(1'b1, 1'b1, 1'b1, 8'd99, 1'b0, 1'b1, 8'd0);
        read_word(8'd0, 1'b1);
        write_word(8'd42, 1'b0, 8'd0);
        read_word(8'd42, 1'b1);
        $display("Reset with pending requests also passed");

        $display("ALL TESTS PASSED");
        $finish;
    end
endmodule
