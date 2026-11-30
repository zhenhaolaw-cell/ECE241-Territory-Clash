module page_text_renderer #(
    parameter TEXT_X = 9'd32,
    parameter TEXT_Y = 8'd56
)(
    input CLOCK_50,
    input resetn,
    input text_start,
    input [1:0] page_select,
    input picking_red,
    input [3:0] preview_character_id,
    input [6:0] preview_armour,
    input [7:0] preview_speed,
    input [6:0] preview_probability,
    input [1:0] winner,
    input [8:0] blue_count,
    input [8:0] red_count,
    input [7:0] turn_count,
 
    output [8:0] x,
    output [7:0] y,
    output reg [8:0] color,
    output write,
    output reg text_busy,
    output reg text_done
);
    `include "game_defs.vh"
 
    localparam TITLE_BG  = 9'b000_000_011;
    localparam SELECT_BG = 9'b000_001_010;
    localparam OVER_BG   = 9'b001_000_001;
 
    reg  [13:0] pixel_count;
    wire [1:0] line_index = pixel_count[13:12];   // top 2 bits: which of the 4 lines
    wire [3:0] char_index = pixel_count[11:8];   // next 4 bits: which of the 16 characters
    wire [3:0] pixel_row  = pixel_count[7:4];   // next 4 bits: row 0..15 inside the big character
    wire [3:0] pixel_col  = pixel_count[3:0];
 
    wire [3:0] id_t  = preview_character_id / 10;
    wire [3:0] id_o  = preview_character_id % 10;
    wire [3:0] arm_h = preview_armour / 100;
    wire [3:0] arm_t = (preview_armour / 10) % 10;
    wire [3:0] arm_o = preview_armour % 10;
    wire [3:0] spd_h = preview_speed / 100;   // hundreds digit of speed
    wire [3:0] spd_t = (preview_speed / 10) % 10;   // tens digit of speed
    wire [3:0] spd_o = preview_speed % 10;   // ones digit of speed
    wire [3:0] prb_h = preview_probability / 100;
    wire [3:0] prb_t = (preview_probability / 10) % 10;
    wire [3:0] prb_o = preview_probability % 10;
    wire [3:0] blu_h = blue_count / 100;
    wire [3:0] blu_t = (blue_count / 10) % 10;
    wire [3:0] blu_o = blue_count % 10;
    wire [3:0] red_h = red_count / 100;   // hundreds digit of red cells
    wire [3:0] red_t = (red_count / 10) % 10;   // tens digit of red cells
    wire [3:0] red_o = red_count % 10;   // ones digit of red cells
    wire [3:0] trn_h = turn_count / 100;
    wire [3:0] trn_t = (turn_count / 10) % 10;
    wire [3:0] trn_o = turn_count % 10;
 
    reg [127:0] line0, line1, line2, line3;
    always @(*) begin
        line0 = "                ";
        line1 = "                ";
        line2 = "                ";
        line3 = "                ";
        case (page_select)
            PAGE_TITLE: begin
                line0 = "TERRITORY CLASH ";
                line2 = "PRESS KEY1      ";   // 10 letters + 6 spaces = 16
                line3 = "TO START        ";   // 8 letters + 8 spaces = 16
            end
            PAGE_SELECT: begin
                if (picking_red)
                    line0 = {"RED PICK ID ", 4'h3, id_t, 4'h3, id_o, "  "};
                else
                    line0 = {"BLUE PICK ID ", 4'h3, id_t, 4'h3, id_o, " "};
                line1 = {"ARMOUR ", 4'h3, arm_h, 4'h3, arm_t, 4'h3, arm_o, "      "};
                line2 = {"SPEED ", 4'h3, spd_h, 4'h3, spd_t, 4'h3, spd_o, "       "};   // 6 + 3 digits + 7 spaces = 16
                line3 = {"PROB ", 4'h3, prb_h, 4'h3, prb_t, 4'h3, prb_o, "%       "};   // 5 + 3 digits + "%" + 7 spaces = 16
            end
            PAGE_OVER: begin
                if (winner == WIN_BLUE)     line0 = "BLUE WINS       ";
                else if (winner == WIN_RED)    line0 = "RED WINS        ";   // red winner code from game_defs.vh; text padded to 16
                else                        line0 = "DRAW            ";
                line1 = {"BLUE ", 4'h3, blu_h, 4'h3, blu_t, 4'h3, blu_o, " RED ", 4'h3, red_h, 4'h3, red_t, 4'h3, red_o};   // 5 + 3 + 5 + 3 = 16 characters
                line2 = {"TURN ", 4'h3, trn_h, 4'h3, trn_t, 4'h3, trn_o, "        "};   // 5 + 3 digits + 8 spaces = 16
                line3 = "KEY0 RESTART    ";
            end
        endcase
    end
 
    reg [127:0] cur_line;
    reg [7:0] character_code;
    always @(*) begin
        case (line_index)
            2'd0: cur_line = line0;
            2'd1: cur_line = line1;   // second line
            2'd2: cur_line = line2;   // third line
            default: cur_line = line3;   // fourth line
        endcase
        case (char_index)
            4'd0:  character_code = cur_line[127:120];
            4'd1:  character_code = cur_line[119:112];
            4'd2:  character_code = cur_line[111:104];
            4'd3:  character_code = cur_line[103:96];
            4'd4:  character_code = cur_line[95:88];
            4'd5:  character_code = cur_line[87:80];
            4'd6:  character_code = cur_line[79:72];
            4'd7:  character_code = cur_line[71:64];
            4'd8:  character_code = cur_line[63:56];
            4'd9:  character_code = cur_line[55:48];
            4'd10: character_code = cur_line[47:40];
            4'd11: character_code = cur_line[39:32];
            4'd12: character_code = cur_line[31:24];
            4'd13: character_code = cur_line[23:16];
            4'd14: character_code = cur_line[15:8];
            default: character_code = cur_line[7:0];
        endcase
    end
 
    wire pixel_on;
    font_rom font (
        .character_code(character_code),
        .font_row(pixel_row[3:1]),   // drop bit 0: big rows 0,1 -> font row 0, rows 2,3 -> font row 1, ... (2x tall)
        .font_col(pixel_col[3:1]),   // same for columns (2x wide)
        .pixel_on(pixel_on)
    );
 
    always @(*) begin
        if (pixel_on)
            color = COLOR_WHITE;
        else if (page_select == PAGE_TITLE)
            color = TITLE_BG;   // unlit pixel = page background, so old text gets erased
        else if (page_select == PAGE_SELECT)
            color = SELECT_BG;   // same, select page
        else
            color = OVER_BG;   // same, game over page
    end
 
    assign x = TEXT_X + {1'b0, char_index, pixel_col};
    assign y = TEXT_Y + {1'b0, line_index, 1'b0, pixel_row};   // {line, 0, row} = line*32 + row: 16 px of text, 16 px gap
    assign write = text_busy;
 
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn) begin
            pixel_count <= 14'd0;
            text_busy <= 1'b0;
            text_done <= 1'b0;
        end
        else begin
            text_done <= 1'b0;
            if (!text_busy) begin
                if (text_start) begin
                    pixel_count <= 14'd0;   // start from the first pixel
                    text_busy <= 1'b1;
                end
            end
            else if (pixel_count == 14'd16383) begin   // 4*16*16*16 - 1 = last pixel
                text_busy <= 1'b0;   // finished drawing
                text_done <= 1'b1;   // one-clock done pulse
            end
            else
                pixel_count <= pixel_count + 1'b1;   // next pixel
        end
    end
endmodule
 