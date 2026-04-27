/*
 * Goose Game - Chrome Dino style game for Tiny Tapeout
 * 
 * Top-level module that connects:
 * - Game Controller (game state, obstacles, speed progression)
 * - Rendering (sprites, collision detection)
 * - Jump Physics
 * - Scroll Logic
 * - VGA Sync Generator
 */

`default_nettype none

module tt_um_goose_game(
  input  wire [7:0] ui_in,    // Dedicated inputs
  output wire [7:0] uo_out,   // Dedicated outputs
  input  wire [7:0] uio_in,   // IOs: Input path
  output wire [7:0] uio_out,  // IOs: Output path
  output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
  input  wire       ena,      // always 1 when the design is powered, so you can ignore it
  input  wire       clk,      // clock
  input  wire       rst_n     // reset_n - low to reset
);

  // ============================================================================
  // VGA Signals
  // ============================================================================
  
  wire hsync;
  wire vsync;
  wire [1:0] R;
  wire [1:0] G;
  wire [1:0] B;
  wire display_on;
  wire [9:0] hpos;
  wire [9:0] vpos;

  // User Inputs (active-low, directly from debounced buttons)
  wire jump_button;
  wire reset_button;
  
  

  // ============================================================================
  // Inter-Module Signals
  // ============================================================================
  
  // From game_controller
  wire game_over;
  wire game_reset;
  wire [9:0] obstacle_pos;
  wire [2:0] speed_level;
  
  // From jumping
  wire [6:0] jump_pos;
  
  // From scroll
  wire [9:0] scrolladdr;
  wire [17:0] scroll_period;
  
  // From rendering
  wire collision;
  


  /* gamepad pmod */
  wire gamepad_is_present;
  wire gamepad_up;
  wire gamepad_x;
  wire gamepad_start;
	wire gamepad_pmod_latch = ui_in[4];
	wire gamepad_pmod_clk = ui_in[5];
	wire gamepad_pmod_data = ui_in[6];
  
  
  // ============================================================================
  // Output Assignments
  // ============================================================================
  
  // TinyVGA PMOD output
  assign uo_out = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};

  // Bidirectional pins unused
  assign uio_out = 8'b0;
  assign uio_oe = 8'b0;
  
  /* verilator lint_off UNUSEDSIGNAL */
  // Suppress unused signals warning for standard interface
  wire _unused_ok = &{ena, ui_in[3:2], uio_in};
  /* verilator lint_on UNUSEDSIGNAL */
  

  always @(posedge clk) begin
    if (gamepad_is_present)
      begin
        jump_button <= (gamepad_up || gamepad_x);
        reset_button <= gamepad_start;
      end
    else
      begin
        jump_button <= ~ui_in[0];
        reset_button <= ~ui_in[1];
      end
  end
    
  // ============================================================================
  // Module Instantiations
  // ============================================================================


      gamepad_pmod_single gamepad_pmod (
        // Inputs:
        .clk(clk),
        .rst_n(rst_n),
        .pmod_latch(gamepad_pmod_latch),
        .pmod_clk(gamepad_pmod_clk),
        .pmod_data(gamepad_pmod_data),

        // Outputs:
        .is_present(gamepad_is_present),
        .up(gamepad_up),
        .x(gamepad_x),
        .start(gamepad_start)
      );




  // VGA sync generator
  hvsync_generator hvsync_gen(
    .clk(clk),
    .reset(~rst_n),
    .hsync(hsync),
    .vsync(vsync),
    .display_on(display_on),
    .hpos(hpos),
    .vpos(vpos)
  );

  // Game Controller, controls the game state and logic
  game_controller game_ctrl(
    .clk(clk),
    .sys_rst(~rst_n),
    .reset_button(reset_button),
    .collision(collision),
    .scrolladdr(scrolladdr),
    .game_over(game_over),
    .game_reset(game_reset),
    .obstacle_pos(obstacle_pos),
    .speed_level(speed_level)
  );

  // Jump physics
  jumping jumping_inst (
    .jump(jump_button),
    .scroll_period(scroll_period),
    .jump_pos(jump_pos),
    .halt(game_over),
    .game_rst(game_reset),
    .clk(clk),
    .sys_rst(~rst_n)
  );

  // Scrolling logic
  scroll scroll_inst (
    .pos(scrolladdr),
    .period_out(scroll_period),
    .halt(game_over),
    .speed_level(speed_level),
    .game_rst(game_reset),
    .clk(clk),
    .sys_rst(~rst_n)
  );

  // Video Controller / Rendering engine, detects collisions
  rendering video_ctrl(
    .R(R),
    .G(G),
    .B(B),
    .collision(collision),
    .game_over(game_over),
    .obstacle_pos(obstacle_pos),
    .jump_pos(jump_pos),
    .vaddr(vpos),
    .haddr(hpos),
    .display_on(display_on),
    .clk(clk),
    .sys_rst(~rst_n)
  );

endmodule
