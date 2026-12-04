/*
 * UPBC 8-cell cellular automaton for Tiny Tapeout (GlobalFoundries)
 * SPDX-License-Identifier: Apache-2.0
 *
 * Eight cells in a ring (wrap-around) shown on uo_out. On every tick each
 * cell becomes rule[{left, self, right}] (Wolfram numbering).
 *
 * ui_in:
 *   [2:0] preset rule (used when uio_in == 0):
 *         0=30 1=90 2=110 3=45 4=54 5=150 6=184 7=22
 *   [3]   RUN    1 = evolve, 0 = pause
 *   [4]   SEED   0 = single centre cell, 1 = pseudo-random (LFSR)
 *   [5]   RESEED rising edge reloads the seed without a full reset
 *   [7:6] SPEED  tick every 1 / 16 / 256 / 4096 clock cycles
 * uio_in: custom rule byte. If non-zero it overrides the preset.
 */

`default_nettype none

module tt_um_upbc_ca8 (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  wire [2:0] preset   = ui_in[2:0];
  wire       run      = ui_in[3];
  wire       seed_rnd = ui_in[4];
  wire [1:0] speed    = ui_in[7:6];

  // Preset rules (Wolfram numbering)
  function [7:0] preset_rule(input [2:0] p);
    case (p)
      3'd0: preset_rule = 8'd30;
      3'd1: preset_rule = 8'd90;
      3'd2: preset_rule = 8'd110;
      3'd3: preset_rule = 8'd45;
      3'd4: preset_rule = 8'd54;
      3'd5: preset_rule = 8'd150;
      3'd6: preset_rule = 8'd184;
      default: preset_rule = 8'd22;
    endcase
  endfunction

  wire [7:0] rule = (uio_in != 8'd0) ? uio_in : preset_rule(preset);

  // Free-running 8-bit LFSR (x^8 + x^6 + x^5 + x^4 + 1) used for random seeds
  reg [7:0] lfsr;
  wire      fb = lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3];
  always @(posedge clk) begin
    if (!rst_n) lfsr <= 8'hA5;
    else        lfsr <= {lfsr[6:0], fb};
  end

  // Tick divider
  reg [11:0] div;
  always @(posedge clk) begin
    if (!rst_n) div <= 12'd0;
    else        div <= div + 12'd1;
  end
  wire tick = (speed == 2'd0) ? 1'b1 :
              (speed == 2'd1) ? (div[3:0]  == 4'd0) :
              (speed == 2'd2) ? (div[7:0]  == 8'd0) :
                                (div[11:0] == 12'd0);

  // RESEED rising-edge detector (2-flop synchroniser + edge)
  reg [2:0] rs_sync;
  always @(posedge clk) begin
    if (!rst_n) rs_sync <= 3'b000;
    else        rs_sync <= {rs_sync[1:0], ui_in[5]};
  end
  wire reseed = rs_sync[1] & ~rs_sync[2];

  // Seed value: never all-zero
  wire [7:0] seed = seed_rnd ? ((lfsr == 8'd0) ? 8'h18 : lfsr) : 8'h10;

  // Cells and next-state logic
  reg  [7:0] cells;
  wire [7:0] left  = {cells[0], cells[7:1]};   // left[i]  = cells[i+1] (wrapped)
  wire [7:0] right = {cells[6:0], cells[7]};   // right[i] = cells[i-1] (wrapped)

  wire [7:0] nxt;
  genvar g;
  generate
    for (g = 0; g < 8; g = g + 1) begin : g_cell
      assign nxt[g] = rule[{left[g], cells[g], right[g]}];
    end
  endgenerate

  always @(posedge clk) begin
    if (!rst_n || reseed) cells <= seed;
    else if (run && tick) cells <= nxt;
  end

  assign uo_out  = cells;
  assign uio_out = 8'd0;
  assign uio_oe  = 8'd0;   // uio pins are inputs (custom rule byte)

  wire _unused = &{ena, 1'b0};

endmodule
