`timescale 1ns/1ps

module async_fifo #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH = 8,
    localparam integer DW = (DATA_WIDTH > 0) ? DATA_WIDTH : 1
)(
    input  logic          wr_clk,
    input  logic          wr_rst_n,
    input  logic          wr_en,
    input  logic [DW-1:0] wr_data,
    output logic          full,

    input  logic          rd_clk,
    input  logic          rd_rst_n,
    input  logic          rd_en,
    output logic [DW-1:0] rd_data,
    output logic          rd_valid,
    output logic          empty
);

    // 1. Parameter checks and storage.
    localparam VALID_DEPTH = (DEPTH >= 4) &&
                             ((DEPTH & (DEPTH - 1)) == 0);
    localparam integer MEM_DEPTH = VALID_DEPTH ? DEPTH : 4;
    localparam integer ADDR_WIDTH = $clog2(MEM_DEPTH);
    localparam integer PTR_WIDTH = ADDR_WIDTH + 1;

    initial begin
        if (DATA_WIDTH <= 0)
            $fatal(1, "DATA_WIDTH must be positive");
        if (!VALID_DEPTH)
            $fatal(1, "DEPTH must be a power of two and at least 4");
    end

    logic [DW-1:0] mem [0:MEM_DEPTH-1];

    // 2. Internal signals.
    logic wr_reset_n, rd_reset_n;
    logic push, pop;
    logic [PTR_WIDTH-1:0] wbin, wbin_next, wgray, wgray_next;
    logic [PTR_WIDTH-1:0] rbin, rbin_next, rgray, rgray_next;
    logic full_next, empty_next;
    logic [DW-1:0] rd_mem_data;
    logic rd_data_seen;

    // 3. Reset synchronizers: asynchronous assertion,
    //    synchronous deassertion in each local clock domain.
    (* ASYNC_REG = "TRUE" *) logic [1:0] wr_rst_sync;
    (* ASYNC_REG = "TRUE" *) logic [1:0] rd_rst_sync;

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin
        if (!wr_rst_n)
            wr_rst_sync <= 2'b00;
        else
            wr_rst_sync <= {wr_rst_sync[0], 1'b1};
    end

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin
        if (!rd_rst_n)
            rd_rst_sync <= 2'b00;
        else
            rd_rst_sync <= {rd_rst_sync[0], 1'b1};
    end

    assign wr_reset_n = wr_rst_sync[1];
    assign rd_reset_n = rd_rst_sync[1];

    // Transfers are accepted only out of local reset.
    // The environment must coordinate both resets and wait for
    // both domains to initialize before requesting transfers.
    assign push = wr_reset_n && wr_en && !full;
    assign pop  = rd_reset_n && rd_en && !empty;

    // 4. Simple dual-port memory with independent clocks.
    // Do not reset the memory array or its raw read register.
    always_ff @(posedge wr_clk) begin
        if (push)
            mem[wbin[ADDR_WIDTH-1:0]] <= wr_data;
    end

    always_ff @(posedge rd_clk) begin
        if (pop)
            rd_mem_data <= mem[rbin[ADDR_WIDTH-1:0]];
    end

    // Mask uninitialized memory output until the first accepted read.
    // This also gives rd_data the specified zero value during reset.
    always_ff @(posedge rd_clk or negedge rd_reset_n) begin
        if (!rd_reset_n) begin
            rd_valid     <= 1'b0;
            rd_data_seen <= 1'b0;
        end else begin
            rd_valid     <= pop;
            rd_data_seen <= rd_data_seen | pop;
        end
    end

    assign rd_data = rd_data_seen ? rd_mem_data : '0;

    // 5. Binary and registered Gray pointers.
    assign wbin_next  = wbin + PTR_WIDTH'(push);
    assign wgray_next = (wbin_next >> 1) ^ wbin_next;
    assign rbin_next  = rbin + PTR_WIDTH'(pop);
    assign rgray_next = (rbin_next >> 1) ^ rbin_next;

    always_ff @(posedge wr_clk or negedge wr_reset_n) begin
        if (!wr_reset_n) begin
            wbin  <= '0;
            wgray <= '0;
        end else begin
            wbin  <= wbin_next;
            wgray <= wgray_next;
        end
    end

    always_ff @(posedge rd_clk or negedge rd_reset_n) begin
        if (!rd_reset_n) begin
            rbin  <= '0;
            rgray <= '0;
        end else begin
            rbin  <= rbin_next;
            rgray <= rgray_next;
        end
    end

    // 6. Synchronize Gray pointers, never binary pointers.
    (* ASYNC_REG = "TRUE" *) logic [PTR_WIDTH-1:0] wq1_rgray;
    (* ASYNC_REG = "TRUE" *) logic [PTR_WIDTH-1:0] wq2_rgray;
    (* ASYNC_REG = "TRUE" *) logic [PTR_WIDTH-1:0] rq1_wgray;
    (* ASYNC_REG = "TRUE" *) logic [PTR_WIDTH-1:0] rq2_wgray;

    always_ff @(posedge wr_clk or negedge wr_reset_n) begin
        if (!wr_reset_n) begin
            wq1_rgray <= '0;
            wq2_rgray <= '0;
        end else begin
            wq1_rgray <= rgray;
            wq2_rgray <= wq1_rgray;
        end
    end

    always_ff @(posedge rd_clk or negedge rd_reset_n) begin
        if (!rd_reset_n) begin
            rq1_wgray <= '0;
            rq2_wgray <= '0;
        end else begin
            rq1_wgray <= wgray;
            rq2_wgray <= rq1_wgray;
        end
    end

    // 7. Registered local full and empty flags.
    assign full_next = (wgray_next == {
        ~wq2_rgray[PTR_WIDTH-1:PTR_WIDTH-2],
         wq2_rgray[PTR_WIDTH-3:0]
    });

    assign empty_next = (rgray_next == rq2_wgray);

    always_ff @(posedge wr_clk or negedge wr_reset_n) begin
        if (!wr_reset_n)
            full <= 1'b0;
        else
            full <= full_next;
    end

    always_ff @(posedge rd_clk or negedge rd_reset_n) begin
        if (!rd_reset_n)
            empty <= 1'b1;
        else
            empty <= empty_next;
    end

endmodule
