module para_mem(
    input clk, reset,
    input line_start,                        // from the parser
    input data_valid,                        // from the parser
    input signed [15:0] data_in,             // from the parser (data_out)

    output signed [15:0] distance,
    output signed [15:0] azimuth_angle,
    output signed [15:0] rel_velocity,
    output reg ml_start                      // pulse: all three values stored
);
    reg signed [15:0] data_mem [0:2];
    reg [1:0] state_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            state_reg  <= 2'd0;
            ml_start   <= 1'b0;
            data_mem[0] <= 16'sd0;
            data_mem[1] <= 16'sd0;
            data_mem[2] <= 16'sd0;
        end else begin
            ml_start <= 1'b0;
            if (line_start)
                state_reg <= 2'd0;                    // new line: start at slot 0
            else if (data_valid) begin
                data_mem[state_reg] <= data_in;
                if (state_reg == 2'd2) begin
                    state_reg <= 2'd0;
                    ml_start  <= 1'b1;                // third value stored
                end else
                    state_reg <= state_reg + 2'd1;
            end
        end
    end

    assign distance      = data_mem[0];
    assign azimuth_angle = data_mem[1];
    assign rel_velocity  = data_mem[2];
endmodule