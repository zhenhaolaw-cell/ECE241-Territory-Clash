module page_renderer (
    input CLOCK_50,
    input resetn,
    input page_start,
    input [1:0] page_select,
    input [8:0] rom_color,

    output [16:0] rom_address,
    output reg [8:0] x,
    output reg [7:0] y,
    output reg [8:0] color,
    output reg write,
    output page_busy,
    output reg page_done
);
    localparam PAGE_TITLE  = 2'd0;
    localparam PAGE_SELECT = 2'd1;
    localparam PAGE_GAME   = 2'd2;
    localparam PAGE_OVER   = 2'd3;

    localparam TITLE_BG  = 9'b000_000_011;
    localparam SELECT_BG = 9'b000_001_010;
    localparam OVER_BG   = 9'b001_000_001;

    reg [8:0] x_count;
    reg [7:0] y_count;
    reg [1:0] current_page;
    reg running;

    assign rom_address = {1'b0, y_count, 8'd0} + {3'b000, y_count, 6'd0} + {8'd0, x_count};   // y shifted left 8 = y*256, shifted left 6 = y*64; 256+64 = 320

    assign page_busy = running | write;   // write is 1 for one extra clock after running ends (the last pixel)

    always @(*) begin
        case (current_page)
            PAGE_TITLE:  color = TITLE_BG;   // solid colour for the title page
            PAGE_SELECT: color = SELECT_BG;   // solid colour for the select page
            PAGE_GAME:   color = rom_color;   // game page copies the background picture from the ROM
            default:     color = OVER_BG;
        endcase
    end

    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn) begin
            x_count <= 9'd0;
            y_count <= 8'd0;
            current_page <= PAGE_TITLE;
            running <= 1'b0;
            x <= 9'd0;
            y <= 8'd0;
            write <= 1'b0;
            page_done <= 1'b0;
        end
        else begin
            x <= x_count;   // x is one clock behind x_count, lining up with rom_color
            y <= y_count;   // same one-clock delay for y
            write <= running;   // write the pixel whose address went to the ROM last clock
            page_done <= write & ~running;

            if (!running) begin
                if (page_start) begin
                    x_count <= 9'd0;
                    y_count <= 8'd0;
                    current_page <= page_select;   // remember which page, in case page_select changes mid-sweep
                    running <= 1'b1;
                end
            end
            else if (x_count == 9'd319) begin   // last column (0..319)
                x_count <= 9'd0;
                if (y_count == 8'd239)   // last row (0..239)
                    running <= 1'b0;   // whole screen swept: stop the counters
                else
                    y_count <= y_count + 1'b1;   // next row
            end
            else
                x_count <= x_count + 1'b1;   // next pixel in this row
        end
    end
endmodule
