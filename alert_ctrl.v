// Turns the per-point results of the ML core into something a buzzer / display can use.
//  - keeps the MOST DANGEROUS point (highest warning, then closest) seen in the last window
//  - raises instantly, drops after the window(s) with no points  -> no stuck alarm
//  - drives a buzzer pattern: level1 = slow beep, level2 = fast beep, level3 = continuous
module alert_ctrl #(
    parameter WINDOW_CLKS    = 10_000_000, // 200 ms at 50 MHz. Set >= radar frame period
    parameter PASSIVE_BUZZER = 0           // 0: active buzzer (DC on/off), 1: passive (adds ~3 kHz tone)
)(
    input  clk, reset,
    input  valid,                          // 1-clock pulse from top (one per point)
    input  signed [15:0] dist_in,
    input  signed [15:0] ttc_in,
    input  [1:0]         warn_in,

    output reg           buzzer,
    output reg           target,           // 1 = a target was seen recently
    output reg [1:0]     warn_out,         // held warning level (use for LEDs)
    output reg signed [15:0] dist_out,     // distance of the held target (for display later)
    output reg signed [15:0] ttc_out       // ttc x100 of the held target (for display later)
);
    // ---------------- window timer ----------------
    reg [31:0] wcnt;
    wire tick = (wcnt == WINDOW_CLKS - 1);
    always @(posedge clk or posedge reset) begin
        if (reset)     wcnt <= 32'd0;
        else if (tick) wcnt <= 32'd0;
        else           wcnt <= wcnt + 32'd1;
    end

    // ---------------- best point of the current window ----------------
    reg                a_have;
    reg [1:0]          a_w;
    reg signed [15:0]  a_d, a_t;
    wire a_have_n = a_have & ~tick;        // window just restarted -> nothing held
    wire better   = !a_have_n || (warn_in > a_w) || (warn_in == a_w && dist_in <= a_d);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            a_have <= 1'b0; a_w <= 2'd0; a_d <= 16'sd0; a_t <= 16'sd0;
            target <= 1'b0; warn_out <= 2'd0; dist_out <= 16'sd0; ttc_out <= 16'sd0;
        end else begin
            // end of window: show the best point of the window that just ended, or clear
            if (tick) begin
                a_have <= 1'b0;
                if (a_have) begin
                    target <= 1'b1; warn_out <= a_w; dist_out <= a_d; ttc_out <= a_t;
                end else begin
                    target <= 1'b0; warn_out <= 2'd0; dist_out <= 16'sd0; ttc_out <= 16'sd0;
                end
            end
            // new point (later assignments win if it coincides with tick)
            if (valid) begin
                if (better) begin
                    a_have <= 1'b1; a_w <= warn_in; a_d <= dist_in; a_t <= ttc_in;
                end
                if (!target || warn_in > warn_out) begin   // escalate immediately
                    target <= 1'b1; warn_out <= warn_in; dist_out <= dist_in; ttc_out <= ttc_in;
                end
            end
        end
    end

    // ---------------- buzzer ----------------
    reg [31:0] bcnt;
    always @(posedge clk or posedge reset) begin
        if (reset) bcnt <= 32'd0;
        else       bcnt <= bcnt + 32'd1;
    end

    reg pat;
    always @(*) begin
        case (warn_out)
            2'd0:    pat = 1'b0;           // safe: silent
            2'd1:    pat = bcnt[24];       // ~1.5 Hz beep @50 MHz
            2'd2:    pat = bcnt[22];       // ~6 Hz beep   @50 MHz
            default: pat = 1'b1;           // 3: continuous
        endcase
    end
    wire tone = (PASSIVE_BUZZER != 0) ? bcnt[13] : 1'b1;   // ~3 kHz for passive buzzers

    always @(posedge clk or posedge reset) begin
        if (reset) buzzer <= 1'b0;
        else       buzzer <= target & pat & tone;
    end
endmodule