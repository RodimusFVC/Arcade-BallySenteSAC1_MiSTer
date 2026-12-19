//  Copyright (C) 2026 Rodimus
//  Based on MAME bally/balsente.cpp (Aaron Giles, BSD-3-Clause)

module sac1_board
(
    input  logic        clk,
    input  logic        reset,
    input  logic        pause,
    input  logic  [7:0] variant,
    input  logic  [7:0] core_byte,
    input  logic  [7:0] flags2,
    output logic        ce_pix,

    input  logic [63:0] in_ports,
    input  logic [31:0] analog,
    input  logic  [7:0] gun_x,
    input  logic  [7:0] gun_y,
    input  logic        nv_pause,

    output logic [16:0] gfx_a,
    input  logic  [7:0] gfx_d,
    output logic [12:0] aud_a,
    input  logic  [7:0] aud_d,
    output logic [13:0] m68k_a,
    input  logic  [7:0] m68k_d,

    output logic        rr_req,
    output logic [24:0] rr_addr,
    input  logic        rr_gnt,
    input  logic        rr_rdy,
    input  logic [63:0] rr_q,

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

    output chip_pool_pkg::m6809_i_t     m6809_0_i,
    input  chip_pool_pkg::m6809_o_t     m6809_0_o,
    output chip_pool_pkg::z80_i_t       z80_0_i,
    input  chip_pool_pkg::z80_o_t       z80_0_o,
    output chip_pool_pkg::pit8253_i_t   pit8253_0_i,
    input  chip_pool_pkg::pit8253_o_t   pit8253_0_o,
    output chip_pool_pkg::m68k_i_t      m68k_0_i,
    input  chip_pool_pkg::m68k_o_t      m68k_0_o,
    output chip_pool_pkg::adc0808_i_t   adc0808_0_i,
    input  chip_pool_pkg::adc0808_o_t   adc0808_0_o,
    output chip_pool_pkg::acia6850_i_t  acia6850_0_i,
    input  chip_pool_pkg::acia6850_o_t  acia6850_0_o,
    output chip_pool_pkg::acia6850_i_t  acia6850_1_i,
    input  chip_pool_pkg::acia6850_o_t  acia6850_1_o,
    output chip_pool_pkg::x2212_i_t     x2212_0_i,
    input  chip_pool_pkg::x2212_o_t     x2212_0_o,
    output chip_pool_pkg::x2212_i_t     x2212_1_i,
    input  chip_pool_pkg::x2212_o_t     x2212_1_o,
    output chip_pool_pkg::mm5837_i_t    mm5837_0_i,
    input  chip_pool_pkg::mm5837_o_t    mm5837_0_o,
    output chip_pool_pkg::cem3394_i_t   cem3394_0_i,
    input  chip_pool_pkg::cem3394_o_t   cem3394_0_o,
    output logic signed [15:0] audio,

    output ram_pool_pkg::pram_i_t [5:0] pr_i,
    input  ram_pool_pkg::pram_o_t [5:0] pr_o
);

wire is_teamht   = variant == 8'd2;
wire is_grudge   = variant == 8'd3;
wire is_st1002   = variant == 8'd4 || variant == 8'd5;
wire is_spiker   = variant == 8'd5;
wire is_shrike   = variant == 8'd6;
wire is_rescraid = variant == 8'd7;

wire [5:0] cd_mask  = core_byte[5:0];
wire       rom_big  = core_byte[6];
wire       swap     = core_byte[7];
wire [1:0] adc_sh   = flags2[1:0];
wire       adc_raw  = flags2[2];
wire [1:0] gfx_size = flags2[4:3];
wire       stomp    = flags2[5];
wire       shooter  = flags2[6];

logic [2:0] pd;
logic [8:0] hc, vc;
always_ff @(posedge clk) begin
    pd <= pd + 3'd1;
    if (pd == 3'd7) begin
        if (hc == 9'd319) begin
            hc <= 9'd0;
            vc <= (vc == 9'd263) ? 9'd0 : vc + 9'd1;
        end else
            hc <= hc + 9'd1;
    end
end
wire slot_start = pd == 3'd0;
wire line_start = slot_start && hc == 9'd0;
assign ce_pix = pd == 3'd3;

wire vblank_raw = vc >= 9'd256 || vc < 9'd16;

wire [8:0] sy = crt_flip ? 9'd271 - vc : vc;
wire [7:0] sx = crt_flip ? 8'd255 - hc[7:0] : hc[7:0];
wire [8:0] sy_next_raw = crt_flip ? sy - 9'd1 : sy + 9'd1;

wire [8:0] hs_at  = 9'd272 + {{5{h_adj[3]}}, h_adj};
wire [9:0] vs_sum = 10'd266 + {{6{v_adj[3]}}, v_adj};
wire [8:0] vs_at  = (vs_sum >= 10'd264) ? 9'(vs_sum - 10'd264) : vs_sum[8:0];
wire [8:0] vs_end = (vs_at >= 9'd260) ? vs_at - 9'd260 : vs_at + 9'd4;
wire       vs_now = (vs_at < vs_end) ? (vc >= vs_at && vc < vs_end) : (vc >= vs_at || vc < vs_end);

logic [4:0] c;
logic       stall;
logic       e_fall_now;
always_ff @(posedge clk) begin
    if (reset) begin
        c          <= 5'd1;
        e_fall_now <= 1'b0;
    end else begin
        e_fall_now <= 1'b0;
        if (!pause && !stall) begin
            c <= c + 5'd1;
            if (c == 5'd31) e_fall_now <= 1'b1;
        end
    end
end
wire e_lvl = c[4];
wire q_lvl = c[4] ^ c[3];

logic [15:0] la;
logic        lrw, lvalid;
always_ff @(posedge clk) begin
    if (reset) begin
        lvalid <= 1'b0;
        lrw    <= 1'b1;
        la     <= 16'hFFFF;
    end else if (!pause && !stall && c == 5'd12) begin
        la     <= m6809_0_o.a;
        lrw    <= m6809_0_o.rw;
        lvalid <= m6809_0_o.drive;
    end
end
wire [7:0] wd = m6809_0_o.dout;

wire sel_ram    = la[15:11] == 5'b00000;
wire sel_vram   = la[15] == 1'b0 && la[14:11] != 4'b0000;
wire sel_pal    = la[15:12] == 4'h8;
wire sel_adcs   = la[15:3] == 13'h1200;
wire sel_adcd   = la[15:1] == 15'h4A00;
wire sel_tmx    = la == 16'h9404 && is_teamht;
wire sel_latch  = la[15:7] == 9'h130;
wire sel_bank   = la[15:5] == 11'h4C5;
wire sel_palsel = la[15:5] == 11'h4C6;
wire sel_in     = la[15:2] == 14'h2640;
wire sel_rand   = la[15:2] == 14'h2680;
wire sel_acia   = la[15:1] == 15'h4D02;
wire sel_nov0   = la[15:8] == 8'h9B;
wire sel_nov1   = la[15:8] == 8'h9C && !is_rescraid;
wire sel_shr    = la[15:9] == 7'h4F && is_shrike;
wire sel_bank2  = la == 16'h9F00 && is_st1002;
wire sel_spk    = la[15:4] == 12'h9F8 && is_spiker;
wire sel_rom    = la[15:13] >= 3'd5;

wire wr_now = e_fall_now && lvalid && !lrw;

logic nov_busy_d;
always_ff @(posedge clk) nov_busy_d <= x2212_0_o.busy | x2212_1_o.busy;
wire nov_wait = lvalid && (sel_nov0 || sel_nov1) && (x2212_0_o.busy || x2212_1_o.busy || nov_busy_d);
wire rd_now = e_fall_now && lvalid &&  lrw;

logic [3:0] bank_ab, bank_cd;
logic       bank_ef;
wire  [2:0] kcd    = bank_cd[2:0];
wire        cd_com = kcd[2] & kcd[1] | ~cd_mask[kcd];
logic [17:0] rom_off;
always_comb begin
    case (la[14:13])
        2'd1:    rom_off = {bank_ab[3], 1'b0, bank_ab[2:1], bank_ab[0] ^ swap, la[12:0]};
        2'd2:    rom_off = cd_com ? {bank_cd[3], 3'b111, swap, la[12:0]}
                                  : {bank_cd[3], 1'b1, kcd[2:1], kcd[0] ^ swap, la[12:0]};
        default: rom_off = {bank_ef, 3'b111, ~swap, la[12:0]};
    endcase
end
wire [24:0] rom_addr = {6'd0, 1'b1, rom_off};
wire [21:0] need_row = rom_addr[24:3];

logic [21:0] tag0, tag1, pf_row, out_row;
logic        val0, val1, mru;
logic [63:0] row0, row1;
logic  [1:0] rs;
logic        out_dem;
wire hit0 = val0 && tag0 == need_row;
wire hit1 = val1 && tag1 == need_row;
wire rom_cycle = lvalid && lrw && sel_rom && c >= 5'd13;
wire rom_miss  = rom_cycle && !hit0 && !hit1;
wire [21:0] pf_want = need_row + 22'd1;
wire pf_cached = (val0 && tag0 == pf_want) || (val1 && tag1 == pf_want);
assign stall = !reset && c == 5'd31 && (rom_miss || nov_wait);
wire [63:0] row_hit = hit0 ? row0 : row1;
wire  [7:0] rom_byte = row_hit[{la[2:0], 3'b000} +: 8];

always_ff @(posedge clk) begin
    if (reset) begin
        val0 <= 1'b0; val1 <= 1'b0; mru <= 1'b0; rs <= 2'd0; rr_req <= 1'b0; out_dem <= 1'b0;
    end else begin
        rr_req <= 1'b0;
        if (rom_cycle && (hit0 || hit1)) mru <= hit1;
        case (rs)
            2'd0: if (rom_miss) begin
                      rr_req <= 1'b1; rr_addr <= {need_row, 3'b000}; out_row <= need_row; out_dem <= 1'b1; rs <= 2'd1;
                  end else if (rom_cycle && !pf_cached) begin
                      rr_req <= 1'b1; rr_addr <= {pf_want, 3'b000}; out_row <= pf_want; out_dem <= 1'b0; rs <= 2'd1;
                  end
            2'd1: if (rr_gnt) rs <= 2'd2;
            default: if (rr_rdy) begin
                      rs <= 2'd0;
                      if (mru) begin row0 <= rr_q; tag0 <= out_row; val0 <= 1'b1; if (out_dem) mru <= 1'b0; end
                      else     begin row1 <= rr_q; tag1 <= out_row; val1 <= 1'b1; if (out_dem) mru <= 1'b1; end
                  end
        endcase
    end
end

logic [7:0] outl;
logic [1:0] palbank, palbank_pend;
logic [8:0] pal_at;
logic       pal_pend;
logic [7:0] tmx_in;
logic [7:0] spk_bits, spk_bg, spk_col;
logic       spr_bank;
logic [7:0] grudge_res;
logic [7:0] grudge_last0, grudge_last1, grudge_last2;
logic [7:0] shoot_x, shoot_y;
logic [3:0] nst_bits;
logic       irq, irq_first;
logic [31:0] an_cache;
logic [23:0] dan_cache;

wire [8:0] pal_line = (vc <= 9'd239) ? vc + 9'd16 : 9'd16;

wire [7:0] spk_rot  = {spk_bits[6:4], spk_bits[7], spk_bits[2:0], spk_bits[3]};
wire [7:0] spk_left = spk_rot[4] ? spk_col : spk_bg;
wire [7:0] spk_rght = spk_rot[0] ? spk_col : spk_bg;

wire signed [7:0] w0d = analog[7:0]   - grudge_last0;
wire signed [7:0] w1d = analog[15:8]  - grudge_last1;
wire signed [7:0] w2d = analog[23:16] - grudge_last2;

wire irq_line = (vc == 9'd64 || vc == 9'd128 || vc == 9'd192 || vc == 9'd256 || (irq_first && vc == 9'd0));
wire [1:0] irq_k = vc[7:6] - 2'd1;
wire [7:0] tmp_x = shoot_x << irq_k;
wire [7:0] tmp_y = shoot_y << irq_k;

always_ff @(posedge clk) begin
    if (reset) begin
        outl <= 8'd0; palbank <= 2'd0; pal_pend <= 1'b0; bank_ab <= 4'd0; bank_cd <= 4'd0; bank_ef <= 1'b0;
        spk_bits <= 8'd0; spk_bg <= 8'd0; spk_col <= 8'd0; spr_bank <= 1'b0; grudge_res <= 8'd0;
        irq <= 1'b0; irq_first <= 1'b1; tmx_in <= 8'hFF; nst_bits <= 4'd0;
    end else begin
        if (line_start && vc == 9'd256) begin
            an_cache  <= analog;
            dan_cache <= in_ports[55:32];
        end
        if (line_start && pal_pend && vc == pal_at) begin
            palbank  <= palbank_pend;
            pal_pend <= 1'b0;
        end
        if (line_start && irq_line) begin
            irq       <= 1'b1;
            irq_first <= 1'b0;
            if (is_grudge && grudge_res[7]) begin
                grudge_last0 <= analog[7:0];
                grudge_last1 <= analog[15:8];
                grudge_last2 <= analog[23:16];
                grudge_res   <= 8'hFF ^ ((w0d != 0) ? (8'h01 ^ ((w0d > 0) ? 8'h02 : 8'h00)) : 8'h00)
                                      ^ ((w1d != 0) ? (8'h04 ^ ((w1d > 0) ? 8'h08 : 8'h00)) : 8'h00)
                                      ^ ((w2d != 0) ? (8'h10 ^ ((w2d > 0) ? 8'h20 : 8'h00)) : 8'h00);
            end
            if (shooter && vc != 9'd0) begin
                if (vc == 9'd64) begin
                    shoot_x  <= gun_x;
                    shoot_y  <= gun_y;
                    nst_bits <= {gun_x[7], gun_x[3], gun_y[7], gun_y[3]};
                end else
                    nst_bits <= {tmp_x[7], tmp_x[3], tmp_y[7], tmp_y[3]};
            end
        end
        if (slot_start && hc == 9'd256) irq <= 1'b0;

        if (wr_now) begin
            if (sel_latch) outl[la[4:2]] <= wd[7];
            if (sel_bank) begin
                bank_ab <= {1'b0, wd[6:4]};
                bank_cd <= {1'b0, wd[6:4]};
                bank_ef <= 1'b0;
            end
            if (sel_bank2) begin
                if (wd[5]) begin
                    bank_ab <= {rom_big & wd[7], wd[2:0]};
                    bank_cd <= 4'd6;
                    bank_ef <= 1'b0;
                end else begin
                    bank_ab <= {rom_big & wd[7], wd[2:0]};
                    bank_cd <= {rom_big & wd[7], wd[2:0]};
                    bank_ef <= rom_big & wd[7];
                end
            end
            if (sel_palsel && wd[1:0] != (pal_pend ? palbank_pend : palbank)) begin
                palbank_pend <= wd[1:0];
                pal_at       <= pal_line;
                pal_pend     <= 1'b1;
            end
            if (sel_adcs && is_teamht) begin
                case (la[2:0])
                    3'd4: tmx_in <= in_ports[39:32];
                    3'd5: tmx_in <= in_ports[47:40];
                    3'd6: tmx_in <= in_ports[55:48];
                    3'd7: tmx_in <= in_ports[63:56];
                    default: ;
                endcase
            end
            if (sel_spk) begin
                if (la[3:0] == 4'd0) spk_bits <= wd;
                if (la[3:0] == 4'd1) spk_bg   <= wd;
                if (la[3:0] == 4'd2) spk_col  <= wd;
            end
            if (sel_shr && la[8:0] == 9'h001) spr_bank <= ~wd[0];
        end
        if (rd_now) begin
            if (sel_spk) begin
                spk_bits <= spk_rot;
                spk_bg   <= 8'd0;
            end
            if (sel_adcd && la[0] == 1'b0 && is_grudge) grudge_res <= grudge_res | 8'h80;
        end
    end
end
assign m6809_0_i.irq_n = ~irq;

logic [16:0] px, pidx;
logic  [3:0] psteps;
logic        podd;
always_ff @(posedge clk) begin
    if (reset) begin
        px <= 17'd0; pidx <= 17'd0; psteps <= 4'd0; podd <= 1'b0;
    end else begin
        if (e_fall_now) begin
            psteps <= psteps + (podd ? 4'd13 : 4'd12) - ((psteps != 4'd0) ? 4'd1 : 4'd0);
            podd   <= ~podd;
        end else if (psteps != 4'd0)
            psteps <= psteps - 4'd1;
        if (psteps != 4'd0) begin
            pidx <= pidx + 17'd1;
            px   <= (pidx == 17'h1FFFF) ? 17'd0 : 17'((px << 7) + (px >> 10) + 17'h18000);
        end
    end
end

logic [63:0] vin;
genvar an;
generate
    for (an = 0; an < 8; an = an + 1) begin : g_vin
        wire signed  [7:0] a8  = an_cache[(an / 2) * 8 +: 8];
        wire signed [10:0] sh  = $signed({{3{a8[7]}}, a8}) <<< adc_sh;
        wire signed [10:0] pu  = (sh < 0) ? sh - 11'sd8 : (sh > 0) ? sh + 11'sd8 : sh;
        wire signed [10:0] cl  = (pu < -11'sd255) ? -11'sd255 : (pu > 11'sd255) ? 11'sd255 : pu;
        wire         [10:0] mg = (cl < 0) ? 11'(-cl) : 11'(cl);
        wire         [7:0] dan, anr;
        if (an < 3) begin : g_dan
            assign dan = dan_cache[an * 8 +: 8];
        end else begin : g_nodan
            assign dan = 8'd0;
        end
        if (an < 4) begin : g_anr
            assign anr = an_cache[an * 8 +: 8];
        end else begin : g_noanr
            assign anr = 8'd0;
        end
        assign vin[an * 8 +: 8] = adc_raw ? (stomp ? dan : anr) : ((an % 2) == 0) ? ((cl < 0) ? 8'hFF : 8'h00) : mg[7:0];
    end
endgenerate

assign adc0808_0_i.reset = reset;
assign adc0808_0_i.start = 1'b0;
assign adc0808_0_i.ale   = 1'b0;
assign adc0808_0_i.aos   = wr_now && sel_adcs && !is_teamht;
assign adc0808_0_i.rd    = rd_now && sel_adcd && !(is_grudge && la[0] == 1'b0);
assign adc0808_0_i.addr  = la[2:0];
assign adc0808_0_i.vin   = vin;

logic [15:0] shr_io0, shr_io1, shr_io2, shr_io3, shr_io4, shr_io5, shr_io6, shr_io7,
             shr_io8, shr_io9, shr_ioa, shr_iob, shr_ioc, shr_iod, shr_ioe, shr_iof;
logic [15:0] k_rd, k_io;
logic  [1:0] k_st;
logic        k_busy, k_dtack;
wire  [23:1] k_a     = m68k_0_o.a[23:1];
wire         k_strb  = !m68k_0_o.as_n && (!m68k_0_o.uds_n || !m68k_0_o.lds_n);
wire         k_rom   = k_a[23:14] == 10'd0;
wire         k_iosel = k_a[23:5] == 19'h00800;
wire         k_shr   = k_a[23:12] == 12'h018;
wire         k_wr    = !m68k_0_o.rw;
always_comb begin
    case (k_a[4:1])
        4'h0: k_io = shr_io0; 4'h1: k_io = shr_io1; 4'h2: k_io = shr_io2; 4'h3: k_io = shr_io3;
        4'h4: k_io = shr_io4; 4'h5: k_io = shr_io5; 4'h6: k_io = shr_io6; 4'h7: k_io = shr_io7;
        4'h8: k_io = shr_io8; 4'h9: k_io = shr_io9; 4'hA: k_io = shr_ioa; 4'hB: k_io = shr_iob;
        4'hC: k_io = shr_ioc; 4'hD: k_io = shr_iod; 4'hE: k_io = shr_ioe; default: k_io = shr_iof;
    endcase
end
wire [15:0] k_iow = {m68k_0_o.uds_n ? k_io[15:8] : m68k_0_o.d[15:8], m68k_0_o.lds_n ? k_io[7:0] : m68k_0_o.d[7:0]};

assign m68k_a = {k_st[0], k_a[13:1]};
always_ff @(posedge clk) begin
    if (reset || !is_shrike) begin
        k_busy <= 1'b0; k_dtack <= 1'b0; k_st <= 2'd0;
    end else if (m68k_0_o.as_n) begin
        k_busy <= 1'b0; k_dtack <= 1'b0; k_st <= 2'd0;
    end else if (k_strb && !k_dtack) begin
        k_busy <= 1'b1;
        k_st   <= k_st + 2'd1;
        if (k_st == 2'd1) k_rd[15:8] <= k_rom ? m68k_d : k_shr ? pr_o[4].b_q : 8'h00;
        if (k_st == 2'd2) begin
            k_rd[7:0] <= k_rom ? m68k_d : k_shr ? pr_o[4].b_q : 8'h00;
            if (k_iosel) k_rd <= (!m68k_0_o.uds_n && m68k_0_o.lds_n) ? {8'h00, k_io[15:8]} : k_io;
            if (k_iosel && k_wr) begin
                case (k_a[4:1])
                    4'h0: shr_io0 <= k_iow; 4'h1: shr_io1 <= k_iow; 4'h2: shr_io2 <= k_iow; 4'h3: shr_io3 <= k_iow;
                    4'h4: shr_io4 <= k_iow; 4'h5: shr_io5 <= k_iow; 4'h6: shr_io6 <= k_iow; 4'h7: shr_io7 <= k_iow;
                    4'h8: shr_io8 <= k_iow; 4'h9: shr_io9 <= k_iow; 4'hA: shr_ioa <= k_iow; 4'hB: shr_iob <= k_iow;
                    4'hC: shr_ioc <= k_iow; 4'hD: shr_iod <= k_iow; 4'hE: shr_ioe <= k_iow; default: shr_iof <= k_iow;
                endcase
            end
            k_dtack <= 1'b1;
        end
    end
end
wire [11:0] k_badr = {k_a[11:1], k_st[0]};
wire        k_bwe  = k_strb && k_shr && k_wr && !k_dtack && (k_st == 2'd0 ? !m68k_0_o.uds_n : k_st == 2'd1 ? !m68k_0_o.lds_n : 1'b0);
wire  [7:0] k_bd   = k_st[0] ? m68k_0_o.d[7:0] : m68k_0_o.d[15:8];

always_comb begin
    m68k_0_i = '0;
    m68k_0_i.reset_n = ~reset && is_shrike;
    m68k_0_i.halt_n  = ~reset && is_shrike;
    m68k_0_i.d       = {16'd0, k_rd};
    m68k_0_i.dtack_n = ~k_dtack;
    m68k_0_i.berr_n  = 1'b1;
    m68k_0_i.vpa_n   = 1'b1;
    m68k_0_i.ipl_n   = 3'b111;
    m68k_0_i.br_n    = 1'b1;
    m68k_0_i.bgack_n = 1'b1;
    m68k_0_i.mode    = 1'b1;
    m68k_0_i.dsack_n = 2'b11;
    m68k_0_i.sterm_n = 1'b1;
    m68k_0_i.avec_n  = 1'b1;
    m68k_0_i.cdis_n  = 1'b1;
end

logic [5:0] u_div;
logic       u_clk, u_rise, u_fall;
always_ff @(posedge clk) begin
    u_rise <= 1'b0;
    u_fall <= 1'b0;
    if (u_div == 6'd39) begin
        u_div  <= 6'd0;
        u_clk  <= ~u_clk;
        u_rise <= ~u_clk;
        u_fall <=  u_clk;
    end else
        u_div <= u_div + 6'd1;
end

logic        s_acia_cs, s_acia_wr, s_acia_rd, s_acia_rs;
logic  [7:0] s_acia_din;
logic [13:0] s_ram_a;
logic  [7:0] s_ram_d;
logic        s_ram_we;
logic        cem_wr, audio_en, cal_restart, cal_stop;
logic  [2:0] cem_voice, cem_reg;
logic [11:0] cem_dac;

sac1_6vb snd
(
    .clk(clk), .reset(reset), .pause(pause), .u_rise(u_rise),
    .z80_i(z80_0_i), .z80_o(z80_0_o), .pit_i(pit8253_0_i), .pit_o(pit8253_0_o),
    .acia_cs(s_acia_cs), .acia_wr(s_acia_wr), .acia_rd(s_acia_rd), .acia_rs(s_acia_rs), .acia_din(s_acia_din),
    .acia_dout(acia6850_1_o.dout), .acia_irq_n(acia6850_1_o.irq_n),
    .aud_a(aud_a), .aud_d(aud_d),
    .ram_a(s_ram_a), .ram_d(s_ram_d), .ram_we(s_ram_we), .ram_q(pr_o[3].a_q),
    .cal_tick(cem3394_0_o.cal_tick), .cal_active(cem3394_0_o.cal_active), .cal_restart(cal_restart), .cal_stop(cal_stop),
    .cem_wr(cem_wr), .cem_voice(cem_voice), .cem_reg(cem_reg), .cem_dac(cem_dac), .audio_en(audio_en)
);

always_comb begin
    acia6850_0_i        = '0;
    acia6850_0_i.rst    = reset;
    acia6850_0_i.cs     = sel_acia;
    acia6850_0_i.wr     = wr_now && sel_acia;
    acia6850_0_i.rd     = rd_now && sel_acia;
    acia6850_0_i.rs     = la[0];
    acia6850_0_i.din    = wd;
    acia6850_0_i.txc_ce = u_rise;
    acia6850_0_i.txc_re = u_fall;
    acia6850_0_i.rxc_ce = u_fall;
    acia6850_0_i.rxd    = acia6850_1_o.txd;
    acia6850_1_i        = '0;
    acia6850_1_i.rst    = reset;
    acia6850_1_i.cs     = s_acia_cs;
    acia6850_1_i.wr     = s_acia_wr;
    acia6850_1_i.rd     = s_acia_rd;
    acia6850_1_i.rs     = s_acia_rs;
    acia6850_1_i.din    = s_acia_din;
    acia6850_1_i.txc_ce = u_fall;
    acia6850_1_i.txc_re = u_rise;
    acia6850_1_i.rxc_ce = u_rise;
    acia6850_1_i.rxd    = acia6850_0_o.txd;
end

logic nv_pause_d;
always_ff @(posedge clk) nv_pause_d <= nv_pause;
wire nv_store_n = !(nv_pause && !nv_pause_d);
always_comb begin
    x2212_0_i          = '0;
    x2212_0_i.rst      = reset;
    x2212_0_i.cs       = sel_nov0;
    x2212_0_i.we       = wr_now && sel_nov0;
    x2212_0_i.a        = la[7:0];
    x2212_0_i.din      = wd[3:0];
    x2212_0_i.store_n  = nv_store_n;
    x2212_0_i.recall_n = outl[7];
    x2212_1_i          = '0;
    x2212_1_i.rst      = reset;
    x2212_1_i.cs       = sel_nov1 || (sel_nov0 && is_rescraid);
    x2212_1_i.we       = wr_now && (sel_nov1 || (sel_nov0 && is_rescraid));
    x2212_1_i.a        = la[7:0];
    x2212_1_i.din      = is_rescraid ? wd[7:4] : wd[3:0];
    x2212_1_i.store_n  = nv_store_n;
    x2212_1_i.recall_n = outl[7];
end

logic [25:0] mm_acc;
logic        mm_ce;
always_ff @(posedge clk) begin
    mm_ce <= 1'b0;
    if (reset) mm_acc <= 26'd0;
    else if (mm_acc + 26'd17293 >= 26'd40000000) begin
        mm_acc <= mm_acc + 26'd17293 - 26'd40000000;
        mm_ce  <= 1'b1;
    end else
        mm_acc <= mm_acc + 26'd17293;
end
assign mm5837_0_i.rst = reset;
assign mm5837_0_i.ce  = mm_ce && !pause;

always_comb begin
    cem3394_0_i             = '0;
    cem3394_0_i.rst         = reset;
    cem3394_0_i.wr          = cem_wr;
    cem3394_0_i.voice       = cem_voice;
    cem3394_0_i.rsel        = cem_reg;
    cem3394_0_i.dac         = cem_dac;
    cem3394_0_i.ext_in      = mm5837_0_o.out ? 16'sd16384 : -16'sd16384;
    cem3394_0_i.cal_restart = cal_restart;
    cem3394_0_i.cal_stop    = cal_stop;
end
assign audio = audio_en ? $signed(cem3394_0_o.mono_out) : 16'sd0;

logic [14:0] vram_b_addr;
logic [11:0] pal_b_addr;
logic [10:0] spr_ram_a;
logic  [8:0] lb_wa, lb_ra;
logic  [3:0] lb_wd;
logic        lb_we, lb_clr;

always_comb begin
    pr_i = '0;
    pr_i[0].a_addr = {1'b0, la[14:0]};
    pr_i[0].a_d    = wd;
    pr_i[0].a_we   = wr_now && sel_vram;
    pr_i[1].a_addr = {4'd0, la[11:0]};
    pr_i[1].a_d    = wd;
    pr_i[1].a_we   = wr_now && sel_pal;
    pr_i[2].a_addr = {5'd0, la[10:0]};
    pr_i[2].a_d    = wd;
    pr_i[2].a_we   = wr_now && sel_ram;
    pr_i[3].a_addr = {2'd0, s_ram_a};
    pr_i[3].a_d    = s_ram_d;
    pr_i[3].a_we   = s_ram_we;
    pr_i[4].a_addr = {7'd0, la[8:0]};
    pr_i[4].a_d    = wd;
    pr_i[4].a_we   = wr_now && sel_shr;
    pr_i[4].b_addr = {4'd0, k_badr};
    pr_i[4].b_d    = k_bd;
    pr_i[4].b_we   = k_bwe;
    pr_i[0].b_addr = {1'b0, vram_b_addr};
    pr_i[1].b_addr = {4'd0, pal_b_addr};
    pr_i[2].b_addr = {5'd0, spr_ram_a};
    pr_i[5].a_addr = {7'd0, lb_wa};
    pr_i[5].a_d    = {4'd0, lb_wd};
    pr_i[5].a_we   = lb_we;
    pr_i[5].b_addr = {7'd0, lb_ra};
    pr_i[5].b_d    = 8'd0;
    pr_i[5].b_we   = lb_clr;
end

logic [7:0] rdat;
always_comb begin
    rdat = 8'h00;
    if (sel_ram)          rdat = pr_o[2].a_q;
    else if (sel_vram)    rdat = pr_o[0].a_q;
    else if (sel_pal)     rdat = pr_o[1].a_q;
    else if (sel_tmx)     rdat = tmx_in;
    else if (sel_adcd)    rdat = (is_grudge && la[0] == 1'b0) ? grudge_res : adc0808_0_o.dout;
    else if (sel_in) begin
        case (la[1:0])
            2'd0: rdat = in_ports[31:24];
            2'd1: rdat = in_ports[23:16];
            2'd2: rdat = shooter ? {in_ports[7:4], nst_bits} : in_ports[7:0];
            default: rdat = {vblank_raw, in_ports[14:8]};
        endcase
    end
    else if (sel_rand)    rdat = px[10:3];
    else if (sel_acia)    rdat = acia6850_0_o.dout;
    else if (sel_nov0)    rdat = {is_rescraid ? x2212_1_o.dout : 4'd0, x2212_0_o.dout};
    else if (sel_nov1)    rdat = {4'd0, x2212_1_o.dout};
    else if (sel_shr)     rdat = (la[8:0] == 9'h006) ? 8'h00 : pr_o[4].a_q;
    else if (sel_spk)     rdat = {spk_left[7:4], spk_rght[3:0]};
    else if (sel_rom)     rdat = rom_byte;
end

logic [7:0] dreg;
always_ff @(posedge clk) if (c >= 5'd13 && !pause) dreg <= rdat;

assign m6809_0_i.e         = e_lvl;
assign m6809_0_i.q         = q_lvl;
assign m6809_0_i.reset_n   = ~reset;
assign m6809_0_i.halt_n    = 1'b1;
assign m6809_0_i.nmi_n     = 1'b1;
assign m6809_0_i.firq_n    = acia6850_0_o.irq_n;
assign m6809_0_i.tsc       = 1'b0;
assign m6809_0_i.d         = dreg;

logic  [5:0] si;
logic  [4:0] ss;
logic  [7:0] sf, simg, sy8, sx8;
logic [31:0] srow;
logic  [8:0] st;
logic        shalf, srun;
wire  [8:0] yd   = st - {1'b0, sy8} - 9'd33;
wire  [3:0] row  = yd[3:0];
wire        svis = st >= 9'd32 && st <= 9'd255 && yd[7:4] == 4'd0 && !(row == 4'd0 && sy8 >= 8'd223);
wire [16:0] gmask = (gfx_size == 2'd0) ? 17'h07FFF : (gfx_size == 2'd1) ? 17'h0FFFF : 17'h1FFFF;
wire [16:0] gbase = ({sf[2:0], simg, 6'd0} & gmask) + {spr_bank & is_shrike, 16'd0};
wire  [3:0] grow  = sf[7] ? 4'd15 - row : row;
wire  [2:0] pix   = ss[2:0];
wire  [7:0] pbyte = sf[6] ? srow[(3 - {1'b0, pix[2:1]}) * 8 +: 8] : srow[{1'b0, pix[2:1]} * 8 +: 8];
wire  [3:0] pnib  = sf[6] ? (pix[0] ? pbyte[7:4] : pbyte[3:0]) : (pix[0] ? pbyte[3:0] : pbyte[7:4]);
wire  [8:0] pxx   = {1'b0, sx8} + {6'd0, pix};

assign spr_ram_a = {3'd0, 8'(8'hE0 + {si[5:0], 2'b00}) + {6'd0, ss[1:0]}};
assign gfx_a     = gbase + {11'd0, grow, 2'(ss[1:0] + 2'd2)};

always_ff @(posedge clk) begin
    lb_we <= 1'b0;
    if (reset) begin
        srun <= 1'b0;
    end else if (line_start) begin
        srun  <= 1'b1;
        si    <= 6'd0;
        ss    <= 5'd0;
        st    <= sy_next_raw;
        shalf <= sy_next_raw[0];
    end else if (srun) begin
        ss <= ss + 5'd1;
        case (ss)
            5'd1: sf   <= pr_o[2].b_q;
            5'd2: simg <= pr_o[2].b_q;
            5'd3: sy8  <= pr_o[2].b_q;
            5'd4: sx8  <= pr_o[2].b_q;
            5'd5: if (!svis) ss <= 5'd31;
            5'd7:  srow[7:0]   <= gfx_d;
            5'd8:  srow[15:8]  <= gfx_d;
            5'd9:  srow[23:16] <= gfx_d;
            5'd10: begin srow[31:24] <= gfx_d; ss <= 5'd16; end
            default: ;
        endcase
        if (ss >= 5'd16 && ss <= 5'd23) begin
            lb_wa <= {shalf, pxx[7:0]};
            lb_wd <= pnib;
            lb_we <= pnib != 4'd0 && !pxx[8];
        end
        if (ss == 5'd23 || ss == 5'd31) begin
            ss <= 5'd0;
            if (si == 6'd39) srun <= 1'b0;
            else si <= si + 6'd1;
        end
    end
end

logic  [9:0] pidx_r;
logic  [3:0] cr, cg;
wire  [7:0] vline = sy[7:0] - 8'd16;
assign vram_b_addr = 15'h0800 + {vline, sx[7:1]};
assign lb_ra       = {sy[0], sx};
assign lb_clr      = pd == 3'd1 && hc < 9'd256;
wire  [3:0] bg     = sx[0] ? pr_o[0].b_q[3:0] : pr_o[0].b_q[7:4];
wire  [3:0] sp     = pr_o[5].b_q[3:0];
wire  [9:0] pidx_c = {palbank, sp, bg};
always_comb begin
    case (pd)
        3'd1:    pal_b_addr = {pidx_c, 2'd0};
        3'd2:    pal_b_addr = {pidx_r, 2'd1};
        default: pal_b_addr = {pidx_r, 2'd2};
    endcase
end

always_ff @(posedge clk) begin
    if (pd == 3'd1) pidx_r <= pidx_c;
    if (pd == 3'd2) cr <= pr_o[1].b_q[3:0];
    if (pd == 3'd3) cg <= pr_o[1].b_q[3:0];
    if (pd == 3'd4) begin
        video_r <= (hc < 9'd256 && !vblank_raw) ? {cr, cr} : 8'd0;
        video_g <= (hc < 9'd256 && !vblank_raw) ? {cg, cg} : 8'd0;
        video_b <= (hc < 9'd256 && !vblank_raw) ? {pr_o[1].b_q[3:0], pr_o[1].b_q[3:0]} : 8'd0;
        video_hblank <= hc >= 9'd256;
        video_vblank <= vblank_raw;
        video_hs     <= hc >= hs_at && hc < hs_at + 9'd24;
        video_vs     <= vs_now;
    end
end

endmodule
