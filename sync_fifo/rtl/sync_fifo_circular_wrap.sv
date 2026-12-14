`timescale 1ns/1ps

module sync_fifo_circular_wrap #(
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
    // Each pointer holds one wrap bit above the two address bits.
    logic [2:0] wr_ptr, rd_ptr;
    logic [1:0] wr_addr, rd_addr;
    logic push, pop;

    assign wr_addr = wr_ptr[1:0];
    assign rd_addr = rd_ptr[1:0];
    assign full    = (wr_addr == rd_addr) && (wr_ptr[2] != rd_ptr[2]);
    assign empty   = (wr_ptr == rd_ptr);
    assign push    = wr_en && !full;
    assign pop     = rd_en && !empty;

    always_ff @(posedge clk) begin
        if (rst) begin
            wr_ptr <= 3'd0;
            rd_ptr <= 3'd0;
            dout   <= '0;
        end else begin
            // The address wraps from 3 to 0 as the upper bit toggles.
            if (push) begin
                mem[wr_addr] <= din;
                wr_ptr       <= wr_ptr + 3'd1;
            end

            if (pop) begin
                dout   <= mem[rd_addr];
                rd_ptr <= rd_ptr + 3'd1;
            end
        end
    end
endmodule
