module font_rom (
    input [7:0] character_code,   // ASCII: 'A' = 8'h41, '0' = 8'h30, ' ' = 8'h20
    input [2:0] font_row,         // 0 = top
    input [2:0] font_col,         // 0 = left
    output pixel_on
);
    reg [63:0] glyph;     // whole 8x8 picture, row 0 in the top byte
    reg [7:0]  row_bits;  // the one row we want

    // 1) pick the picture for this character
    always @(*) begin
        case (character_code)   //1
            8'h41: glyph = 64'h3C66667E66666600;   // A
            8'h42: glyph = 64'h7C66667C66667C00;   // B
            8'h43: glyph = 64'h3C66606060663C00;   // C
            8'h44: glyph = 64'h786C6666666C7800;   // D
            8'h45: glyph = 64'h7E60607C60607E00;   // E
            8'h46: glyph = 64'h7E60607C60606000;   // F
            8'h47: glyph = 64'h3C66606E66663C00;   // G
            8'h48: glyph = 64'h6666667E66666600;   // H
            8'h49: glyph = 64'h3C18181818183C00;   // I
            8'h4A: glyph = 64'h1E0C0C0C0C6C3800;   // J
            8'h4B: glyph = 64'h666C7870786C6600;   // K
            8'h4C: glyph = 64'h6060606060607E00;   // L
            8'h4D: glyph = 64'h63777F6B63636300;   // M
            8'h4E: glyph = 64'h66767E7E6E666600;   // N
            8'h4F: glyph = 64'h3C66666666663C00;   // O
            8'h50: glyph = 64'h7C66667C60606000;   // P
            8'h51: glyph = 64'h3C666666663C0E00;   // Q
            8'h52: glyph = 64'h7C66667C786C6600;   // R
            8'h53: glyph = 64'h3C66603C06663C00;   // S
            8'h54: glyph = 64'h7E18181818181800;   // T
            8'h55: glyph = 64'h6666666666663C00;   // U
            8'h56: glyph = 64'h66666666663C1800;   // V
            8'h57: glyph = 64'h6363636B7F776300;   // W
            8'h58: glyph = 64'h66663C183C666600;   // X
            8'h59: glyph = 64'h6666663C18181800;   // Y
            8'h5A: glyph = 64'h7E060C1830607E00;   // Z
            8'h30: glyph = 64'h3C66666666663C00;   // 0
            8'h31: glyph = 64'h1838181818187E00;   // 1
            8'h32: glyph = 64'h3C66060C18307E00;   // 2
            8'h33: glyph = 64'h3C66061C06663C00;   // 3
            8'h34: glyph = 64'h0C1C3C6C7E0C0C00;   // 4
            8'h35: glyph = 64'h7E607C0606663C00;   // 5
            8'h36: glyph = 64'h3C60607C66663C00;   // 6
            8'h37: glyph = 64'h7E060C1830303000;   // 7
            8'h38: glyph = 64'h3C66663C66663C00;   // 8
            8'h39: glyph = 64'h3C66663E06063C00;   // 9
            8'h2F: glyph = 64'h03060C183060C000;   // /
            8'h3A: glyph = 64'h0018180018180000;   // :
            8'h25: glyph = 64'h6366060C18336300;   // %
            default: glyph = 64'h0;                 // space / unknown = blank
        endcase
    end

    // 2) pick one row out of the picture
    always @(*) begin
        case (font_row)
            3'd0: row_bits = glyph[63:56];
            3'd1: row_bits = glyph[55:48];
            3'd2: row_bits = glyph[47:40];
            3'd3: row_bits = glyph[39:32];
            3'd4: row_bits = glyph[31:24];
            3'd5: row_bits = glyph[23:16];
            3'd6: row_bits = glyph[15:8];
            3'd7: row_bits = glyph[7:0];
            default: row_bits = 8'h00;
        endcase
    end

    // 3) pick one pixel out of the row (col 0 is the LEFT = bit 7)
    assign pixel_on = row_bits[3'd7 - font_col];
endmodule