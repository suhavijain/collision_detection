module ml_code #(
    parameter N = 512,
    parameter F_LEAF  = "dt_warning_leaf.mem",
    parameter F_FEAT  = "dt_warning_feat.mem",
    parameter F_THR   = "dt_warning_thr.mem",
    parameter F_LEFT  = "dt_warning_left.mem",
    parameter F_RIGHT = "dt_warning_right.mem")(

    input  clk, reset,
    input  start,
    input  signed [15:0] distance,           // cm
    input  signed [15:0] azimuth,            // degrees x100
    input  signed [15:0] velocity,           // cm/s
    output reg done,                         // 1-clock pulse
    output reg signed [15:0] result
);
    localparam IDLE = 2'd0, WALK = 2'd1, DONE = 2'd2;
    reg [1:0] state;
    reg [8:0] node;

    // the five columns of the node table (files have 4 hex digits = 16 bits)
    reg        [15:0] leaf_rom  [0:N-1];
    reg        [15:0] feat_rom  [0:N-1];
    reg signed [15:0] thr_rom   [0:N-1];
    reg        [15:0] left_rom  [0:N-1];
    reg        [15:0] right_rom [0:N-1];

    initial begin
        $readmemh(F_LEAF,  leaf_rom);
        $readmemh(F_FEAT,  feat_rom);
        $readmemh(F_THR,   thr_rom);
        $readmemh(F_LEFT,  left_rom);
        $readmemh(F_RIGHT, right_rom);
    end

    reg signed [15:0] x;
    wire [1:0] f = feat_rom[node][1:0];
    always @(*) begin
        case (f)
            2'd0:    x = distance;
            2'd1:    x = azimuth;
            default: x = velocity;
        endcase
    end

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            state  <= IDLE;
            node   <= 9'd0;
            done   <= 1'b0;
            result <= 16'sd0;
        end else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    if (start) begin
                        node  <= 9'd0;
                        state <= WALK;
                    end
                end
                WALK: begin
                    if (leaf_rom[node][0]) begin
                        result <= thr_rom[node];
                        state  <= DONE;
                    end
                    else if (x <= thr_rom[node])
                        node <= left_rom[node][8:0];
                    else
                        node <= right_rom[node][8:0];
                end
                DONE: begin
                    done  <= 1'b1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule