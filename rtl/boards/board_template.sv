//============================================================================
//  board_template.sv - BallySenteSAC1 board template (NOT in files.qip, never compiled).
//  Copyright (C) 2026 Rodimus
//
//  Boards never instantiate a CPU, sound chip, ROM store or board RAM. Drive the pool ports. Copy this file to start a board.
//  Pools: rtl/ballysentesac1_dispatcher.sv (chip_pool_pkg slots, Shared ROM blocks, Shared RAM pool rpool).
//  Boards go in rtl/boards/<board>/; replace the board's tie-off in the dispatcher.
//  Add one output chip_pool_pkg::<chip>_i_t <chip>_<n>_i / input chip_pool_pkg::<chip>_o_t <chip>_<n>_o pair per pool slot,
//  widen rom_a / pr_i / pr_o to the dispatcher's ROM_AW / RAM_BLOCKS.
//  CRT Flip is mandatory: crt_flip mirrors the picture 180 degrees inside the board (HDMI follows).
//============================================================================

module board_template
(
    input  logic        clk,
    input  logic        reset,
    input  logic        pause,
    output logic        ce_pix,

    input  logic [47:0] in_ports,

    output logic [18:0] rom_a,
    input  logic  [7:0] rom_d,

    // DDR3 index-0 image (only with the top level's ROM_DDR = 1; delete otherwise): rom_rows for row reads
    output logic        ddr_row_req,
    output logic [24:0] ddr_row_addr,
    input  logic [63:0] ddr_row_q,
    input  logic        ddr_row_rdy,
    output logic        ddr_byte_en,
    output logic [24:0] ddr_byte_addr,
    input  logic  [7:0] ddr_byte_q,
    input  logic        ddr_byte_rdy,

    input  logic        crt_flip,
    input  logic  [3:0] h_adj,
    input  logic  [3:0] v_adj,

    output logic  [7:0] video_r,
    output logic  [7:0] video_g,
    output logic  [7:0] video_b,
    output logic        video_hs,
    output logic        video_vs,
    output logic        video_hblank,
    output logic        video_vblank,

    output logic signed [15:0] audio,

    input  logic [15:0] hs_address,
    input  logic  [7:0] hs_data_in,
    output logic  [7:0] hs_data_out,
    input  logic        hs_write,

    // pool slots (dispatcher "Shared CPU / sound chip pool"); drive the *_i bus, read the *_o bus
    output chip_pool_pkg::m6809_i_t     m6809_0_i,      // MC6809E main CPU (E / Q from this board)
    input  chip_pool_pkg::m6809_o_t     m6809_0_o,
    output chip_pool_pkg::z80_i_t       z80_0_i,        // Z80A sound CPU (this board gives the clock enable)
    input  chip_pool_pkg::z80_o_t       z80_0_o,
    output chip_pool_pkg::m68k_i_t      m68k_0_i,       // MC68000 (shrike only)
    input  chip_pool_pkg::m68k_o_t      m68k_0_o,
    output chip_pool_pkg::adc0808_i_t   adc0808_0_i,    // ADC0808 (analog controls)
    input  chip_pool_pkg::adc0808_o_t   adc0808_0_o,
    output chip_pool_pkg::pit8253_i_t   pit8253_0_i,    // 8253 sound board PIT (counter 0 on clk_ce_each[0], 1 / 2 at 2 MHz)
    input  chip_pool_pkg::pit8253_o_t   pit8253_0_o,
    output chip_pool_pkg::acia6850_i_t  acia6850_0_i,   // 6850 main board side of the sound link
    input  chip_pool_pkg::acia6850_o_t  acia6850_0_o,
    output chip_pool_pkg::acia6850_i_t  acia6850_1_i,   // 6850 Sente 6VB side
    input  chip_pool_pkg::acia6850_o_t  acia6850_1_o,
    output chip_pool_pkg::x2212_i_t     x2212_0_i,      // X2212 system NOVRAM (nv_* side belongs to the dispatcher)
    input  chip_pool_pkg::x2212_o_t     x2212_0_o,
    output chip_pool_pkg::x2212_i_t     x2212_1_i,      // X2212 cartridge NOVRAM
    input  chip_pool_pkg::x2212_o_t     x2212_1_o,
    output chip_pool_pkg::mm5837_i_t    mm5837_0_i,     // MM5837 6VB noise source
    input  chip_pool_pkg::mm5837_o_t    mm5837_0_o,
    output chip_pool_pkg::cem3394_i_t   cem3394_0_i,    // CEM3394 x 6 voices (6VB synth)
    input  chip_pool_pkg::cem3394_o_t   cem3394_0_o,

    output ram_pool_pkg::pram_i_t [5:0] pr_i,           // RAM_BLOCKS = 6: see the dispatcher's block map
    input  ram_pool_pkg::pram_o_t [5:0] pr_o
);

assign ce_pix       = 1'b0;
assign rom_a        = '0;
assign video_r      = 8'd0;
assign video_g      = 8'd0;
assign video_b      = 8'd0;
assign video_hs     = 1'b0;
assign video_vs     = 1'b0;
assign video_hblank = 1'b1;
assign video_vblank = 1'b1;
assign audio        = 16'sd0;
assign hs_data_out  = 8'd0;
assign ddr_row_req  = 1'b0;
assign ddr_row_addr = 25'd0;
assign ddr_byte_en  = 1'b0;
assign ddr_byte_addr = 25'd0;
assign pr_i         = '0;
assign m6809_0_i    = '0;
assign z80_0_i      = '0;
assign m68k_0_i     = '0;
assign adc0808_0_i  = '0;
assign pit8253_0_i  = '0;
assign acia6850_0_i = '0;
assign acia6850_1_i = '0;
assign x2212_0_i    = '0;
assign x2212_1_i    = '0;
assign mm5837_0_i   = '0;
assign cem3394_0_i  = '0;

endmodule
