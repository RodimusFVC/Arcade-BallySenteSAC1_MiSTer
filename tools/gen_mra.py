#!/usr/bin/env python3
"""Generate MRAs for the BallySenteSAC1 core straight from MAME source. Engine: RodimusCoresMaster_MiSTer/tools/mra_lib.py
(its docstring has the release layout, the ioctl index map and the game-ID block).

Usage:
    gen_mra.py <releases_dir> [set ...]      (no sets: every supported set)
    gen_mra.py --check                       every GAME() in DRIVERS accounted for, every ROM_START parsed
"""
import sys
sys.path.insert(0, "/Work/Projects/RodimusCoresMaster_MiSTer/tools")
import mra_lib


class Core(mra_lib.Core):
    RBF = "BallySenteSAC1"
    DRIVERS = ["balsente.cpp"]                    # MAME driver files in Useful Information/mame/
    MACRO_HEADERS = []              # headers whose input / ROM macros the drivers use (e.g. konamipt.h)
    CLK_HZ, FRAME_HZ = 40_000_000, 5_000_000 / (320 * 264)   # rtl/pll outclk_0; the board's frame rate
    ART_NATIVE = (256, 240)         # the board's displayed raster, unrotated
    # MAME region -> (index 0 base, size). Block RAM store (dispatcher "Shared ROM blocks"): gfx1 | audiocpu | 68k at 0..0x23FFF;
    # maincpu is off chip (ROM_OFFCHIP): its image sits above the store at 0x40000 and is read from the DDR3 mirror.
    REGIONS = {"gfx1": (0x00000, 0x1E000), "audiocpu": (0x1E000, 0x2000), "68k_hi": (0x20000, 0x2000), "68k_lo": (0x22000, 0x2000),
               "maincpu": (0x40000, 0x40000)}
    ROM_OFFCHIP = {"maincpu": "banked 6809 program (up to 256K) read through ddr_rom / rom_rows (1.25 MHz 6809 tolerates the latency)"}
    ROM_PARALLEL = {"audiocpu": "Z80 fetch (4 MHz) vs the sprite engine's gfx1 reads, same clock",
                    "68k": "68000 fetch (8 MHz, shrike) vs the sprite engine's gfx1 reads, same clock"}
    SUPPORTED = {                   # (machine config, init) -> board variant byte (0 = test card; 1 SAC-1, 2 teamht, 3 grudge, 4 st1002, 5 spiker, 6 shrike, 7 rescraid)
        ("balsente", "init_cshift"): 1,
        ("balsente", "init_gghost"): 1,
        ("balsente", "init_gimeabrk"): 1,
        ("balsente", "init_hattrick"): 1,
        ("balsente", "init_minigolf"): 1,
        ("balsente", "init_minigolf2"): 1,
        ("balsente", "init_otwalls"): 1,
        ("balsente", "init_sentetst"): 1,
        ("balsente", "init_shrike"): 1,
        ("balsente", "init_snakepit"): 1,
        ("balsente", "init_snakjack"): 1,
        ("balsente", "init_stocker"): 1,
        ("balsente", "init_toggle"): 1,
        ("balsente", "init_triviaes"): 1,
        ("balsente", "init_triviaes2"): 1,
        ("balsente", "init_triviag1"): 1,
        ("balsente", "init_triviag2"): 1,
        ("teamht", "init_hattrick"): 2,
        ("grudge", "init_grudge"): 3,
        ("st1002", "init_nametune"): 4,
        ("st1002", "init_nstocker"): 4,
        ("st1002", "init_sfootbal"): 4,
        ("st1002", "init_stompin"): 4,
        ("spiker", "init_spiker"): 5,
        ("shrike", "init_shrike"): 6,
        ("rescraid", "init_rescraid"): 7,
    }
    CATEGORY_BY_PARENT = {"sentetst": "Utility", "cshift": "Puzzle", "hattrick": "Sports", "gghost": "Sports", "otwalls": "Ball & Paddle", "snakepit": "Maze", "triviag1": "Quiz", "snakjack": "Maze", "stocker": "Sports", "triviabb": "Quiz", "triviag2": "Quiz", "triviayp": "Quiz", "triviasp": "Quiz", "gimeabrk": "Sports", "minigolf": "Sports", "stompin": "Maze", "teamht": "Sports", "grudge": "Fighting", "triviaes": "Quiz", "toggle": "Puzzle", "nstocker": "Sports", "sfootbal": "Sports", "spiker": "Sports", "nametune": "Quiz", "rescraid": "Shooter", "shrike": "Shooter"}

    IGNORED_REGIONS = {"cart_pals", "pals", "motherbrd_pals", "gun_io_bd_pals"}   # PAL dumps: become logic, never loaded
    CLASH_SHORT = True              # the Trivial Pursuit parents: "... (Baby Boomer Edition)", no release dates

    # Analog controls (decision: master controllers.sv). The board reads four ADC channels AN0..AN3 (+ the FAKEX / FAKEY gun of
    # nstocker). The game-ID block's core-specific bytes (index 1, offset 64 + 0) carry them to the top level, which drives
    # ctl_dial_mame (IPT_TRACKBALL_X/Y, IPT_DIAL), ctl_ad_stick (IPT_AD_STICK_X/Y) and ctl_gun_cursor (IPT_LIGHTGUN_X/Y):
    #   +0..3   AN0..AN3: [2:0] 0 none / 1 relative counter (trackball, dial) / 2 absolute stick, [3] PORT_REVERSE,
    #           [5:4] player - 1 (0 = pad 1 + mouse + keys, 1 = pad 2, 2 = pad 3), [6] stick value is two's complement (MAME
    #           MINMAX 0x80..0x7f), [7] Y axis (else X)
    #   +4..7   sensitivity * 128 / 100 (ctl_dial_mame sens)      +8..11  PORT_KEYDELTA
    #   +12     [0] a light-gun crosshair (FAKEX / FAKEY) is read; [1] P1's joystick is the right stick + pad Btn 3-6 (JOY_ON_RIGHT);
    #           [4 + n] AN n is driven by the right stick + pad buttons
    #           3-6 (the player also has a joystick, which keeps the D-pad / left stick: Snake Pit's whip, Off the Wall's dials)
    AN_TAGS = ("AN0", "AN1", "AN2", "AN3")
    AN_KIND = {"TRACKBALL_X": "trackball", "TRACKBALL_Y": "trackball", "DIAL": "dial", "AD_STICK_X": "analog stick", "AD_STICK_Y": "analog stick"}
    GUN_TYPES = {"LIGHTGUN_X": "light gun", "LIGHTGUN_Y": "light gun"}
    AD_UNSIGNED = {"shrike"}        # AD_STICK default 0x80 (MAME range 0..0xff); the others use MINMAX(0x80,0x7f) = signed

    def analog_fields(self, ports):
        return [(t, f) for t, fs in ports.items() if t in self.AN_TAGS or t in ("FAKEX", "FAKEY") for f in fs if f["kind"] == "input"]

    # Sets whose joystick is the right-hand control (owner, HW 2026-12-18: Snake Pit moves with the trackball and aims the whip
    # with the joystick; the diagnostic cartridge shares its port definition). The input map keeps MAME's ids; game-ID tail
    # byte +12 bit 1 tells the top level to take P1's joystick from the right stick / pad Btn 3-6 (twin layout via TWIN_SETS)
    # and leave the D-pad / left stick / arrows to the trackball.
    JOY_ON_RIGHT = {"snakepit", "sentetst"}

    BUTTON_NAMES = {"minigolf": {"BUTTON1": "Tee Select"}}      # owner 2026-12-19; keyed by parent, MAME leaves these unnamed

    def port_fixup(self, g, ports):
        names = self.BUTTON_NAMES.get(g["parent"] or g["name"], {})
        if names:
            ports = {tag: [dict(f, name=names[f["type"]]) if f["kind"] == "input" and f["type"] in names else f for f in fs]
                     for tag, fs in ports.items()}
        for tag in self.AN_TAGS:
            if any(f["kind"] == "input" and f["type"].startswith("BUTTON") for f in ports.get(tag, [])):
                ports["D" + tag] = ports.pop(tag)
                for f in ports["D" + tag]:
                    if f["kind"] == "input":
                        f["type"] = "STOMP" + f["type"][6:]      # BUTTONn -> STOMPn: control ids 23 + n (top level: keypad / d-pad 8-way)
        for tag, f in self.analog_fields(ports):
            if not (tag in self.AN_TAGS and f["type"] in self.AN_KIND or tag in ("FAKEX", "FAKEY") and f["type"] in self.GUN_TYPES):
                raise SystemExit(f'{g["name"]}: analog input {f["type"]} in {tag} has no mapping (ctl_dial_mame / ctl_ad_stick / ctl_gun_cursor)')
            if f.get("player", 1) > 3:
                raise SystemExit(f'{g["name"]}: analog input {f["type"]} in {tag} for player {f["player"]}: only pads 1-3 are routed')
        return ports

    def joy_players(self, g):
        return {f.get("player", 1) for fs in self.ports(g).values() for f in fs
                if f["kind"] == "input" and f["type"].startswith("JOYSTICK") and not f["type"].startswith("JOYSTICKRIGHT")}

    @property
    def TWIN_SETS(self):            # mra_lib: twin-stick buttons (right stick on A / B / X / Y, game button on R) for these
        if not hasattr(self, "_twin_sets"):
            self._twin_sets = {n for n, g in self.games().items() if n not in self.SKIP and
                               any(tag in self.AN_TAGS and f.get("player", 1) in self.joy_players(g) for tag, f in self.analog_fields(self.ports(g)))}
        return self._twin_sets

    def analog_tail(self, g):
        kind, sens, keyd, gun = [0] * 4, [0] * 4, [0] * 4, 0
        joy = self.joy_players(g)
        for tag, f in self.analog_fields(self.ports(g)):
            if tag in ("FAKEX", "FAKEY"):
                gun = 1
                continue
            t, i = f["type"], int(tag[2])
            k = 2 if t.startswith("AD_STICK") else 1
            kind[i] = k | (0x08 if f.get("reverse") else 0) | ((f.get("player", 1) - 1) << 4) | \
                (0x40 if k == 2 and g["machine"] not in self.AD_UNSIGNED else 0) | (0x80 if t.endswith("_Y") else 0)
            sens[i], keyd[i] = min(255, f.get("sens", 100) * 128 // 100), min(255, f.get("keyd", 0))
            if (g["parent"] or g["name"]) in self.JOY_ON_RIGHT:
                gun |= 0x02                         # the joystick moves to the right stick; this axis keeps the left side
            elif f.get("player", 1) in joy:
                gun |= 0x10 << i
        return kind + sens + keyd + [gun]

    def index0(self, segs, g, variant):
        segs, tail = super().index0(segs, g, variant)
        return segs, list(tail) + self.analog_tail(g)

    def special_controls(self, g, text):
        names = {self.AN_KIND.get(f["type"]) or self.GUN_TYPES[f["type"]] for _, f in self.analog_fields(self.ports(g))}
        order = [n for n in ("trackball", "dial", "analog stick", "light gun") if n in names]
        if "DAN0" in self.ports(g):
            order.append("stomp pad")                  # Stompin': ids 24-31 are its pad buttons, not the fleet's trackball ids
        return ", ".join(order) if order or text == "trackball" else text

    def extra_segments(self, g):
        # the Sente 6VB sound board's Z80 program is a MAME device ROM (sente6vb.zip), not part of any game zip
        return [dict(region="audiocpu", dst=0, len=0x2000, name="8002-10 9-25-84.5", crc="4dd0a525", src=0, flen=0x2000, zip="sente6vb.zip")]

    # Per-set board configuration (MAME init_*: expand_roms(cd_rom_mask) + config_shooter_adc(shooter, adc_shift)).
    # Game-ID byte 2 (core_byte, DECODE): [5:0] CD bank ROM mask, [6] main ROM > 128K, [7] SWAP_HALVES.
    # Game-ID byte 3 (flags2): [1:0] ADC shift 0-2, [2] ADC raw (adc_shift 32), [4:3] gfx1 size (0 32K, 1 64K, 2 128K),
    # [5] Stompin' pads through the ADC (DAN0-2), [6] shooter (nstocker gun bits on IN0). rtl/boards/sac1/sac1_board.sv.
    INIT_CFG = {            # init: (cd_rom_mask incl. SWAP_HALVES 0x80, shooter, adc_shift)
        "init_sentetst": (0x00, 0, 0), "init_cshift": (0x00, 0, 0), "init_gghost": (0x00, 0, 1), "init_hattrick": (0x00, 0, 0),
        "init_otwalls": (0x00, 0, 0), "init_snakepit": (0x00, 0, 1), "init_snakjack": (0x00, 0, 1), "init_stocker": (0x00, 0, 0),
        "init_triviag1": (0x00, 0, 0), "init_triviag2": (0x3F, 0, 0), "init_triviaes": (0xBF, 0, 0), "init_triviaes2": (0x3F, 0, 0),
        "init_gimeabrk": (0x00, 0, 1), "init_minigolf": (0x3F, 0, 2), "init_minigolf2": (0x0C, 0, 2), "init_toggle": (0x00, 0, 0),
        "init_nametune": (0xBF, 0, 0), "init_nstocker": (0xBF, 1, 1), "init_sfootbal": (0x80, 0, 0), "init_spiker": (0x80, 0, 1),
        "init_stompin": (0x8C, 0, 32), "init_rescraid": (0x3F, 0, 0), "init_grudge": (0x3F, 0, 0), "init_shrike": (0x00, 0, 32),
    }
    GFX_SIZE = {0x8000: 0, 0x10000: 1, 0x20000: 2}

    def region_size(self, g, region):
        import re
        m = re.search(r'ROM_START\(\s*%s\s*\)(.*?)ROM_END' % re.escape(g["name"]), self.src, re.S)
        r = m and re.search(r'ROM_REGION\(\s*(0x[0-9a-fA-F]+)\s*,\s*"%s"' % region, m.group(1))
        if not r:
            raise SystemExit(f'{g["name"]}: no {region} region')
        return int(r.group(1), 16)

    def init_cfg(self, g):
        if g["init"] not in self.INIT_CFG:
            raise SystemExit(f'{g["name"]}: {g["init"]} has no INIT_CFG entry (MAME balsente.cpp init_*)')
        return self.INIT_CFG[g["init"]]

    @property
    def DECODE(self):               # bit 6: the init's sets have a maincpu region over 128K (rombank2 bank bit 3)
        big = {g["init"] for g in self.games().values() if g["name"] not in self.SKIP and self.region_size(g, "maincpu") > 0x20000}
        return {i: ((c & 0xBF) | (0x40 if i in big else 0),) for i, (c, _, _) in self.INIT_CFG.items()}

    def flags2(self, g):
        mask, shooter, shift = self.init_cfg(g)
        gfx = self.GFX_SIZE.get(self.region_size(g, "gfx1"))
        if gfx is None:
            raise SystemExit(f'{g["name"]}: gfx1 size {self.region_size(g, "gfx1"):#x} not in GFX_SIZE')
        adc = 4 if shift == 32 else shift
        return adc | (gfx << 3) | (0x20 if "DAN0" in self.ports(g) else 0) | (0x40 if shooter else 0)

    NVRAM = {m: 512 for m in ("balsente", "teamht", "grudge", "st1002", "spiker", "shrike", "rescraid")}   # 2x X2212 (256 x 4), system + cartridge; ioctl index 4

    SKIP = {"triviaes4": "Maibesa trivia board: different hardware (6845 CRTC, 6821 PIA, Z80 + 2x CTC + 2x AY8910 + MSM5205), MACHINE_NOT_WORKING",
            "triviaes5": "Maibesa trivia board: same different hardware as triviaes4, MACHINE_NOT_WORKING"}
    HISCORE_INIT_FRAME = {}         # reference set -> MAME frame its hiscore.dat ranges hold their defaults
    FOUR_PLAYERS = True             # the top level feeds players 3 / 4 (joystick_2 / joystick_3, 7-bit control ids)
    PORT_SLOTS = 8                  # input port slots in the game-ID block: top level NP = 8
    # digital port slots: IN0 / IN1 = the CPU board inputs, SWG / SWH = the DIP banks, then teamht's EX0..EX3 joystick
    # multiplexer ports and Stompin'/stompina's eight keypad buttons, which MAME declares on AN0..AN2 (read through the ADC
    # channels as raw bytes, adc_shift 32); port_fixup renames those three tags to DAN0..DAN2
    CTL = {**mra_lib.Core.CTL, **{(f"STOMP{n}", 0): 23 + n for n in range(1, 9)}}    # ids 24-31 are the core-specific ids of ctl_ids
    PORTS = [("IN0",), ("IN1",), ("SWG",), ("SWH",), ("EX0", "DAN0"), ("EX1", "DAN1"), ("EX2", "DAN2"), ("EX3",)]


if __name__ == "__main__":
    Core().main(sys.argv)
