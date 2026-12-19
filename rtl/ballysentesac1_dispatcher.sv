//  Copyright (C) 2026 Rodimus

module ballysentesac1_dispatcher
(
    input  logic        clk,
    input  logic        reset,
    input  logic        pause,
    input  logic  [7:0] variant,
    input  logic  [7:0] core_byte,
    input  logic  [7:0] game_flags2,
    output logic        ce_pix,

    input  logic [63:0] in_ports,

    // value the reference driver reads from AN0..AN3 once a frame (relative axes: that frame's delta; AD sticks: the
    // absolute value, offset binary 0x80 = rest unless the set is signed), and the FAKEX / FAKEY crosshair (nstocker)
    input  logic [31:0] analog,
    input  logic  [7:0] gun_x,
    input  logic  [7:0] gun_y,

    // NVRAM (rtl/mister_custom/nvram.v at the top level): ioctl index-4 bytes load the two X2212 E2 arrays (nibble per byte,
    // 0x000-0x0FF nov0, 0x100-0x1FF nov1), nv_addr reads them back for the save; nv_pause = nvram.v pausing the CPU to save
    // (the board stores SRAM -> E2 first, as the NOVRAM's power-down store does)
    input  logic        nv_pause,
    input  logic        nv_wr,
    input  logic  [8:0] nv_addr,
    output logic  [7:0] nv_q,

    input  logic [24:0] ioctl_addr,
    input  logic  [7:0] ioctl_dout,
    input  logic        ioctl_wr0,

    // DDR3 index-0 image (top level ddr_rom, ROM_DDR = 1): row port (here: the banked 6809 program, through rom_rows) and
    // byte port (unused: tied off).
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

    output logic signed [15:0] audio_l,
    output logic signed [15:0] audio_r,

    input  logic [15:0] hs_address,
    input  logic  [7:0] hs_data_in,
    output logic  [7:0] hs_data_out,
    input  logic        hs_write
);

// variant byte (MRA game-ID block): 0 = no game (also during the ROM download: the board is held in reset); 1..7 = the
// SAC-1 board: 1 SAC-1 plain, 2 teamht, 3 grudge, 4 st1002, 5 spiker, 6 shrike, 7 rescraid (board-level differences only).
wire is_sac1 = variant != 8'd0;
wire is_shrike = variant == 8'd6;

/////////////////////////////  Shared CPU / sound chip pool  /////////////////////////////

// slot m6809_0 (MC6809E, E / Q from the board; clk is 40 MHz: E / Q 1.25 MHz = /32, a quarter cycle (8 clocks) apart): main CPU of every set, all variants.
chip_pool_pkg::m6809_i_t sac1_m6809_0_i, m6809_0_i;
chip_pool_pkg::m6809_o_t m6809_0_o;
m6809sv #(.MODEL("MC6809E")) m6809_0
(
    .clk(clk), .cen4(1'b0), .e_in(m6809_0_i.e), .q_in(m6809_0_i.q), .reset_n(m6809_0_i.reset_n), .halt_n(m6809_0_i.halt_n),
    .nmi_n(m6809_0_i.nmi_n), .firq_n(m6809_0_i.firq_n), .irq_n(m6809_0_i.irq_n), .mrdy(1'b1), .dmabreq_n(1'b1),
    .tsc(m6809_0_i.tsc), .d(m6809_0_i.d),
    .a(m6809_0_o.a), .dout(m6809_0_o.dout), .rw(m6809_0_o.rw), .ba(m6809_0_o.ba), .bs(m6809_0_o.bs), .e(m6809_0_o.e),
    .q(m6809_0_o.q), .lic(m6809_0_o.lic), .avma(m6809_0_o.avma), .busy(m6809_0_o.busy), .drive(m6809_0_o.drive)
);

// slot z80_0 (Z80A, 4 MHz = clk / 10): Sente 6VB sound board CPU, all variants (the board gives the clock enable).
chip_pool_pkg::z80_i_t sac1_z80_0_i, z80_0_i;
chip_pool_pkg::z80_o_t z80_0_o;
logic z80_0_reset_n;
t80sv_z80 #(.MODE(0)) z80_0 (.clk(clk), .reset_n(z80_0_reset_n), .i(z80_0_i), .o(z80_0_o));

// slot m68k_0 (MC68000, 8 MHz = clk / 5): Shrike Avenger co-processor (variant 6) only.
chip_pool_pkg::m68k_i_t sac1_m68k_0_i, m68k_0_i;
chip_pool_pkg::m68k_o_t m68k_0_o;
logic m68k_cen_p, m68k_cen_n;
logic [2:0] m68k_ph;
always_ff @(posedge clk) begin
    m68k_cen_p <= m68k_ph == 3'd4;
    m68k_cen_n <= m68k_ph == 3'd1;
    if (reset || m68k_ph == 3'd4) m68k_ph <= 3'd0;
    else                          m68k_ph <= m68k_ph + 3'd1;
end
m68ksv_fleet #(.CPU(68000), .RES(1)) m68k_0 (.clk(clk), .cen_p(m68k_cen_p), .cen_n(m68k_cen_n), .i(m68k_0_i), .o(m68k_0_o));

// slot adc0808_0 (ADC0808, 8 analog channels: trackball / paddle / pot axes): CPU board U6G, all variants.
chip_pool_pkg::adc0808_i_t sac1_adc0808_0_i, adc0808_0_i;
chip_pool_pkg::adc0808_o_t adc0808_0_o;
adc0808 #(.DIV(32)) adc0808_0
(
    .clk(clk), .reset(adc0808_0_i.reset), .start(adc0808_0_i.start), .ale(adc0808_0_i.ale), .aos(adc0808_0_i.aos),
    .rd(adc0808_0_i.rd), .addr(adc0808_0_i.addr), .vin(adc0808_0_i.vin),
    .dout(adc0808_0_o.dout), .eoc(adc0808_0_o.eoc), .eoc_ff(adc0808_0_o.eoc_ff)
);

// slot pit8253_0 (8253-5): Sente 6VB sound board PIT, all variants. Read and written by the sound Z80. Counters 1 / 2 on
// 2 MHz (clk / 20, board's clk_ce_each[2:1]), counter 0 on its own flip-flop-fed clock (clk_ce_each[0]); clk_ce unused.
chip_pool_pkg::pit8253_i_t sac1_pit8253_0_i, pit8253_0_i;
chip_pool_pkg::pit8253_o_t pit8253_0_o;
pit8253 pit8253_0
(
    .clk(clk), .rst(pit8253_0_i.rst), .cs(1'b1), .wr(pit8253_0_i.wr_en), .rd(pit8253_0_i.rd_en), .a(pit8253_0_i.a),
    .din(pit8253_0_i.din), .dout(pit8253_0_o.dout),
    .clk_ce({3{pit8253_0_i.clk_ce}} | pit8253_0_i.clk_ce_each), .gate(pit8253_0_i.gate), .out(pit8253_0_o.out)
);

// slots acia6850_0 / acia6850_1 (MC6850): the serial link, main board side (FIRQ) / Sente 6VB side (NMI), all variants;
// both clocked from the 6VB's 500 kHz (8 MHz / 16, board-made: main side inverted)
chip_pool_pkg::acia6850_i_t sac1_acia6850_0_i, acia6850_0_i, sac1_acia6850_1_i, acia6850_1_i;
chip_pool_pkg::acia6850_o_t acia6850_0_o, acia6850_1_o;
acia6850 acia6850_0
(
    .clk(clk), .rst(acia6850_0_i.rst), .cs(acia6850_0_i.cs), .wr(acia6850_0_i.wr), .rd(acia6850_0_i.rd), .rs(acia6850_0_i.rs),
    .din(acia6850_0_i.din), .dout(acia6850_0_o.dout), .txc_ce(acia6850_0_i.txc_ce), .txc_re(acia6850_0_i.txc_re),
    .rxc_ce(acia6850_0_i.rxc_ce), .cts_n(acia6850_0_i.cts_n), .dcd_n(acia6850_0_i.dcd_n), .rxd(acia6850_0_i.rxd),
    .txd(acia6850_0_o.txd), .rts_n(acia6850_0_o.rts_n), .irq_n(acia6850_0_o.irq_n)
);
acia6850 acia6850_1
(
    .clk(clk), .rst(acia6850_1_i.rst), .cs(acia6850_1_i.cs), .wr(acia6850_1_i.wr), .rd(acia6850_1_i.rd), .rs(acia6850_1_i.rs),
    .din(acia6850_1_i.din), .dout(acia6850_1_o.dout), .txc_ce(acia6850_1_i.txc_ce), .txc_re(acia6850_1_i.txc_re),
    .rxc_ce(acia6850_1_i.rxc_ce), .cts_n(acia6850_1_i.cts_n), .dcd_n(acia6850_1_i.dcd_n), .rxd(acia6850_1_i.rxd),
    .txd(acia6850_1_o.txd), .rts_n(acia6850_1_o.rts_n), .irq_n(acia6850_1_o.irq_n)
);

// slots x2212_0 / x2212_1 (X2212 256 x 4 NOVRAM): system (9B00) / cartridge (9C00) NOVRAM, all variants (rescraid: both at
// 9B00 as one byte). The nv_* port is the top level's (nvram.v load / save), never the board's.
chip_pool_pkg::x2212_i_t sac1_x2212_0_i, x2212_0_i, sac1_x2212_1_i, x2212_1_i;
chip_pool_pkg::x2212_o_t x2212_0_o, x2212_1_o;
x2212 x2212_0
(
    .clk(clk), .rst(x2212_0_i.rst), .cs(x2212_0_i.cs), .we(x2212_0_i.we), .a(x2212_0_i.a), .din(x2212_0_i.din), .dout(x2212_0_o.dout),
    .store_n(x2212_0_i.store_n), .recall_n(x2212_0_i.recall_n), .busy(x2212_0_o.busy),
    .nv_a(x2212_0_i.nv_a), .nv_din(x2212_0_i.nv_din), .nv_we(x2212_0_i.nv_we), .nv_dout(x2212_0_o.nv_dout)
);
x2212 x2212_1
(
    .clk(clk), .rst(x2212_1_i.rst), .cs(x2212_1_i.cs), .we(x2212_1_i.we), .a(x2212_1_i.a), .din(x2212_1_i.din), .dout(x2212_1_o.dout),
    .store_n(x2212_1_i.store_n), .recall_n(x2212_1_i.recall_n), .busy(x2212_1_o.busy),
    .nv_a(x2212_1_i.nv_a), .nv_din(x2212_1_i.nv_din), .nv_we(x2212_1_i.nv_we), .nv_dout(x2212_1_o.nv_dout)
);

// slot mm5837_0 (MM5837 noise source): Sente 6VB, all variants (shift clock from the board)
chip_pool_pkg::mm5837_i_t sac1_mm5837_0_i, mm5837_0_i;
chip_pool_pkg::mm5837_o_t mm5837_0_o;
mm5837 mm5837_0 (.clk(clk), .rst(mm5837_0_i.rst), .ce(mm5837_0_i.ce), .out(mm5837_0_o.out));

// slot cem3394_0 (CEM3394 x 6 voices, time-multiplexed on one datapath, Fs 40 kHz): the Sente 6VB synth, all variants
chip_pool_pkg::cem3394_i_t sac1_cem3394_0_i, cem3394_0_i;
chip_pool_pkg::cem3394_o_t cem3394_0_o;
cem3394 #(.VOICES(6)) cem3394_0
(
    .clk(clk), .rst(cem3394_0_i.rst), .wr(cem3394_0_i.wr), .voice(cem3394_0_i.voice), .rsel(cem3394_0_i.rsel),
    .dac(cem3394_0_i.dac), .ext_in(cem3394_0_i.ext_in), .cal_restart(cem3394_0_i.cal_restart), .cal_stop(cem3394_0_i.cal_stop),
    .smp(cem3394_0_o.smp), .voice_out(cem3394_0_o.voice_out), .mono_out(cem3394_0_o.mono_out), .cal_max(cem3394_0_o.cal_max),
    .cal_tick(cem3394_0_o.cal_tick), .cal_active(cem3394_0_o.cal_active), .ovf(cem3394_0_o.ovf)
);

assign m6809_0_i   = is_sac1 ? sac1_m6809_0_i : '0;
assign z80_0_i     = is_sac1 ? sac1_z80_0_i   : '0;
assign z80_0_reset_n = ~reset & is_sac1;
assign m68k_0_i    = (is_sac1 & is_shrike) ? sac1_m68k_0_i : '0;
assign adc0808_0_i = is_sac1 ? sac1_adc0808_0_i : '0;
assign pit8253_0_i = is_sac1 ? sac1_pit8253_0_i : '0;
assign acia6850_0_i = is_sac1 ? sac1_acia6850_0_i : '0;
assign acia6850_1_i = is_sac1 ? sac1_acia6850_1_i : '0;
assign mm5837_0_i  = is_sac1 ? sac1_mm5837_0_i : '0;
assign cem3394_0_i = is_sac1 ? sac1_cem3394_0_i : '0;
// NOVRAMs: the board's bus side; the nv_* side is the NVRAM loader / saver's in every variant (the E2 arrays keep their
// contents across games and resets, as the battery-free NOVRAM does)
always_comb begin
    x2212_0_i        = is_sac1 ? sac1_x2212_0_i : '0;
    x2212_1_i        = is_sac1 ? sac1_x2212_1_i : '0;
    if (!is_sac1) begin
        x2212_0_i.store_n  = 1'b1; x2212_0_i.recall_n = 1'b1;
        x2212_1_i.store_n  = 1'b1; x2212_1_i.recall_n = 1'b1;
    end
    x2212_0_i.nv_a   = nv_wr ? ioctl_addr[7:0] : nv_addr[7:0];
    x2212_0_i.nv_din = ioctl_dout[3:0];
    x2212_0_i.nv_we  = nv_wr && !ioctl_addr[8];
    x2212_1_i.nv_a   = nv_wr ? ioctl_addr[7:0] : nv_addr[7:0];
    x2212_1_i.nv_din = ioctl_dout[3:0];
    x2212_1_i.nv_we  = nv_wr && ioctl_addr[8];
end
logic nv_hi;
always_ff @(posedge clk) nv_hi <= nv_addr[8];
assign nv_q = {4'h0, nv_hi ? x2212_1_o.nv_dout : x2212_0_o.nv_dout};

/////////////////////////////  Shared ROM blocks  /////////////////////////////

// own read port (ROM_PARALLEL: the Z80 and the 68000 never wait for the sprite engine), index-0 decode is address-only:
//   gfx1      0x00000..0x1DFFF (120K max: shrike) sprite ROM: four blocks 64K + 32K + 16K + 8K behind one port gfx_a[16:0]
//   audiocpu  0x1E000..0x1FFFF (8K)  8002-10 sound ROM (sente6vb.zip)    port aud_a[12:0]
//   68k       0x20000..0x23FFF (16K) shrike 68k_hi 0x20000 / 68k_lo 0x22000 (byte planes)   port m68k_a[13:0]
// maincpu: 0x40000..0x7FFFF of the index-0 image, in DDR3 only (ddr_rom mirrors every index-0 byte). The 6809 reads it as 8-byte rows
// through rom_rows (one client): the board pulses sac1_rr_req with the index-0 byte address, keeps it until rr_gnt, the row arrives
// with rr_rdy / rr_q (ddr_rom ROW_INFL = 4 >= INFL = 1). A 1.25 MHz 6809 (32 clocks per E cycle) tolerates the latency.

logic [16:0] sac1_gfx_a, gfx_a;
logic  [7:0] gfx_d;
logic [12:0] sac1_aud_a;
logic  [7:0] aud_d;
logic [13:0] sac1_m68k_a;
logic  [7:0] m68k_d;

assign gfx_a = sac1_gfx_a;

function automatic int gfx_aw(input int n);
    case (n)
        0:       gfx_aw = 16;
        1:       gfx_aw = 15;
        2:       gfx_aw = 14;
        default: gfx_aw = 13;
    endcase
endfunction

function automatic int gfx_base(input int n);
    case (n)
        0:       gfx_base = 'h00000;
        1:       gfx_base = 'h10000;
        2:       gfx_base = 'h18000;
        default: gfx_base = 'h1C000;
    endcase
endfunction

logic [3:0][7:0] gfx_q;
logic      [1:0] gfx_sel;
genvar gn;
generate
    for (gn = 0; gn < 4; gn = gn + 1) begin : gfxblk
        localparam int AW = gfx_aw(gn);
        localparam logic [24:0] BASE = 25'(gfx_base(gn));
        dpram_dc #(.widthad_a(AW)) rom
        (
            .clock_a(clk), .address_a(ioctl_addr[AW-1:0]), .data_a(ioctl_dout), .wren_a(ioctl_wr0 && ioctl_addr[24:AW] == BASE[24:AW]),
            .q_a(),
            .clock_b(clk), .address_b(gfx_a[AW-1:0]), .data_b(8'd0), .wren_b(1'b0),
            .q_b(gfx_q[gn])
        );
    end
endgenerate
always_ff @(posedge clk) gfx_sel <= !gfx_a[16] ? 2'd0 : !gfx_a[15] ? 2'd1 : !gfx_a[14] ? 2'd2 : 2'd3;
assign gfx_d = gfx_q[gfx_sel];

dpram_dc #(.widthad_a(13)) rom_aud
(
    .clock_a(clk), .address_a(ioctl_addr[12:0]), .data_a(ioctl_dout), .wren_a(ioctl_wr0 && ioctl_addr[24:13] == 12'h00F),
    .q_a(),
    .clock_b(clk), .address_b(sac1_aud_a), .data_b(8'd0), .wren_b(1'b0),
    .q_b(aud_d)
);

dpram_dc #(.widthad_a(14)) rom_m68k
(
    .clock_a(clk), .address_a(ioctl_addr[13:0]), .data_a(ioctl_dout), .wren_a(ioctl_wr0 && ioctl_addr[24:14] == 11'd8),
    .q_a(),
    .clock_b(clk), .address_b(sac1_m68k_a), .data_b(8'd0), .wren_b(1'b0),
    .q_b(m68k_d)
);

// maincpu through DDR3: one client on the row port
logic        sac1_rr_req;
logic [24:0] sac1_rr_addr;
logic        rr_gnt, rr_rdy;
logic [63:0] rr_q;
rom_rows #(.N(1), .INFL(1)) maincpu_rows
(
    .clk(clk), .reset(reset),
    .req(sac1_rr_req & is_sac1), .addr(sac1_rr_addr), .gnt(rr_gnt), .rdy(rr_rdy), .q(rr_q),
    .row_req(ddr_row_req), .row_addr(ddr_row_addr), .row_q(ddr_row_q), .row_rdy(ddr_row_rdy)
);

/////////////////////////////  Shared RAM pool  /////////////////////////////

//   block 0 (32K, aw 15)  video RAM 0x0800-0x7FFF 4bpp framebuffer, 30K used (port A CPU, port B video)
//   block 1 (4K,  aw 12)  palette RAM 0x8000-0x8FFF (1024 x 12-bit colours, 4 bytes per entry, low nibbles R G B)
//   block 2 (2K,  aw 11)  main CPU RAM 0x0000-0x07FF (work + sprite list)
//   block 3 (16K, aw 14)  6VB sound RAM 2000-5FFF (option socket + program RAM; the 6VB program tests all of it)
//   block 4 (4K,  aw 12)  shrike only: 68000 shared RAM 0x18000-0x18FFF; 6809 window 0x9E00-0x9FFF aliases its low 512 B
//   block 5 (1K,  aw 10)  sprite line buffers (#unverified on hardware: two 256-pixel halves, built a line ahead; the board's
//                         sprite engine fills one half while the scan-out reads and clears the other)
// No private RAMs. The SAC-1 boards have no hiscore (NVRAM saves instead, MRA <nvram index="4">, 512 bytes).
localparam int RAM_BLOCKS = 6;

ram_pool_pkg::pram_i_t [RAM_BLOCKS-1:0] sac1_pr_i, pool_i;
ram_pool_pkg::pram_o_t [RAM_BLOCKS-1:0] pool_o;

assign pool_i = sac1_pr_i;

function automatic int ram_aw(input int n);
    case (n)
        0:       ram_aw = 15;
        1:       ram_aw = 12;
        2:       ram_aw = 11;
        3:       ram_aw = 14;
        4:       ram_aw = 12;
        default: ram_aw = 10;
    endcase
endfunction

genvar pn;
generate
    for (pn = 0; pn < RAM_BLOCKS; pn = pn + 1) begin : rpool
        localparam int AW = ram_aw(pn);
        dpram_dc #(.widthad_a(AW)) ram
        (
            .clock_a(clk), .address_a(pool_i[pn].a_addr[AW-1:0]), .data_a(pool_i[pn].a_d), .wren_a(pool_i[pn].a_we),
            .q_a(pool_o[pn].a_q),
            .clock_b(clk), .address_b(pool_i[pn].b_addr[AW-1:0]), .data_b(pool_i[pn].b_d), .wren_b(pool_i[pn].b_we),
            .q_b(pool_o[pn].b_q)
        );
    end
endgenerate

/////////////////////////////  Boards  /////////////////////////////

logic        s_ce, s_hs, s_vs, s_hb, s_vb;
logic signed [15:0] s_audio;
logic  [7:0] s_r, s_g, s_b;

sac1_board sac1
(
    .clk(clk),
    .reset(reset | ~is_sac1),
    .pause(pause),
    .variant(variant),
    .core_byte(core_byte),
    .flags2(game_flags2),
    .ce_pix(s_ce),
    .in_ports(in_ports),
    .analog(analog),
    .gun_x(gun_x),
    .gun_y(gun_y),
    .nv_pause(nv_pause),
    .gfx_a(sac1_gfx_a),
    .gfx_d(gfx_d),
    .aud_a(sac1_aud_a),
    .aud_d(aud_d),
    .m68k_a(sac1_m68k_a),
    .m68k_d(m68k_d),
    .rr_req(sac1_rr_req),
    .rr_addr(sac1_rr_addr),
    .rr_gnt(rr_gnt),
    .rr_rdy(rr_rdy),
    .rr_q(rr_q),
    .crt_flip(crt_flip),
    .h_adj(h_adj),
    .v_adj(v_adj),
    .video_r(s_r),
    .video_g(s_g),
    .video_b(s_b),
    .video_hs(s_hs),
    .video_vs(s_vs),
    .video_hblank(s_hb),
    .video_vblank(s_vb),
    .m6809_0_i(sac1_m6809_0_i),
    .m6809_0_o(m6809_0_o),
    .z80_0_i(sac1_z80_0_i),
    .z80_0_o(z80_0_o),
    .pit8253_0_i(sac1_pit8253_0_i),
    .pit8253_0_o(pit8253_0_o),
    .m68k_0_i(sac1_m68k_0_i),
    .m68k_0_o(m68k_0_o),
    .adc0808_0_i(sac1_adc0808_0_i),
    .adc0808_0_o(adc0808_0_o),
    .acia6850_0_i(sac1_acia6850_0_i),
    .acia6850_0_o(acia6850_0_o),
    .acia6850_1_i(sac1_acia6850_1_i),
    .acia6850_1_o(acia6850_1_o),
    .x2212_0_i(sac1_x2212_0_i),
    .x2212_0_o(x2212_0_o),
    .x2212_1_i(sac1_x2212_1_i),
    .x2212_1_o(x2212_1_o),
    .mm5837_0_i(sac1_mm5837_0_i),
    .mm5837_0_o(mm5837_0_o),
    .cem3394_0_i(sac1_cem3394_0_i),
    .cem3394_0_o(cem3394_0_o),
    .audio(s_audio),
    .pr_i(sac1_pr_i),
    .pr_o(pool_o)
);

assign ce_pix       = s_ce;
assign video_r      = s_r;
assign video_g      = s_g;
assign video_b      = s_b;
assign video_hs     = s_hs;
assign video_vs     = s_vs;
assign video_hblank = s_hb;
assign video_vblank = s_vb;
assign audio_l      = s_audio;
assign audio_r      = s_audio;
assign hs_data_out  = 8'd0;
assign ddr_byte_en   = 1'b0;
assign ddr_byte_addr = 25'd0;

endmodule
