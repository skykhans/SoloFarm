#!/usr/bin/env python3
"""
Generates high-craft Q-style Guochao (Chinese rice-paper, gold filigree,
dark-umber ink outline, jade & cinnabar) 9-slice UI panels, buttons,
medallion slots, and upgraded Guochao tool/soil SVGs.
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI_GC_DIR = os.path.join(ROOT, "assets", "sprites", "ui", "guochao")
UI_DIR = os.path.join(ROOT, "assets", "sprites", "ui")
SOIL_DIR = os.path.join(ROOT, "assets", "sprites", "soil")


def ensure_dirs():
    os.makedirs(UI_GC_DIR, exist_ok=True)
    os.makedirs(UI_DIR, exist_ok=True)
    os.makedirs(SOIL_DIR, exist_ok=True)


def save_png_rgba(path: str, width: int, height: int, pixels_rgba: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)
        row_start = y * stride
        raw_rows.extend(pixels_rgba[row_start : row_start + stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), 6)
    png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png_bytes)


class Canvas:
    def __init__(self, w: int, h: int):
        self.w = w
        self.h = h
        self.buf = [0.0] * (w * h * 4)

    def blend(self, x: int, y: int, r: float, g: float, b: float, a: float) -> None:
        if x < 0 or x >= self.w or y < 0 or y >= self.h or a <= 0.002:
            return
        idx = (y * self.w + x) * 4
        br, bg, bb, ba = self.buf[idx], self.buf[idx + 1], self.buf[idx + 2], self.buf[idx + 3]
        inv = 1.0 - a
        oa = a + ba * inv
        if oa > 1e-6:
            self.buf[idx] = (r * a + br * ba * inv) / oa
            self.buf[idx + 1] = (g * a + bg * ba * inv) / oa
            self.buf[idx + 2] = (b * a + bb * ba * inv) / oa
            self.buf[idx + 3] = oa

    @staticmethod
    def _cov(dist: float, aa: float = 1.1) -> float:
        if dist <= -aa:
            return 1.0
        if dist >= aa:
            return 0.0
        return 0.5 - dist / (2.0 * aa)

    @staticmethod
    def _rrect_sdf(px: float, py: float, cx: float, cy: float, hw: float, hh: float, rad: float) -> float:
        dx = abs(px - cx) - (hw - rad)
        dy = abs(py - cy) - (hh - rad)
        qx = max(dx, 0.0)
        qy = max(dy, 0.0)
        return math.hypot(qx, qy) + min(max(dx, dy), 0.0) - rad

    def fill_round_rect(self, x0: float, y0: float, x1: float, y1: float, rad: float,
                        col_top: tuple, col_bot: tuple, outline: tuple = None,
                        outline_w: float = 2.5, inner_gold: tuple = None) -> None:
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y0 + y1)
        hw = 0.5 * (x1 - x0)
        hh = 0.5 * (y1 - y0)
        pad = (outline_w if outline else 0.0) + 3.0
        px0 = max(0, int(math.floor(x0 - pad)))
        px1 = min(self.w - 1, int(math.ceil(x1 + pad)))
        py0 = max(0, int(math.floor(y0 - pad)))
        py1 = min(self.h - 1, int(math.ceil(y1 + pad)))
        h_span = max(1.0, y1 - y0)

        for y in range(py0, py1 + 1):
            ty = max(0.0, min(1.0, (y + 0.5 - y0) / h_span))
            fr = col_top[0] + (col_bot[0] - col_top[0]) * ty
            fg = col_top[1] + (col_bot[1] - col_top[1]) * ty
            fb = col_top[2] + (col_bot[2] - col_top[2]) * ty
            fa = col_top[3] + (col_bot[3] - col_top[3]) * ty
            # Subtle parchment grain / silk sheen
            for x in range(px0, px1 + 1):
                d = self._rrect_sdf(x + 0.5, y + 0.5, cx, cy, hw, hh, rad)
                if outline is not None:
                    cov_o = self._cov(d - outline_w)
                    if cov_o > 0.0:
                        self.blend(x, y, outline[0], outline[1], outline[2], outline[3] * cov_o)
                cov = self._cov(d)
                if cov > 0.0:
                    # Top highlight gloss band
                    gloss = 0.06 if ty < 0.22 else (-0.04 if ty > 0.85 else 0.0)
                    self.blend(
                        x, y,
                        max(0.0, min(1.0, fr + gloss)),
                        max(0.0, min(1.0, fg + gloss)),
                        max(0.0, min(1.0, fb + gloss)),
                        fa * cov,
                    )
                if inner_gold is not None:
                    ring_d = abs(d + 4.0) - 0.9
                    cov_g = self._cov(ring_d)
                    if cov_g > 0.0:
                        self.blend(x, y, inner_gold[0], inner_gold[1], inner_gold[2], inner_gold[3] * cov_g)

    def fill_circle(self, cx: float, cy: float, r: float, rgba: tuple,
                    outline: tuple = None, outline_w: float = 2.0) -> None:
        pad = r + (outline_w if outline else 0.0) + 3.0
        px0 = max(0, int(math.floor(cx - pad)))
        px1 = min(self.w - 1, int(math.ceil(cx + pad)))
        py0 = max(0, int(math.floor(cy - pad)))
        py1 = min(self.h - 1, int(math.ceil(cy + pad)))
        for y in range(py0, py1 + 1):
            for x in range(px0, px1 + 1):
                d = math.hypot(x + 0.5 - cx, y + 0.5 - cy) - r
                if outline is not None:
                    cov_o = self._cov(d - outline_w)
                    if cov_o > 0.0:
                        self.blend(x, y, outline[0], outline[1], outline[2], outline[3] * cov_o)
                cov = self._cov(d)
                if cov > 0.0:
                    self.blend(x, y, rgba[0], rgba[1], rgba[2], rgba[3] * cov)

    def draw_ring(self, cx: float, cy: float, r: float, thick: float, rgba: tuple) -> None:
        ht = thick * 0.5
        pad = r + ht + 3.0
        px0 = max(0, int(math.floor(cx - pad)))
        px1 = min(self.w - 1, int(math.ceil(cx + pad)))
        py0 = max(0, int(math.floor(cy - pad)))
        py1 = min(self.h - 1, int(math.ceil(cy + pad)))
        for y in range(py0, py1 + 1):
            for x in range(px0, px1 + 1):
                d = abs(math.hypot(x + 0.5 - cx, y + 0.5 - cy) - r) - ht
                cov = self._cov(d)
                if cov > 0.0:
                    self.blend(x, y, rgba[0], rgba[1], rgba[2], rgba[3] * cov)

    def draw_corner_cloud(self, cx: float, cy: float, flip_x: float, flip_y: float, rgba: tuple) -> None:
        # Little auspicious cloud flourish in corners
        pts = [(0, 0, 7.0), (8, 1, 5.5), (1, 7, 5.0), (14, 0, 3.8)]
        for ox, oy, r in pts:
            self.fill_circle(cx + ox * flip_x, cy + oy * flip_y, r, rgba)

    def to_bytes(self) -> bytearray:
        out = bytearray(self.w * self.h * 4)
        for i, v in enumerate(self.buf):
            out[i] = max(0, min(255, int(round(v * 255.0))))
        return out


INK = (0.25, 0.14, 0.08, 1.0)
GOLD_LIGHT = (0.97, 0.84, 0.45, 1.0)
GOLD_MID = (0.88, 0.68, 0.24, 1.0)
GOLD_DARK = (0.62, 0.42, 0.12, 1.0)
WOOD_TOP = (0.48, 0.27, 0.14, 1.0)
WOOD_BOT = (0.33, 0.17, 0.08, 1.0)
PARCH_TOP = (0.97, 0.93, 0.83, 0.99)
PARCH_BOT = (0.92, 0.85, 0.70, 0.99)


def generate_ui_panels():
    # 1. Scroll Panel (192x192 9-slice, margin 36)
    c = Canvas(192, 192)
    # Soft drop shadow
    c.fill_round_rect(10, 14, 184, 186, 18, (0.14, 0.08, 0.03, 0.25), (0.14, 0.08, 0.03, 0.25))
    # Outer rosewood frame
    c.fill_round_rect(8, 8, 184, 182, 16, WOOD_TOP, WOOD_BOT, INK, 2.5, GOLD_MID)
    # Inner parchment rice-paper sheet
    c.fill_round_rect(18, 22, 174, 168, 10, PARCH_TOP, PARCH_BOT, GOLD_DARK, 2.0, (0.80, 0.65, 0.40, 0.55))
    # Auspicious cloud corner watermarks inside parchment
    cloud_col = (0.84, 0.74, 0.56, 0.45)
    c.draw_corner_cloud(30, 34, 1, 1, cloud_col)
    c.draw_corner_cloud(162, 34, -1, 1, cloud_col)
    c.draw_corner_cloud(30, 156, 1, -1, cloud_col)
    c.draw_corner_cloud(162, 156, -1, -1, cloud_col)
    # Gold corner studs
    for sx, sy in ((15, 16), (177, 16), (15, 174), (177, 174)):
        c.fill_circle(sx, sy, 5.2, GOLD_MID, INK, 1.6)
        c.fill_circle(sx - 1, sy - 1, 2.0, GOLD_LIGHT)
    save_png_rgba(os.path.join(UI_GC_DIR, "panel_scroll.png"), 192, 192, c.to_bytes())

    # 2. Top Plaque Bar (256x80 9-slice)
    c = Canvas(256, 80)
    c.fill_round_rect(4, 4, 252, 74, 14, (0.38, 0.20, 0.10, 0.96), (0.25, 0.12, 0.06, 0.98), INK, 2.4, GOLD_MID)
    for sx, sy in ((14, 14), (242, 14), (14, 64), (242, 64)):
        c.fill_circle(sx, sy, 4.2, GOLD_MID, INK, 1.4)
    save_png_rgba(os.path.join(UI_GC_DIR, "panel_topbar.png"), 256, 80, c.to_bytes())

    # 3. Bottom Dock Tray (256x96 9-slice)
    c = Canvas(256, 96)
    c.fill_round_rect(6, 10, 250, 92, 22, (0.14, 0.08, 0.03, 0.26), (0.14, 0.08, 0.03, 0.26))
    c.fill_round_rect(6, 6, 250, 88, 20, WOOD_TOP, WOOD_BOT, INK, 2.5, GOLD_MID)
    c.fill_round_rect(14, 14, 242, 80, 14, (0.97, 0.92, 0.80, 0.98), (0.90, 0.82, 0.64, 0.98), GOLD_DARK, 1.8)
    for sx, sy in ((18, 18), (238, 18), (18, 76), (238, 76)):
        c.fill_circle(sx, sy, 4.5, GOLD_MID, INK, 1.5)
    save_png_rgba(os.path.join(UI_GC_DIR, "panel_dock.png"), 256, 96, c.to_bytes())

    # 4. Card Frame (128x128 9-slice)
    c = Canvas(128, 128)
    c.fill_round_rect(4, 6, 124, 124, 12, (0.22, 0.14, 0.06, 0.16), (0.22, 0.14, 0.06, 0.16))
    c.fill_round_rect(4, 4, 124, 121, 12, (0.99, 0.96, 0.88, 1.0), (0.94, 0.88, 0.74, 1.0), (0.58, 0.40, 0.22, 1.0), 2.0, (0.86, 0.70, 0.36, 0.65))
    save_png_rgba(os.path.join(UI_GC_DIR, "panel_card.png"), 128, 128, c.to_bytes())

    # 5. Buttons (96x48 9-slice)
    btn_palettes = {
        "btn_jade": ((0.28, 0.68, 0.42, 1.0), (0.16, 0.48, 0.27, 1.0), GOLD_LIGHT),
        "btn_gold": ((0.94, 0.74, 0.26, 1.0), (0.76, 0.50, 0.10, 1.0), (1.0, 0.96, 0.78, 0.95)),
        "btn_cinnabar": ((0.84, 0.28, 0.20, 1.0), (0.60, 0.15, 0.10, 1.0), GOLD_LIGHT),
        "btn_wood": ((0.55, 0.34, 0.18, 1.0), (0.38, 0.21, 0.10, 1.0), GOLD_MID),
    }
    for name, (top_c, bot_c, rim_c) in btn_palettes.items():
        bc = Canvas(96, 48)
        bc.fill_round_rect(3, 4, 93, 45, 11, (0.12, 0.06, 0.02, 0.28), (0.12, 0.06, 0.02, 0.28))
        bc.fill_round_rect(3, 3, 93, 42, 11, top_c, bot_c, INK, 2.2, rim_c)
        save_png_rgba(os.path.join(UI_GC_DIR, f"{name}.png"), 96, 48, bc.to_bytes())

    # 6. Medallion Circular Tool Slots (88x88)
    for active in (False, True):
        sc = Canvas(88, 88)
        if active:
            sc.fill_circle(44, 44, 41, (0.98, 0.80, 0.26, 0.38))
            sc.fill_circle(44, 44, 36, (1.0, 0.95, 0.76, 1.0), INK, 2.5)
            sc.draw_ring(44, 44, 33, 4.5, (0.86, 0.26, 0.18, 0.95))
            sc.draw_ring(44, 44, 29, 2.0, GOLD_LIGHT)
        else:
            sc.fill_circle(44, 45, 35, (0.16, 0.09, 0.04, 0.25))
            sc.fill_circle(44, 43, 34, (0.96, 0.90, 0.77, 1.0), INK, 2.2)
            sc.draw_ring(44, 43, 31, 3.0, GOLD_MID)
        fname = "slot_circle_active.png" if active else "slot_circle.png"
        save_png_rgba(os.path.join(UI_GC_DIR, fname), 88, 88, sc.to_bytes())


def write_svg(path: str, w: int, h: int, body: str, defs: str = ""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
    if defs:
        svg += f"  <defs>\n{defs}\n  </defs>\n"
    svg += body + "\n</svg>\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


def upgrade_guochao_icons_and_soils():
    # Upgrade tool icons into Guochao painted artifacts with #422616 ink & gold/jade/cinnabar palette
    # 1. White-jade hand with gold cuff
    write_svg(os.path.join(UI_DIR, "tool_hand.svg"), 64, 64, """
  <rect x="20" y="47" width="24" height="9" rx="4" fill="#C73A28" stroke="#422616" stroke-width="2.4"/>
  <rect x="22" y="45" width="20" height="4" rx="2" fill="#E9B949" stroke="#422616" stroke-width="1.6"/>
  <path d="M22 34 L22 17 C22 13 27 13 27 17 L27 28 L27 13 C27 9 33 9 33 13 L33 27 L33 14 C33 10 39 10 39 14 L39 28 L39 19 C39 15 45 15 45 19 L45 36 C45 43 40 46 32 46 C25 46 19 42 16 35 C14 31 19 29 22 34 Z" fill="#FAF1DC" stroke="#422616" stroke-width="2.6" stroke-linejoin="round"/>
""")

    # 2. Brocade Seed Pouch (锦囊)
    write_svg(os.path.join(UI_DIR, "tool_seed.svg"), 64, 64, """
  <path d="M22 16 L42 16 L37 24 L27 24 Z" fill="#C73A28" stroke="#422616" stroke-width="2.4" stroke-linejoin="round"/>
  <path d="M16 47 C15 31 22 24 32 24 C42 24 49 31 48 47 C48 53 41 56 32 56 C23 56 16 53 16 47 Z" fill="#2F7D4E" stroke="#422616" stroke-width="2.6"/>
  <path d="M24 24 L40 24" stroke="#E9B949" stroke-width="3.5" stroke-linecap="round"/>
  <circle cx="32" cy="41" r="10" fill="#FAF1DC" stroke="#E9B949" stroke-width="2"/>
  <path d="M32 47 L32 36 M32 40 C26 39 25 34 28 33 C30 33 32 36 32 40 Z M32 39 C38 38 39 33 36 32 C34 32 32 35 32 39 Z" stroke="#2F7D4E" stroke-width="2" fill="#63C76A"/>
""")

    # 3. Celadon Porcelain Watering Pot (青瓷洒水壶)
    write_svg(os.path.join(UI_DIR, "tool_water.svg"), 64, 64, """
  <path d="M41 25 C52 21 55 36 45 42" fill="none" stroke="#2D6E6B" stroke-width="4.5" stroke-linecap="round"/>
  <polygon points="22,36 9,23 13,19 26,31" fill="#62B6B0" stroke="#422616" stroke-width="2.2" stroke-linejoin="round"/>
  <ellipse cx="32" cy="40" rx="14" ry="13" fill="#6EC4BC" stroke="#422616" stroke-width="2.6"/>
  <ellipse cx="32" cy="27" rx="9" ry="4" fill="#9EE2DC" stroke="#422616" stroke-width="2"/>
  <path d="M22 40 Q32 46 42 40" fill="none" stroke="#E9B949" stroke-width="2.2"/>
  <circle cx="9" cy="29" r="2.3" fill="#62C8FF"/><circle cx="7" cy="36" r="2.2" fill="#62C8FF"/>
""")

    # 4. Crescent Jade-Gold Sickle (月牙小镰)
    write_svg(os.path.join(UI_DIR, "tool_weed.svg"), 64, 64, """
  <path d="M17 48 L33 32" stroke="#6E3B1E" stroke-width="6" stroke-linecap="round"/>
  <path d="M27 36 C23 21 36 9 51 14 C40 18 36 28 34 38 Z" fill="#9EE2C8" stroke="#422616" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M29 33 C31 24 38 17 46 16" fill="none" stroke="#FFFFFF" stroke-width="1.8" opacity="0.8"/>
  <circle cx="29" cy="36" r="4" fill="#E9B949" stroke="#422616" stroke-width="1.8"/>
""")

    # 5. Gourd Bug Sprayer (翠玉除虫葫芦)
    write_svg(os.path.join(UI_DIR, "tool_bug.svg"), 64, 64, """
  <circle cx="31" cy="42" r="13" fill="#4BA165" stroke="#422616" stroke-width="2.6"/>
  <circle cx="31" cy="26" r="8.5" fill="#62B87A" stroke="#422616" stroke-width="2.5"/>
  <path d="M23 32 L39 32" stroke="#C73A28" stroke-width="4" stroke-linecap="round"/>
  <rect x="28" y="13" width="6" height="6" rx="2" fill="#E9B949" stroke="#422616" stroke-width="2"/>
  <circle cx="48" cy="20" r="2.3" fill="#B5F8FE"/><circle cx="53" cy="15" r="2.6" fill="#B5F8FE"/><circle cx="52" cy="25" r="2.1" fill="#B5F8FE"/>
""")

    # 6. Imperial Fertilizer Pouch (聚宝灵肥袋)
    write_svg(os.path.join(UI_DIR, "tool_fert.svg"), 64, 64, """
  <path d="M22 15 L42 15 L37 22 L27 22 Z" fill="#E9B949" stroke="#422616" stroke-width="2.2"/>
  <path d="M16 48 C15 32 22 22 32 22 C42 22 49 32 48 48 C48 54 41 56 32 56 C23 56 16 54 16 48 Z" fill="#C73A28" stroke="#422616" stroke-width="2.6"/>
  <polygon points="34,29 25,41 32,41 29,51 39,38 32,38" fill="#F6D87B" stroke="#422616" stroke-width="1.6" stroke-linejoin="round"/>
""")

    # 7. Rosewood Bronze Spade (古铜铁锹)
    write_svg(os.path.join(UI_DIR, "tool_shovel.svg"), 64, 64, """
  <line x1="21" y1="43" x2="46" y2="18" stroke="#7C4825" stroke-width="6" stroke-linecap="round"/>
  <path d="M41 13 L51 23" stroke="#E9B949" stroke-width="5" stroke-linecap="round"/>
  <path d="M11 53 L16 37 L27 48 Z" fill="#D5D0C5" stroke="#422616" stroke-width="2.4" stroke-linejoin="round"/>
""")

    # 8. Ancient Gold Coin (开元通宝金币)
    write_svg(os.path.join(UI_DIR, "icon_coin.svg"), 64, 64, """
  <circle cx="32" cy="32" r="25" fill="#E9B949" stroke="#422616" stroke-width="3.2"/>
  <circle cx="32" cy="32" r="19" fill="#F8DC78" stroke="#9E6914" stroke-width="2.2"/>
  <rect x="26" y="26" width="12" height="12" rx="1.5" fill="#9E6914" stroke="#422616" stroke-width="1.8"/>
  <circle cx="32" cy="18" r="2.2" fill="#FFF7CA"/><circle cx="32" cy="46" r="2.2" fill="#FFF7CA"/>
  <circle cx="18" cy="32" r="2.2" fill="#FFF7CA"/><circle cx="46" cy="32" r="2.2" fill="#FFF7CA"/>
""")

    # 9. Jade Bi / Ingot Voucher (翡翠玉佩)
    write_svg(os.path.join(UI_DIR, "icon_gem.svg"), 64, 64, """
  <circle cx="32" cy="32" r="23" fill="#4BA165" stroke="#422616" stroke-width="3"/>
  <circle cx="32" cy="32" r="17" fill="#7CE09B" stroke="#215C37" stroke-width="2"/>
  <circle cx="32" cy="32" r="7" fill="#FAF1DC" stroke="#422616" stroke-width="2.4"/>
  <path d="M29 10 L35 10 L32 16 Z" fill="#C73A28"/>
""")

    # 10. Upgrade soil_locked.svg to match the stone-and-turf diorama style in reference
    cx, cy, hw, hh, depth = 110, 58, 96, 46, 16
    def pts(l):
        return " ".join(f"{x},{y}" for x, y in l)
    top, right, bottom, left = (cx, cy - hh), (cx + hw, cy), (cx, cy + hh), (cx - hw, cy)
    write_svg(os.path.join(SOIL_DIR, "soil_locked.svg"), 220, 130, f"""
  <polygon points="{pts([(left[0], left[1]+depth), (bottom[0], bottom[1]+depth), (right[0], right[1]+depth), right, bottom, left])}" fill="#7C6D58" stroke="#422616" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="{pts([top, right, bottom, left])}" fill="url(#guochaoGrass)" stroke="#422616" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="{pts([(cx, cy-35), (cx+74, cy), (cx, cy+35), (cx-74, cy)])}" fill="none" stroke="#D9C598" stroke-width="2" stroke-dasharray="7 6" opacity="0.85"/>
  <!-- Carved stone slabs & warm tufts -->
  <ellipse cx="95" cy="68" rx="9" ry="4.5" fill="#B5AA96" stroke="#422616" stroke-width="1.4"/>
  <ellipse cx="122" cy="54" rx="7" ry="3.5" fill="#C4B9A3" stroke="#422616" stroke-width="1.4"/>
  <path d="M84 52 Q80 42 74 44 Q82 48 84 56 Q87 44 93 43 Q88 50 88 56 Z" fill="#4BA165" stroke="#24522D" stroke-width="1.2"/>
  <path d="M138 66 Q135 57 129 59 Q136 62 138 69 Q142 58 147 58 Q142 64 142 69 Z" fill="#4BA165" stroke="#24522D" stroke-width="1.2"/>
""", """
    <linearGradient id="guochaoGrass" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#B9C77B"/>
      <stop offset="100%" stop-color="#8FA85E"/>
    </linearGradient>""")


def main():
    ensure_dirs()
    generate_ui_panels()
    upgrade_guochao_icons_and_soils()
    print("Generated Guochao UI 9-slice panels, medallions, and icons.")


if __name__ == "__main__":
    main()
