module game_fsm (
    input CLOCK_50,
    input resetn,

    // Map initialization
    input map_clear_done,

    input start_pulse,   //1
    input page_done,
    input text_done,
    input grid_done,
    output reg page_start,
    output reg [1:0] page_select,
    output reg text_start,
    output reg grid_start,

    // Character selection
    input picking_red,
    input selection_done,
    output selection_enable,
    output reg load_players,

    // Unit placement
    input placing_red,
    input placement_done,
    output placement_enable,

    // Completion signals from other modules
    input request_clear_done,
    input snapshot_done,
    input expansion_done,
    input battle_done,
    input commit_done,
    input count_done,
    input timer_done,
    input refresh_done,

    // Winner detection
    input game_over,

    // Control signals to other modules
    output reg request_clear_start,
    output reg snapshot_start,
    output reg expansion_start,
    output reg battle_start,
    output reg commit_start,
    output reg update_armour,
    output reg count_start,
    output reg evaluate_winner,
    output reg timer_start,
    output reg refresh_start,

    // Current game phase and turn number
    output reg [3:0] game_state,
    output reg [7:0] turn_count
);

    `include "game_defs.vh"

    // Internal FSM states
    localparam WAIT_MAP_CLEAR = 4'd0;
    localparam SELECT         = 4'd1;
    localparam PLACE          = 4'd2;
    localparam PLACE_DRAW     = 4'd3;
    localparam INITIAL_COUNT  = 4'd4;
    localparam CLEAR          = 4'd5;
    localparam SNAPSHOT       = 4'd6;
    localparam EXPAND         = 4'd7;
    localparam BATTLE_PHASE   = 4'd8;
    localparam COMMIT         = 4'd9;
    localparam COUNT          = 4'd10;
    localparam DRAW           = 4'd11;
    localparam TIMER          = 4'd12;
    localparam OVER_DRAW      = 4'd13;
    localparam OVER           = 4'd14;
    localparam TITLE_DRAW     = 5'd15;   //1
    localparam TITLE_TEXT     = 5'd16;
    localparam TITLE_WAIT     = 5'd17;
    localparam SELECT_DRAW    = 5'd18;
    localparam SELECT_TEXT    = 5'd19;
    localparam GAME_DRAW      = 5'd20;
    localparam GRID_DRAW      = 5'd21;
    localparam OVER_HOLD      = 5'd22;
    localparam OVER_PAGE      = 5'd23;
    localparam OVER_TEXT      = 5'd24;

    localparam OVER_HOLD_TICKS = 3'd6;

    reg [4:0] state;   //1
    reg [2:0] hold_count;

    // Enable selection and placement in their states
    assign selection_enable = (state == SELECT);
    assign placement_enable = (state == PLACE);

    // Send the current game phase to other modules
    always @(*) begin   //1
        if (state == WAIT_MAP_CLEAR)
            game_state = INIT;

        else if (state == TITLE_DRAW || state == TITLE_TEXT || state == TITLE_WAIT)
            game_state = TITLE;

        else if (state == SELECT || state == SELECT_DRAW || state == SELECT_TEXT) begin
            if (picking_red)
                game_state = SELECT_RED;
            else
                game_state = SELECT_BLUE;
        end

        else if (state == PLACE || state == GAME_DRAW || state == GRID_DRAW) begin
            if (placing_red)
                game_state = PLACE_RED;
            else
                game_state = PLACE_BLUE;
        end

        else if (state == OVER_DRAW || state == OVER || state == OVER_HOLD ||
                 state == OVER_PAGE || state == OVER_TEXT)
            game_state = GAME_OVER;

        else
            game_state = BATTLE;
    end

    // Control game states and generate start pulses
    always @(posedge CLOCK_50 or negedge resetn) begin   //1
        if (!resetn) begin
            state <= WAIT_MAP_CLEAR;
            turn_count <= 8'd1;
            hold_count <= 3'd0;
            page_select <= PAGE_TITLE;
            page_start <= 1'b0;
            text_start <= 1'b0;
            grid_start <= 1'b0;

            load_players <= 1'b0;
            request_clear_start <= 1'b0;
            snapshot_start <= 1'b0;
            expansion_start <= 1'b0;
            battle_start <= 1'b0;
            commit_start <= 1'b0;
            update_armour <= 1'b0;
            count_start <= 1'b0;
            evaluate_winner <= 1'b0;
            timer_start <= 1'b0;
            refresh_start <= 1'b0;
        end
        else begin

            // Start signals last for one clock cycle
            page_start <= 1'b0;
            text_start <= 1'b0;
            grid_start <= 1'b0;
            load_players <= 1'b0;
            request_clear_start <= 1'b0;
            snapshot_start <= 1'b0;
            expansion_start <= 1'b0;
            battle_start <= 1'b0;
            commit_start <= 1'b0;
            update_armour <= 1'b0;
            count_start <= 1'b0;
            evaluate_winner <= 1'b0;
            timer_start <= 1'b0;
            refresh_start <= 1'b0;

            case (state)

                // Wait for map initialization
                WAIT_MAP_CLEAR: begin   //1
                    if (map_clear_done) begin
                        page_select <= PAGE_TITLE;
                        page_start <= 1'b1;
                        state <= TITLE_DRAW;
                    end
                end

                TITLE_DRAW: begin   //1
                    if (page_done) begin
                        text_start <= 1'b1;
                        state <= TITLE_TEXT;
                    end
                end

                TITLE_TEXT: begin   //1
                    if (text_done)
                        state <= TITLE_WAIT;
                end

                TITLE_WAIT: begin   //1
                    if (start_pulse) begin
                        page_select <= PAGE_SELECT;
                        page_start <= 1'b1;
                        state <= SELECT_DRAW;
                    end
                end

                SELECT_DRAW: begin   //1
                    if (page_done) begin
                        text_start <= 1'b1;
                        state <= SELECT_TEXT;
                    end
                end

                SELECT_TEXT: begin   //1
                    if (text_done)
                        state <= SELECT;
                end

                // Select Blue and Red characters
                SELECT: begin   //1
                    if (selection_done) begin
                        load_players <= 1'b1;
                        page_select <= PAGE_GAME;
                        page_start <= 1'b1;
                        state <= GAME_DRAW;
                    end
                end

                GAME_DRAW: begin   //1
                    if (page_done) begin
                        grid_start <= 1'b1;
                        state <= GRID_DRAW;
                    end
                end

                GRID_DRAW: begin   //1
                    if (grid_done) begin
                        refresh_start <= 1'b1;
                        state <= PLACE;
                    end
                end

                // Place five units for each player
                PLACE: begin
                    if (placement_done) begin
                        refresh_start <= 1'b1;
                        state <= PLACE_DRAW;
                    end
                end

                // Wait for the final placement refresh
                PLACE_DRAW: begin
                    if (refresh_done) begin
                        count_start <= 1'b1;
                        evaluate_winner <= 1'b0;
                        state <= INITIAL_COUNT;
                    end
                end

                // Count initial territories without checking winner
                INITIAL_COUNT: begin
                    if (count_done) begin
                        request_clear_start <= 1'b1;
                        state <= CLEAR;
                    end
                end

                // Clear requests and attack counters
                CLEAR: begin
                    if (request_clear_done) begin
                        snapshot_start <= 1'b1;
                        state <= SNAPSHOT;
                    end
                end

                // Copy the map into Snapshot Memory
                SNAPSHOT: begin
                    if (snapshot_done) begin
                        expansion_start <= 1'b1;
                        state <= EXPAND;
                    end
                end

                // Generate expansion requests
                EXPAND: begin
                    if (expansion_done) begin
                        battle_start <= 1'b1;
                        state <= BATTLE_PHASE;
                    end
                end

                // Calculate final ownership and armour
                BATTLE_PHASE: begin
                    if (battle_done) begin
                        commit_start <= 1'b1;
                        state <= COMMIT;
                    end
                end

                // Write results into Map Memory
                COMMIT: begin
                    if (commit_done) begin
                        update_armour <= 1'b1;
                        count_start <= 1'b1;
                        evaluate_winner <= 1'b1;
                        state <= COUNT;
                    end
                end

                // Count territories and check the winner
                COUNT: begin
                    if (count_done) begin
                        refresh_start <= 1'b1;
                        state <= DRAW;
                    end
                end

                // Wait for the updated VGA display
                DRAW: begin
                    if (refresh_done) begin
                        if (game_over) begin
                            refresh_start <= 1'b1;
                            state <= OVER_DRAW;
                        end
                        else begin
                            timer_start <= 1'b1;
                            state <= TIMER;
                        end
                    end
                end

                // Wait before the next round
                TIMER: begin
                    if (timer_done) begin
                        if (turn_count < MAX_TURNS)
                            turn_count <= turn_count + 1'b1;

                        request_clear_start <= 1'b1;
                        state <= CLEAR;
                    end
                end

                // Wait for the final game-over screen
                OVER_DRAW: begin   //1
                    if (refresh_done) begin
                        hold_count <= 3'd0;
                        timer_start <= 1'b1;
                        state <= OVER_HOLD;
                    end
                end

                OVER_HOLD: begin   //1
                    if (timer_done) begin
                        if (hold_count == OVER_HOLD_TICKS - 1'b1) begin
                            page_select <= PAGE_OVER;
                            page_start <= 1'b1;
                            state <= OVER_PAGE;
                        end
                        else begin
                            hold_count <= hold_count + 1'b1;
                            timer_start <= 1'b1;
                        end
                    end
                end

                OVER_PAGE: begin   //1
                    if (page_done) begin
                        text_start <= 1'b1;
                        state <= OVER_TEXT;
                    end
                end

                OVER_TEXT: begin   //1
                    if (text_done)
                        state <= OVER;
                end

                // Game finished, wait for reset
                OVER: begin
                    state <= OVER;
                end

                default: begin
                    state <= WAIT_MAP_CLEAR;
                end

            endcase
        end
    end

endmodule
