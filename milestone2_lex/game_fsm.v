module game_fsm (
    input CLOCK_50,
    input resetn,

    // Map initialization
    input map_clear_done,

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

    reg [3:0] state;

    // Enable selection and placement in their states
    assign selection_enable = (state == SELECT);
    assign placement_enable = (state == PLACE);

    // Send the current game phase to other modules
    always @(*) begin
        if (state == WAIT_MAP_CLEAR)
            game_state = INIT;

        else if (state == SELECT) begin
            if (picking_red)
                game_state = SELECT_RED;
            else
                game_state = SELECT_BLUE;
        end

        else if (state == PLACE) begin
            if (placing_red)
                game_state = PLACE_RED;
            else
                game_state = PLACE_BLUE;
        end

        else if (state == OVER_DRAW || state == OVER)
            game_state = GAME_OVER;

        else
            game_state = BATTLE;
    end

    // Control game states and generate start pulses
    always @(posedge CLOCK_50 or negedge resetn) begin
        if (!resetn) begin
            state <= WAIT_MAP_CLEAR;
            turn_count <= 8'd1;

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
                WAIT_MAP_CLEAR: begin
                    if (map_clear_done) begin
                        refresh_start <= 1'b1;
                        state <= SELECT;
                    end
                end

                // Select Blue and Red characters
                SELECT: begin
                    if (selection_done) begin
                        load_players <= 1'b1;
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
                OVER_DRAW: begin
                    if (refresh_done)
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
