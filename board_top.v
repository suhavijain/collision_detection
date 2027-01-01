// Board-level top. Set THIS as the synthesis top (not 'top').
// Ports to constrain in the XDC: clk, rst_btn, rx, sw[1:0], led[15:0], led_target,
//                                led_safe, led_danger, led_critical
// sw = 00 -> distance (cm)   01 -> TTC (x100 s)   10 -> warning level   11 -> LEDs off
module board_top #(
    parameter RST_ACTIVE_LOW = 0,           // 0: button reads 1 when pressed (EDGE Artix 7 centre button)
    parameter WINDOW_CLKS    = 10_000_000,  // hold window (200 ms @ 50 MHz core clock)
    parameter DIV2           = 0,           // 0: board clock is already 50 MHz (EDGE Artix 7); 1: 100 MHz board -> divide by 2
    parameter HOLD_LAST      = 1            // 1: LEDs keep the last radar point (bench testing); 0: use alert_ctrl (clears when no target)
)(
    input  clk,
    input  rst_btn,
    input  rx,                              // radar TX -> FPGA RX (3.3 V, common GND)
    input  [1:0] sw,                        // output select switches
    output reg [15:0] led,                  // shows the selected value (binary)
    output led_target,
    output led_safe,                        // warning 0          -> safe
    output led_danger,                      // warning 1          -> danger
    output led_critical                     // warning 2 (and 3)  -> critical
);
    // ---------------- 50 MHz core clock (uart_rx is built for 50 MHz) ----------------
    wire clk_core;
    generate
        if (DIV2) begin : g_div
            reg clk50 = 1'b0;
            always @(posedge clk) clk50 <= ~clk50;
            BUFG u_bufg (.I(clk50), .O(clk_core));
        end else begin : g_nodiv
            assign clk_core = clk;
        end
    endgenerate

    wire rst;
    reset_gen #(.ACTIVE_LOW(RST_ACTIVE_LOW)) u_rst (.clk(clk_core), .btn(rst_btn), .rst(rst));

    wire signed [15:0] dist, ttc;
    wire        [1:0]  warn;
    wire               valid;

    top core (
        .clk(clk_core), .reset(rst), .rx(rx),
        .dist_cm(dist), .ttc_x100(ttc), .warning(warn), .valid(valid)
    );

    wire        [1:0]  w_hold;
    wire signed [15:0] d_hold, t_hold;       // ready for a display later

    alert_ctrl #(.WINDOW_CLKS(WINDOW_CLKS)) u_alert (
        .clk(clk_core), .reset(rst), .valid(valid),
        .dist_in(dist), .ttc_in(ttc), .warn_in(warn),
        .buzzer(), .target(led_target),          // buzzer not used
        .warn_out(w_hold), .dist_out(d_hold), .ttc_out(t_hold)
    );

    // ---------------- hold the last valid point (bench testing) ----------------
    reg signed [15:0] last_d, last_t;
    reg        [1:0]  last_w;
    always @(posedge clk_core or posedge rst) begin
        if (rst) begin
            last_d <= 16'sd0; last_t <= 16'sd0; last_w <= 2'd0;
        end else if (valid) begin
            last_d <= dist; last_t <= ttc; last_w <= warn;
        end
    end

    wire signed [15:0] d_show = HOLD_LAST ? last_d : d_hold;
    wire signed [15:0] t_show = HOLD_LAST ? last_t : t_hold;
    wire        [1:0]  w_show = HOLD_LAST ? last_w : w_hold;

    // ---------------- 3 warning LEDs (one-hot) ----------------
    // Follows the same level as the sw=10 view, so it obeys HOLD_LAST too.
    assign led_safe     = (w_show == 2'd0);
    assign led_danger   = (w_show == 2'd1);
    assign led_critical = (w_show[1]);       // levels 2 and 3

    // ---------------- output select ----------------
    // 00 -> distance, 01 -> ttc, 10 -> warning, 11 -> off
    // (HOLD_LAST = 1: last radar point stays on the LEDs after the radar stops)
    always @(*) begin
        case (sw)
            2'b00:   led = d_show;
            2'b01:   led = t_show;
            2'b10:   led = {14'd0, w_show};
            default: led = 16'd0;
        endcase
    end
endmodule

// Power-up reset + button synchronizer. rst is active-high, held ~1.3 ms after power-up/release.
module reset_gen #(parameter ACTIVE_LOW = 1)(
    input  clk, btn,
    output rst
);
    reg [1:0]  s   = 2'b11;
    reg [15:0] cnt = 16'd0;                  // FPGA init value -> reset is held after configuration
    wire pressed = ACTIVE_LOW ? ~s[1] : s[1];
    always @(posedge clk) begin
        s <= {s[0], btn};
        if (pressed)         cnt <= 16'd0;
        else if (~&cnt)      cnt <= cnt + 16'd1;
    end
    assign rst = ~&cnt;
endmodule
