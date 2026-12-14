`timescale 1ns/1ps

module sync_fifo_circular_count #(
    parameter integer DATA_WIDTH = 8,
    localparam integer PORT_WIDTH = (DATA_WIDTH > 0) ? DATA_WIDTH : 1
) (
    input  logic                  clk,
    input  logic                  rst,
    input  logic                  wr_en,
    input  logic                  rd_en,
    input  logic [PORT_WIDTH-1:0]  din,
    output logic [PORT_WIDTH-1:0]  dout,
    output logic                  full,
    output logic                  empty
);
    if (DATA_WIDTH <= 0) begin : g_invalid
        initial $fatal(1, "FIFO_CONFIG_ERROR DATA_WIDTH=%0d", DATA_WIDTH);
    end

    logic [PORT_WIDTH-1:0] mem [0:3];
    logic [1:0] wr_ptr;
    logic [1:0] rd_ptr;
    logic [2:0] count;
    logic push;
    logic pop;

    // Each request is accepted using occupancy before the clock edge.
    assign full  = (count == 3'd4);
    assign empty = (count == 3'd0);
    assign push  = wr_en && !full;
    assign pop   = rd_en && !empty;

    always_ff @(posedge clk) begin
        if (rst) begin
            wr_ptr <= 2'd0;
            rd_ptr <= 2'd0;
            count  <= 3'd0;
            dout   <= '0;
        end else begin
            // The two-bit pointers wrap naturally from three to zero.
            if (push) begin
                mem[wr_ptr] <= din;
                wr_ptr      <= wr_ptr + 2'd1;
            end

            // Keep the previous registered output whenever no read is accepted.
            if (pop) begin
                dout   <= mem[rd_ptr];
                rd_ptr <= rd_ptr + 2'd1;
            end

            case ({push, pop})
                2'b10: count <= count + 3'd1;
                2'b01: count <= count - 3'd1;
                default: ; // Hold for idle or simultaneous acceptance.
            endcase
        end
    end
endmodule
