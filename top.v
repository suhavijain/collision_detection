module top(
    input  clk, reset,
    input  rx,
    output signed [15:0] dist_cm,
    output signed [15:0] ttc_x100,
    output [1:0] warning,
    output valid
);
    wire [7:0] rx_byte;
    wire       rx_done_tick;

    // 2-flop synchronizer: rx comes from the radar, asynchronous to clk
    reg rx_meta, rx_sync;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_meta <= 1'b1;          // UART idle level is 1
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    uart_rx ur (
        .clk(clk), .reset(reset), .rx(rx_sync),
        .rx_done_tick(rx_done_tick), .data_rx(rx_byte)
    );

    wire signed [15:0] p_data;
    wire               p_valid;
    wire               p_line;

    ASCII_parser ap (
        .clk(clk), .reset(reset),
        .data_in(rx_byte), .rx_valid(rx_done_tick),
        .data_out(p_data), .data_valid(p_valid), .line_start(p_line)
    );

    wire signed [15:0] m_dist, m_azi, m_vel;
    wire               ml_start;

    para_mem pm (
        .clk(clk), .reset(reset),
        .line_start(p_line), .data_valid(p_valid), .data_in(p_data),
        .distance(m_dist), .azimuth_angle(m_azi), .rel_velocity(m_vel),
        .ml_start(ml_start)
    );

    collision_top #(.N_DIST(511), .N_TTC(257), .N_WARN(335)) ct (
        .clk(clk), .reset(reset), .start(ml_start),
        .distance(m_dist), .azimuth(m_azi), .velocity(m_vel),
        .valid(valid), .dist_x100(dist_cm), .ttc_x100(ttc_x100), .warning(warning)
    );
endmodule
