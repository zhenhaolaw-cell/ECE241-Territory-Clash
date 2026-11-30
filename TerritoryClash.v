module TerritoryClash (
    input CLOCK_50,
    input [3:0] KEY,
    input [9:0] SW,
    inout PS2_CLK,
    inout PS2_DAT,
    output [9:0] LEDR,
    output [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5,
    output [7:0] VGA_R, VGA_G, VGA_B,
    output VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK
);
    `include "game_defs.vh"

    wire resetn;
    assign resetn = KEY[0];

    // Generate one pulse when KEY[1] is pressed
    reg key1_sync, key1_previous;
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn) begin
            key1_sync <= 1'b1;
            key1_previous <= 1'b1;
        end
        else begin
            key1_sync <= KEY[1];
            key1_previous <= key1_sync;
        end
    end

    wire confirm_pulse = key1_previous && !key1_sync;

    // Detect character selection switch changes
    reg [3:0] sw_previous;
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn)
            sw_previous <= 4'd0;
        else
            sw_previous <= SW[3:0];
    end

    wire sw_changed = (sw_previous != SW[3:0]);

    // PS/2 mouse
    wire [7:0] mouse_data;
    wire mouse_data_valid;
    wire [3:0] mouse_row, mouse_col;
    wire mouse_click, mouse_packet_ready;

    PS2_Controller #(.INITIALIZE_MOUSE(1)) mouse_ps2 (
        .CLOCK_50(CLOCK_50), .reset(~resetn),
        .the_command(8'h00), .send_command(1'b0),
        .PS2_CLK(PS2_CLK), .PS2_DAT(PS2_DAT),
        .received_data(mouse_data), .received_data_en(mouse_data_valid),
        .command_was_sent(), .error_communication_timed_out()
    );

    mouse_cursor mouse_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .received_data(mouse_data), .received_data_en(mouse_data_valid),
        .cur_row(mouse_row), .cur_col(mouse_col),
        .click(mouse_click), .packet_ready(mouse_packet_ready)
    );

    // Game FSM signals
    wire [3:0] game_state;
    wire [7:0] turn_count;
    wire selection_enable, placement_enable, load_players;
    wire request_clear_start, snapshot_start, expansion_start;
    wire battle_start, commit_start, update_armour;
    wire count_start, evaluate_winner, timer_start;
    wire fsm_refresh, refresh_start, refresh_busy, refresh_done;

    wire map_clear_done, selection_done, placement_done;
    wire request_clear_done, snapshot_done, expansion_done;
    wire battle_done, commit_done, count_done, timer_done;
    wire picking_red, placing_red, game_over;

    wire page_start, page_busy, page_done;   //1
    wire [1:0] page_select;
    wire fsm_text_start, text_start, text_busy, text_done;
    wire grid_start;
    wire grid_done, hl_busy;

    game_fsm controller (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .map_clear_done(map_clear_done),
        .start_pulse(confirm_pulse),   //1
        .page_done(page_done), .text_done(text_done),
        .grid_done(grid_done),
        .page_start(page_start), .page_select(page_select),
        .text_start(fsm_text_start), .grid_start(grid_start),
        .picking_red(picking_red), .selection_done(selection_done),
        .selection_enable(selection_enable), .load_players(load_players),
        .placing_red(placing_red), .placement_done(placement_done),
        .placement_enable(placement_enable),
        .request_clear_done(request_clear_done),
        .snapshot_done(snapshot_done), .expansion_done(expansion_done),
        .battle_done(battle_done), .commit_done(commit_done),
        .count_done(count_done), .timer_done(timer_done),
        .refresh_done(refresh_done), .game_over(game_over),
        .request_clear_start(request_clear_start),
        .snapshot_start(snapshot_start), .expansion_start(expansion_start),
        .battle_start(battle_start), .commit_start(commit_start),
        .update_armour(update_armour), .count_start(count_start),
        .evaluate_winner(evaluate_winner), .timer_start(timer_start),
        .refresh_start(fsm_refresh),
        .game_state(game_state), .turn_count(turn_count)
    );

    // Character selection
    wire [3:0] blue_character_id, red_character_id;
    wire [3:0] preview_character_id;
    wire [3:0] blue_selected_id, red_selected_id;

    wire [6:0] blue_armour, red_armour;
    wire [7:0] blue_speed, red_speed;
    wire [6:0] blue_probability, red_probability;
    wire [6:0] preview_armour, preview_probability;
    wire [7:0] preview_speed;
    wire [6:0] next_blue_armour, next_red_armour;

    character_selection selection_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .selection_enable(selection_enable), .confirm_pulse(confirm_pulse),
        .switch_character_id(SW[3:0]),
        .blue_character_id(blue_character_id),
        .red_character_id(red_character_id),
        .preview_character_id(preview_character_id),
        .picking_red(picking_red), .selection_done(selection_done)
    );

    character_stats preview_stats (
        .character_id(preview_character_id),
        .base_armour(preview_armour),
        .expansion_speed(preview_speed),
        .expansion_probability(preview_probability)
    );

    player_state players (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .load_players(load_players),
        .blue_character_id(blue_character_id),
        .red_character_id(red_character_id),
        .update_armour(update_armour),
        .next_blue_armour(next_blue_armour),
        .next_red_armour(next_red_armour),
        .blue_selected_id(blue_selected_id),
        .red_selected_id(red_selected_id),
        .blue_armour(blue_armour), .red_armour(red_armour),
        .blue_speed(blue_speed), .red_speed(red_speed),
        .blue_probability(blue_probability),
        .red_probability(red_probability)
    );

    // Shared Map Memory signals
    wire [7:0] map_read_address, map_write_address;
    wire [1:0] map_read_owner, map_write_owner;
    wire map_write_enable;

    wire [7:0] placement_read_address, placement_write_address;
    wire [1:0] placement_write_owner;
    wire placement_write_enable;
    wire [2:0] blue_placed_count, red_placed_count;

    wire [7:0] snapshot_map_address, winner_read_address;
    wire [7:0] display_read_address;
    wire [7:0] commit_write_address;
    wire [1:0] commit_write_owner;
    wire commit_write_enable;
    wire snapshot_busy, count_busy, commit_busy;

    // Preserve placement counts after setup
    wire placement_memory_enable;
    assign placement_memory_enable =
        placement_enable || (game_state == BATTLE) ||
        (game_state == GAME_OVER);

    // Block clicks during VGA refresh
    wire place_click;
    assign place_click =
        mouse_click && placement_enable &&
        !refresh_busy && !placement_write_enable;

    placement_controller placement_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .placement_enable(placement_memory_enable),
        .mouse_row(mouse_row), .mouse_col(mouse_col),
        .mouse_click(place_click), .map_read_owner(map_read_owner),
        .map_read_address(placement_read_address),
        .map_write_enable(placement_write_enable),
        .map_write_address(placement_write_address),
        .map_write_owner(placement_write_owner),
        .blue_placed_count(blue_placed_count),
        .red_placed_count(red_placed_count),
        .placing_red(placing_red), .placement_done(placement_done)
    );

    // Avoid a second refresh after the last placement
    reg skip_place_refresh;
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn)
            skip_place_refresh <= 1'b0;
        else if (placement_done)
            skip_place_refresh <= 1'b1;
        else if (fsm_refresh && skip_place_refresh)
            skip_place_refresh <= 1'b0;
    end

    wire selection_refresh;
    assign selection_refresh =
        selection_enable && ((confirm_pulse && !picking_red) || sw_changed);   //1

    // Selection page: remember a text redraw until the text renderer is free   //1
    reg text_pending;
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn)
            text_pending <= 1'b0;
        else if (selection_refresh)
            text_pending <= 1'b1;
        else if (text_start)
            text_pending <= 1'b0;
    end

    assign text_start =   //1
        fsm_text_start ||
        (text_pending && !text_busy && selection_enable);

    // Full map refresh after placement or selection changes
    assign refresh_start =
        (fsm_refresh && !skip_place_refresh) ||
        placement_write_enable;   //1

    // Prevent new refreshes from conflicting with map scans
    wire expansion_busy, battle_busy;
    wire refresh_blocked;
    assign refresh_blocked =
        !grid_done || hl_busy || snapshot_busy ||
        count_busy || expansion_busy || battle_busy ||
        commit_busy || placement_write_enable;

    // Give Display Controller the map read port while refreshing
    reg [3:0] access_state;
    always @(*) begin
        if (refresh_busy)
            access_state = INIT;
        else
            access_state = game_state;
    end

    wire [7:0] access_read_address, access_write_address;
    wire [1:0] access_write_owner;
    wire access_write_enable;

    map_access_controller map_access (
        .game_state(access_state),
        .snapshot_busy(snapshot_busy), .count_busy(count_busy),
        .placement_read_address(placement_read_address),
        .snapshot_read_address(snapshot_map_address),
        .winner_read_address(winner_read_address),
        .display_read_address(display_read_address),
        .placement_write_enable(placement_write_enable),
        .placement_write_address(placement_write_address),
        .placement_write_owner(placement_write_owner),
        .commit_write_enable(commit_write_enable),
        .commit_write_address(commit_write_address),
        .commit_write_owner(commit_write_owner),
        .map_read_address(access_read_address),
        .map_write_enable(access_write_enable),
        .map_write_address(access_write_address),
        .map_write_owner(access_write_owner)
    );

    assign map_read_address = access_read_address;

    // Keep the final placement write after the FSM changes state
    assign map_write_enable =
        placement_write_enable || access_write_enable;
    reg [7:0] map_write_address_r;   //1
    reg [1:0] map_write_owner_r;
    always @(*) begin
        if (placement_write_enable) begin
            map_write_address_r = placement_write_address;
            map_write_owner_r = placement_write_owner;
        end
        else begin
            map_write_address_r = access_write_address;
            map_write_owner_r = access_write_owner;
        end
    end
    assign map_write_address = map_write_address_r;
    assign map_write_owner = map_write_owner_r;

    map_memory map_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .write_enable(map_write_enable),
        .write_address(map_write_address),
        .write_owner(map_write_owner),
        .read_address(map_read_address),
        .read_owner(map_read_owner),
        .clear_done(map_clear_done)
    );

    // Share Snapshot Memory between Expansion and Battle
    wire [7:0] expansion_snapshot_address, battle_snapshot_address;
    wire [7:0] snapshot_read_address;
    wire [1:0] snapshot_read_owner;

    reg [7:0] snapshot_read_address_r;   //1
    always @(*) begin
        if (battle_start || battle_busy)
            snapshot_read_address_r = battle_snapshot_address;
        else
            snapshot_read_address_r = expansion_snapshot_address;
    end
    assign snapshot_read_address = snapshot_read_address_r;

    snapshot_memory snapshot_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .snapshot_start(snapshot_start),
        .map_read_owner(map_read_owner),
        .snapshot_read_address(snapshot_read_address),
        .map_read_address(snapshot_map_address),
        .snapshot_read_owner(snapshot_read_owner),
        .snapshot_busy(snapshot_busy), .snapshot_done(snapshot_done)
    );

    // Random number generator
    wire [15:0] random_value;
    wire random_next, request_valid;
    wire [7:0] request_target;
    wire [1:0] request_player, request_target_owner;

    lfsr random_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .random_next(random_next), .random_value(random_value)
    );

    // Generate expansion requests
    expansion_engine expansion_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .expansion_start(expansion_start), .turn_count(turn_count),
        .blue_speed(blue_speed), .red_speed(red_speed),
        .blue_probability(blue_probability),
        .red_probability(red_probability),
        .snapshot_read_owner(snapshot_read_owner),
        .random_value(random_value),
        .snapshot_read_address(expansion_snapshot_address),
        .random_next(random_next),
        .request_valid(request_valid),
        .request_target(request_target),
        .request_player(request_player),
        .request_target_owner(request_target_owner),
        .expansion_busy(expansion_busy), .expansion_done(expansion_done)
    );

    // Store expansion requests and attack counts
    wire [7:0] request_read_address;
    wire [1:0] request_flags;
    wire [10:0] attacks_on_blue, attacks_on_red;
    wire request_clear_busy;

    expansion_request_buffer requests (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .clear_start(request_clear_start),
        .request_valid(request_valid),
        .request_target(request_target),
        .request_player(request_player),
        .request_target_owner(request_target_owner),
        .blue_armour_start(blue_armour),
        .red_armour_start(red_armour),
        .request_read_address(request_read_address),
        .request_flags(request_flags),
        .attacks_on_blue(attacks_on_blue),
        .attacks_on_red(attacks_on_red),
        .clear_busy(request_clear_busy),
        .clear_done(request_clear_done)
    );

    // Resolve final ownership and armour
    wire [7:0] result_read_address;
    wire [1:0] result_owner;

    battle_engine battle_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .battle_start(battle_start),
        .snapshot_owner(snapshot_read_owner),
        .request_flags(request_flags),
        .blue_armour_start(blue_armour),
        .red_armour_start(red_armour),
        .attacks_on_blue(attacks_on_blue),
        .attacks_on_red(attacks_on_red),
        .result_read_address(result_read_address),
        .snapshot_read_address(battle_snapshot_address),
        .request_read_address(request_read_address),
        .result_owner(result_owner),
        .next_blue_armour(next_blue_armour),
        .next_red_armour(next_red_armour),
        .battle_busy(battle_busy), .battle_done(battle_done)
    );

    // Write battle results back to Map Memory
    map_commit_controller commit_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .commit_start(commit_start), .result_owner(result_owner),
        .result_read_address(result_read_address),
        .map_write_address(commit_write_address),
        .map_write_owner(commit_write_owner),
        .map_write_enable(commit_write_enable),
        .commit_busy(commit_busy), .commit_done(commit_done)
    );

    // Count territories and detect the winner
    wire [8:0] blue_count, red_count;
    wire [1:0] winner;

    winner_detector winner_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .count_start(count_start),
        .evaluate_winner(evaluate_winner),
        .turn_count(turn_count),
        .map_read_owner(map_read_owner),
        .map_read_address(winner_read_address),
        .blue_count(blue_count), .red_count(red_count),
        .game_over(game_over), .winner(winner),
        .count_busy(count_busy), .count_done(count_done)
    );

    hex_count_display hex_unit (
        .blue_count(blue_count), .red_count(red_count),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5)
    );

    round_timer timer_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .timer_start(timer_start),
        .timer_busy(), .timer_done(timer_done)
    );

    // Show game status on LEDs
    assign LEDR[3:0] = game_state;
    assign LEDR[4] = picking_red | placing_red;
    assign LEDR[8:5] = 4'd0;
    assign LEDR[9] = game_over;

    // VGA drawing signals
    wire [8:0] grid_x, cell_x, hl_x, ui_x;
    wire [7:0] grid_y, cell_y, hl_y, ui_y;
    wire [8:0] grid_color, cell_pixel_color, hl_color, ui_color;
    wire grid_write, cell_write, hl_write, ui_write;
    wire [8:0] page_x, text_x, page_color, text_color;   //1
    wire [7:0] page_y, text_y;
    wire page_write, text_write;
    wire [16:0] rom_address;
    wire [8:0] rom_color;
    wire cell_busy, cell_done, ui_busy, ui_done;
    wire ui_start, cell_start, drawing_ui;
    wire [3:0] cell_row, cell_col;
    wire [8:0] cell_color;

    // Draw the initial grid
    grid_renderer grid_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .start(grid_start),   //1
        .x(grid_x), .y(grid_y), .color(grid_color),
        .write(grid_write), .done(grid_done)
    );

    // Highlight only on the game screen (not on title/select/game over pages)   //1
    wire game_screen;
    assign game_screen =
        (game_state == PLACE_BLUE) || (game_state == PLACE_RED) ||
        (game_state == BATTLE);

    // Highlight the cell under the mouse
    highlight_renderer highlight_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .enable(grid_done && game_screen && !page_busy && !refresh_busy && !mouse_click),   //1
        .cell_busy(cell_busy),
        .cur_row(mouse_row), .cur_col(mouse_col),
        .x(hl_x), .y(hl_y), .color(hl_color),
        .write(hl_write), .busy(hl_busy)
    );

    // Refresh UI and all 256 map cells
    display_controller display_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .refresh_start(refresh_start),
        .hl_busy(refresh_blocked),
        .map_read_owner(map_read_owner),
        .ui_done(ui_done), .cell_done(cell_done),
        .display_read_address(display_read_address),
        .ui_start(ui_start), .cell_start(cell_start),
        .cell_row(cell_row), .cell_col(cell_col),
        .cell_color(cell_color), .drawing_ui(drawing_ui),
        .refresh_busy(refresh_busy), .refresh_done(refresh_done)
    );

    // Use navy for empty cells
    reg [8:0] draw_cell_color;
    always @(*) begin
        if (cell_color == COLOR_EMPTY)
            draw_cell_color = 9'b000_001_010;
        else
            draw_cell_color = cell_color;
    end

    // Draw each cell using its saved owner colour
    cell_renderer cell_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .start(cell_start), .row(cell_row), .col(cell_col),
        .cell_color(draw_cell_color),
        .x(cell_x), .y(cell_y), .color(cell_pixel_color),
        .write(cell_write), .busy(cell_busy), .done(cell_done)
    );

    // Draw character selection and game information
    ui_renderer #(.TEXT_X(9'd96), .TEXT_Y(8'd216)) ui_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .ui_start(ui_start), .game_state(game_state),
        .preview_character_id(preview_character_id),
        .preview_armour(preview_armour),
        .preview_probability(preview_probability),
        .blue_placed_count(blue_placed_count),
        .red_placed_count(red_placed_count),
        .turn_count(turn_count), .winner(winner),
        .x(ui_x), .y(ui_y), .color(ui_color),
        .write(ui_write), .ui_busy(ui_busy), .ui_done(ui_done)
    );

    // Game background picture (copy of the VGA background MIF)   //1
    background_rom background_unit (
        .CLOCK_50(CLOCK_50),
        .address(rom_address), .color(rom_color)
    );

    // Paint a whole 320x240 page   //1
    page_renderer page_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .page_start(page_start), .page_select(page_select),
        .rom_color(rom_color), .rom_address(rom_address),
        .x(page_x), .y(page_y), .color(page_color),
        .write(page_write), .page_busy(page_busy), .page_done(page_done)
    );

    // Big text on the title / select / game over pages   //1
    page_text_renderer page_text_unit (
        .CLOCK_50(CLOCK_50), .resetn(resetn),
        .text_start(text_start), .page_select(page_select),
        .picking_red(picking_red),
        .preview_character_id(preview_character_id),
        .preview_armour(preview_armour),
        .preview_speed(preview_speed),
        .preview_probability(preview_probability),
        .winner(winner),
        .blue_count(blue_count), .red_count(red_count),
        .turn_count(turn_count),
        .x(text_x), .y(text_y), .color(text_color),
        .write(text_write), .text_busy(text_busy), .text_done(text_done)
    );

    // Select which renderer writes to VGA
    reg [8:0] draw_x, draw_color;
    reg [7:0] draw_y;
    reg draw_write;

    always @(*) begin
        draw_x = 9'd0;
        draw_y = 8'd0;
        draw_color = COLOR_EMPTY;
        draw_write = 1'b0;

        if (page_busy) begin   //1
            draw_x = page_x;
            draw_y = page_y;
            draw_color = page_color;
            draw_write = page_write;
        end
        else if (text_busy) begin
            draw_x = text_x;
            draw_y = text_y;
            draw_color = text_color;
            draw_write = text_write;
        end
        else if (!grid_done) begin
            draw_x = grid_x;
            draw_y = grid_y;
            draw_color = grid_color;
            draw_write = grid_write;
        end
        else if (drawing_ui) begin
            draw_x = ui_x;
            draw_y = ui_y;
            draw_color = ui_color;
            draw_write = ui_write;
        end
        else if (refresh_busy) begin
            draw_x = cell_x;
            draw_y = cell_y;
            draw_color = cell_pixel_color;
            draw_write = cell_write;
        end
        else if (hl_busy) begin
            draw_x = hl_x;
            draw_y = hl_y;
            draw_color = hl_color;
            draw_write = hl_write;
        end
    end

    // Output pixels through VGA Adapter
    vga_adapter VGA (
        .resetn(resetn), .clock(CLOCK_50),
        .color(draw_color), .x(draw_x), .y(draw_y),
        .write(draw_write),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
        .VGA_BLANK_N(VGA_BLANK_N),
        .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK)
    );

    defparam VGA.RESOLUTION = "320x240";
    defparam VGA.COLOR_DEPTH = 9;
    defparam VGA.BACKGROUND_IMAGE =
        "./MIF/territory_background_320_9.mif";

endmodule
