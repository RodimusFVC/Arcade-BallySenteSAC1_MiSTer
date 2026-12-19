//  Copyright (C) 2026 Rodimus
//  Based on MAME bally/sente6vb.cpp (Aaron Giles, BSD-3-Clause)

module sac1_6vb
(
    input  logic        clk,
    input  logic        reset,
    input  logic        pause,
    input  logic        u_rise,

    output chip_pool_pkg::z80_i_t      z80_i,
    input  chip_pool_pkg::z80_o_t      z80_o,
    output chip_pool_pkg::pit8253_i_t  pit_i,
    input  chip_pool_pkg::pit8253_o_t  pit_o,

    output logic        acia_cs,
    output logic        acia_wr,
    output logic        acia_rd,
    output logic        acia_rs,
    output logic  [7:0] acia_din,
    input  logic  [7:0] acia_dout,
    input  logic        acia_irq_n,

    output logic [12:0] aud_a,
    input  logic  [7:0] aud_d,
    output logic [13:0] ram_a,
    output logic  [7:0] ram_d,
    output logic        ram_we,
    input  logic  [7:0] ram_q,

    input  logic        cal_tick,
    input  logic        cal_active,
    output logic        cal_restart,
    output logic        cal_stop,
    output logic        cem_wr,
    output logic  [2:0] cem_voice,
    output logic  [2:0] cem_reg,
    output logic [11:0] cem_dac,
    output logic        audio_en
);

logic [4:0] cdiv;
always_ff @(posedge clk) cdiv <= (cdiv == 5'd19) ? 5'd0 : cdiv + 5'd1;
wire z_ce = !pause && (cdiv == 5'd0 || cdiv == 5'd10);
wire p_ce = cdiv == 5'd5;

wire        mreq = !z80_o.mreq_n && z80_o.rfsh_n;
wire        iorq = !z80_o.iorq_n && z80_o.m1_n;
wire        inta = !z80_o.iorq_n && !z80_o.m1_n;
wire [15:0] a    = z80_o.a;
wire        rd   = !z80_o.rd_n;
wire        wr   = !z80_o.wr_n;
wire m_rom  = mreq && a[15:13] == 3'd0;
wire m_ram  = mreq && (a[15:13] == 3'd1 || a[15:13] == 3'd2);
wire m_uw   = mreq && a[15:13] == 3'd3;
wire m_ur   = mreq && a[15:13] == 3'd7;
wire i_pit  = iorq && a[7:2] == 6'd0;
wire i_cnt  = iorq && a[7:3] == 5'd1;
wire i_ctl  = i_cnt && a[2:1] == 2'd0;
wire i_dac  = i_cnt && a[2:1] == 2'd1;
wire i_reg  = i_cnt && a[2:1] == 2'd2;
wire i_sel  = i_cnt && a[2:1] == 2'd3;

logic rd_p, wr_p;
always_ff @(posedge clk) begin
    rd_p <= rd && (mreq || iorq);
    wr_p <= wr && (mreq || iorq);
end
wire rd_s = rd && (mreq || iorq) && !rd_p;
wire wr_s = wr && (mreq || iorq) && !wr_p;

logic [5:0]  ctl;
logic        ff, nmi_line, d0_set;
logic [11:0] dac;
logic  [2:0] creg;
logic  [5:0] csel, pend;
wire  [5:0] pend_now = pend;
always_ff @(posedge clk) begin
    if (reset) begin
        ctl <= 6'd0; ff <= 1'b0; nmi_line <= 1'b0; d0_set <= 1'b0; dac <= 12'd0; creg <= 3'd0; csel <= 6'h3F; pend <= 6'd0;
    end else begin
        if (u_rise && ctl[5]) nmi_line <= !acia_irq_n;
        if (cal_tick) ff <= ctl[3];
        if (wr_s && i_ctl) begin
            ctl <= z80_o.dout[5:0];
            if (z80_o.dout[0]) d0_set <= 1'b1;
            if (!z80_o.dout[4])      ff <= 1'b0;
            else if (!z80_o.dout[2]) ff <= 1'b1;
            if (ctl[5] && !z80_o.dout[5]) nmi_line <= 1'b0;
        end
        if (wr_s && i_reg) creg <= z80_o.dout[2:0];
        if (pend_now != 6'd0) pend <= pend_now & (pend_now - 6'd1);
        if (wr_s && i_sel) begin
            csel <= z80_o.dout[5:0];
            pend <= (pend_now & (pend_now - 6'd1)) | (~csel & z80_o.dout[5:0]);
        end
        if (wr_s && i_dac) begin
            if (a[0]) dac <= {dac[11:6], z80_o.dout[7:2]};
            else      dac <= {z80_o.dout[5:0], dac[5:0]};
            if (csel != 6'h3F) pend <= (pend_now & (pend_now - 6'd1)) | ~csel;
        end
    end
end
assign audio_en = ctl[0] | ~d0_set;

always_ff @(posedge clk) begin
    cal_restart <= 1'b0;
    cal_stop    <= 1'b0;
    if (!reset && wr_s) begin
        if (i_ctl && ( z80_o.dout[1] && !ctl[1] && !cal_active)) cal_restart <= 1'b1;
        if (i_ctl && (!z80_o.dout[1] &&  ctl[1] &&  cal_active)) cal_stop    <= 1'b1;
        if ((i_sel || (i_dac && csel != 6'h3F)) && cal_active)    cal_restart <= 1'b1;
    end
end

always_ff @(posedge clk) begin
    cem_wr <= 1'b0;
    if (!reset && pend_now != 6'd0) begin
        cem_wr    <= 1'b1;
        cem_voice <= pend_now[0] ? 3'd0 : pend_now[1] ? 3'd1 : pend_now[2] ? 3'd2 : pend_now[3] ? 3'd3 : pend_now[4] ? 3'd4 : 3'd5;
        cem_reg   <= creg;
        cem_dac   <= dac;
    end
end

logic ff_d;
always_ff @(posedge clk) ff_d <= ff;
always_comb begin
    pit_i             = '0;
    pit_i.rst         = reset;
    pit_i.wr_en       = wr_s && i_pit;
    pit_i.rd_en       = rd_s && i_pit;
    pit_i.a           = a[1:0];
    pit_i.din         = z80_o.dout;
    pit_i.clk_ce_each = {p_ce, p_ce, ff && !ff_d};
    pit_i.gate        = {1'b1, !pit_o.out[0], ctl[1]};
end

assign acia_cs  = m_uw || m_ur;
assign acia_wr  = wr_s && m_uw;
assign acia_rd  = rd_s && m_ur;
assign acia_rs  = a[0];
assign acia_din = z80_o.dout;

assign aud_a  = a[12:0];
assign ram_a  = {a[14], a[12:0]};
assign ram_d  = z80_o.dout;
assign ram_we = wr_s && m_ram;

logic [7:0] di;
always_ff @(posedge clk) begin
    if ((m_ur || i_pit) && rd_p) di <= di;
    else if (inta)            di <= 8'hFF;
    else if (m_rom)           di <= aud_d;
    else if (m_ram)           di <= ram_q;
    else if (m_ur)            di <= acia_dout;
    else if (i_pit)           di <= pit_o.dout;
    else if (i_cnt)           di <= {6'd0, pit_o.out[0], !ff};
    else                      di <= 8'h00;
end

always_comb begin
    z80_i       = '0;
    z80_i.ce    = z_ce;
    z80_i.int_n = !pit_o.out[2];
    z80_i.nmi_n = !nmi_line;
    z80_i.di    = di;
end

endmodule
