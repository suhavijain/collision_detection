`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 14.11.2026 23:48:05
// Design Name: 
// Module Name: ASCII_parser
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module ASCII_parser(
    input                    clk,
    input                    reset,
    input                    rx_valid,
    input      [7:0]         data_in,
    output reg signed [15:0] data_out,
    output reg               data_valid,
    output reg               line_start   // 1-clock pulse at end of every text line (LF)
);

    localparam [7:0] sign_equal = 8'b0011_1101; // '='
    localparam [7:0] minus      = 8'b0010_1101; // '-'
    localparam [7:0] R          = 8'b0101_0010; // 'R'
    localparam [7:0] A          = 8'b0100_0001; // 'A'
    localparam [7:0] E          = 8'b0100_0101; // 'E'
    localparam [7:0] LF         = 8'h0A;        // line feed

    localparam [1:0] IDLE = 2'b00, START = 2'b01, WORK = 2'b10, VSTART = 2'b11;

    reg [1:0]  state_reg;
    reg [13:0] acc;
    reg        neg;
    reg        got_digit;
    reg        key_is_e;   // current field belongs to 'E' (elevation, not stored)

    wire is_digit = (data_in[7:4] == 4'b0011) && (data_in[3:0] <= 4'd9);
    wire is_key   = (data_in == R) || (data_in == A) || (data_in == E);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state_reg  <= IDLE;
            acc        <= 14'd0;
            neg        <= 1'b0;
            got_digit  <= 1'b0;
            key_is_e   <= 1'b0;
            data_out   <= 16'sd0;
            data_valid <= 1'b0;
            line_start <= 1'b0;
        end else begin
            data_valid <= 1'b0;
            line_start <= 1'b0;

            if (rx_valid) begin
                if (data_in == LF) begin        // end of line: resync parser and para_mem
                    state_reg  <= IDLE;
                    line_start <= 1'b1;
                end else
                case (state_reg)
                    IDLE: if (is_key) begin
                        key_is_e  <= (data_in == E);
                        state_reg <= START;
                    end

                    START: begin
                        if (data_in == sign_equal) begin
                            acc       <= 14'd0;
                            neg       <= 1'b0;
                            got_digit <= 1'b0;
                            state_reg <= WORK;
                        end else if (!is_key)       // letter again: keep waiting
                            state_reg <= IDLE;
                    end

                    WORK: begin
                        if (data_in == minus && !got_digit && !neg)
                            neg <= 1'b1;
                        else if (is_digit) begin
                            acc       <= (acc << 3) + (acc << 1) + data_in[3:0];
                            got_digit <= 1'b1;
                        end else begin
                            if (key_is_e) begin     // E value is skipped; velocity follows
                                state_reg <= got_digit ? VSTART : IDLE;
                            end else begin
                                if (got_digit) begin    // skip empty fields
                                    data_out   <= neg ? -$signed({2'b00, acc})
                                                      :  $signed({2'b00, acc});
                                    data_valid <= 1'b1;
                                end
                                state_reg <= IDLE;
                            end
                        end
                    end

                    // untagged field after E: "-125cm/s" -> velocity
                    VSTART: begin
                        if (data_in == minus) begin
                            acc       <= 14'd0;
                            neg       <= 1'b1;
                            got_digit <= 1'b0;
                            key_is_e  <= 1'b0;
                            state_reg <= WORK;
                        end else if (is_digit) begin
                            acc       <= {10'd0, data_in[3:0]};
                            neg       <= 1'b0;
                            got_digit <= 1'b1;
                            key_is_e  <= 1'b0;
                            state_reg <= WORK;
                        end else if (is_key)        // new line started: give up
                            state_reg <= IDLE;
                        // else (space etc.): keep waiting
                    end

                    default: state_reg <= IDLE;
                endcase
            end
        end
    end
endmodule