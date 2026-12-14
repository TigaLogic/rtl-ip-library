`timescale 1ns/1ps

module sync_fifo_shift #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH = 4,
    // Keep invalid configurations small enough to report the intended error.
    localparam VALID_DEPTH = (DEPTH > 0) && (DEPTH < 32'sh7fff_ffff),
    localparam integer PORT_WIDTH = (DATA_WIDTH > 0) ? DATA_WIDTH : 1,
    localparam integer COUNT_WIDTH = VALID_DEPTH ? $clog2(DEPTH + 1) : 1
) (
    input  logic                  clk,
    input  logic                  rst,
    input  logic                  wr_en,
    input  logic [PORT_WIDTH-1:0]  wr_data,
    input  logic                  rd_en,
    output logic [PORT_WIDTH-1:0]  rd_data,
    output logic                  full,
    output logic                  empty,
    output logic [COUNT_WIDTH-1:0] count
);
    if ((DATA_WIDTH <= 0) || !VALID_DEPTH) begin : g_invalid
        initial $fatal(1, "FIFO_CONFIG_ERROR DATA_WIDTH=%0d DEPTH=%0d", DATA_WIDTH, DEPTH);
    end else begin : g_fifo
        localparam [COUNT_WIDTH-1:0] CAPACITY = DEPTH[COUNT_WIDTH-1:0];
        logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];
        logic wr_fire, rd_fire;

        assign full    = (count == CAPACITY);
        assign empty   = (count == '0);
        assign wr_fire = !rst && wr_en && !full;
        assign rd_fire = !rst && rd_en && !empty;

        // Newest at index zero, oldest at the end of the valid prefix.
        assign rd_data = empty ? '0 : mem[count - 1'b1];

        always_ff @(posedge clk) begin
            if (wr_fire) begin : shift_on_write
                integer i;
                mem[0] <= wr_data;
                for (i = 1; i < DEPTH; i++) begin
                    mem[i] <= mem[i-1];
                end
            end
        end

        always_ff @(posedge clk) begin
            if (rst) begin
                count <= '0;
            end else begin
                case ({wr_fire, rd_fire})
                    2'b10: count <= count + 1'b1;
                    2'b01: count <= count - 1'b1;
                    default: ; // Hold for idle or simultaneous acceptance.
                endcase
            end
        end
    end
endmodule
