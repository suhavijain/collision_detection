module collision_top #(
    parameter N_DIST = 511,
    parameter N_TTC  = 257,
    parameter N_WARN = 335)(
    input clk, reset,
    input start,
    input signed [15:0] distance,            // cm
    input signed [15:0] azimuth,             // degrees x100
    input signed [15:0] velocity,            // cm/s
    output reg valid,
    output signed [15:0] dist_x100,          // really cm
    output signed [15:0] ttc_x100,           // seconds x100
    output [1:0] warning
);
    wire done_d, done_t, done_w;
    wire signed [15:0] res_w;

    ml_code #(.N(N_DIST),
        .F_LEAF ("dt_dist_leaf.mem"),
        .F_FEAT ("dt_dist_feat.mem"),
        .F_THR  ("dt_dist_thr.mem"),
        .F_LEFT ("dt_dist_left.mem"),
        .F_RIGHT("dt_dist_right.mem")
    ) u_dist (.clk(clk), .reset(reset), .start(start),
              .distance(distance), .azimuth(azimuth), .velocity(velocity),
              .done(done_d), .result(dist_x100));

    ml_code #(.N(N_TTC),
        .F_LEAF ("dt_ttc_leaf.mem"),
        .F_FEAT ("dt_ttc_feat.mem"),
        .F_THR  ("dt_ttc_thr.mem"),
        .F_LEFT ("dt_ttc_left.mem"),
        .F_RIGHT("dt_ttc_right.mem")
    ) u_ttc (.clk(clk), .reset(reset), .start(start),
             .distance(distance), .azimuth(azimuth), .velocity(velocity),
             .done(done_t), .result(ttc_x100));

    ml_code #(.N(N_WARN),
        .F_LEAF ("dt_warning_leaf.mem"),
        .F_FEAT ("dt_warning_feat.mem"),
        .F_THR  ("dt_warning_thr.mem"),
        .F_LEFT ("dt_warning_left.mem"),
        .F_RIGHT("dt_warning_right.mem")
    ) u_warn (.clk(clk), .reset(reset), .start(start),
              .distance(distance), .azimuth(azimuth), .velocity(velocity),
              .done(done_w), .result(res_w));

    assign warning = res_w[1:0];

    reg [2:0] got;
    reg       busy;
    wire [2:0] now = got | {done_w, done_t, done_d};

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            got   <= 3'b000;
            busy  <= 1'b0;
            valid <= 1'b0;
        end else begin
            valid <= 1'b0;
            if (start) begin
                got  <= 3'b000;
                busy <= 1'b1;
            end else if (busy) begin
                got <= now;
                if (now == 3'b111) begin
                    valid <= 1'b1;
                    busy  <= 1'b0;
                end
            end
        end
    end
endmodule