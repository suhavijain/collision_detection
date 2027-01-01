`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 29.08.2026 22:20:21
// Design Name: 
// Module Name: uart_rx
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


module uart_rx(
     input clk,reset,
     
     input rx,
     output reg rx_done_tick,
     output   [7:0]data_rx
    );
        localparam [1:0] idle = 2'b00 , reciever = 2'b01 , start = 2'b10 ,stop = 2'b11;
        reg [1:0] state_reg , state_next;
        reg [7:0] data_reg , data_next ;    
        reg [2:0] count_reg , count_next;  /// 0 to 7
        reg [12:0]baud_tick_reg ,baud_tick_next;
        parameter baud_count = 50000000/115200;   /// 
    
    always @(posedge clk , posedge reset )begin
            if(reset)begin 
                  state_reg        <= idle ;
                  count_reg        <= 3'b0    ;
                  baud_tick_reg    <= 13'b0    ;
                  data_reg         <= 8'b0    ;
            end
            else begin
                 state_reg         <= state_next;
                 count_reg         <= count_next;
                 data_reg          <= data_next;
                 baud_tick_reg     <= baud_tick_next;
            end  
      
    end 
    
    always @(*)begin 
                count_next         = count_reg;
                data_next          = data_reg;
                baud_tick_next     = baud_tick_reg;
                state_next         = state_reg;
                rx_done_tick       = 1'b0;
            case(state_reg)
                idle :
                begin 
                      baud_tick_next    = 13'b0;
                       if(rx == 1'b0)begin
                             
                             count_next        = 3'b0;
                             data_next          = 8'b0;
                       
                             state_next        =  start;
                          end
                        else 
                             state_next        = idle;
                     
                end
    
    start: begin
                if(baud_tick_reg == (baud_count-1)/2) begin
                    baud_tick_next = 13'b0;
                    state_next     = reciever;
                end
                else
                    baud_tick_next = baud_tick_reg + 1'b1;
            end

  reciever: begin 
  
                if(baud_tick_reg == baud_count-1) begin 
                
                    data_next[count_reg] = rx;   
                    baud_tick_next       = 13'b0;
                    count_next           = count_reg + 1'b1;
                    
                    if(count_reg == 7) begin 
                        count_next = 0;
                        state_next = stop;
                    end
                end
                else 
                    baud_tick_next = baud_tick_reg + 1'b1;
            end
   
   
   stop: begin 
   
               if(baud_tick_reg == baud_count) begin
                   rx_done_tick   = 1'b1;
                   baud_tick_next = 0;
                   state_next     = idle;
              end
         else
                 baud_tick_next = baud_tick_reg + 1'b1;
         end 
   
   default :
   
                            state_next = idle;     
   endcase
   end 
                           assign data_rx = data_reg ;
endmodule
