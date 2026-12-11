#!/usr/bin/env python3
"""
Pure-Python anti-aliased RGBA PNG spritesheet generator for SoloFarm.
Produces horizontal sequence frames (SpriteSheets) for AnimatedSprite2D:
  - assets/sprites/vfx/*.png   (one-shot farm tool & reward VFX)
  - assets/sprites/anim/*.png  (looping idle/ambient/hazard animations)
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VFX_DIR = os.path.join(ROOT, "assets", "sprites", "vfx")
ANIM_DIR = os.path.join(ROOT, "assets", "sprites", "anim")


def ensure_dirs():
    os.makedirs(VFX_DIR, exist_ok=True)
    os.makedirs(ANIM_DIR, exist_ok=True)


def save_png_rgba(path: str, width: int, height: int, pixels_rgba: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)  # Filter type 0 (None)
        row_start = y * stride
        raw_rows.extend(pixels_rgba[row_start : row_start + stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), 6)
    png_bytes = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", idat)
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png_bytes)


class Canvas:
    """Floating-point RGBA framebuffer with anti-aliased SDF drawing primitives."""

    def __init__(self, width: int, height: int):
        self.w = width
        self.h = height
        self.buf = [0.0] * (width * height * 4)

    def blend_px(self, x: int, y: int, r: float, g: float, b: float, a: float) -> None:
        if x < 0 or x >= self.w or y < 0 or y >= self.h or a <= 0.002:
            return
        idx = (y * self.w + x) * 4
        br, bg, bb, ba = self.buf[idx], self.buf[idx + 1], self.buf[idx + 2], self.buf[idx + 3]
        inv_a = 1.0 - a
        oa = a + ba * inv_a
        if oa > 1e-6:
            self.buf[idx] = (r * a + br * ba * inv_a) / oa
            self.buf[idx + 1] = (g * a + bg * ba * inv_a) / oa
            self.buf[idx + 2] = (b * a + bb * ba * inv_a) / oa
            self.buf[idx + 3] = oa

    @staticmethod
    def _cov(dist: float, aa: float = 1.15) -> float:
        if dist <= -aa:
            return 1.0
        if dist >= aa:
            return 0.0
        return 0.5 - dist / (2.0 * aa)

    def fill_circle(self, cx: float, cy: float, radius: float, rgba: tuple,
                    outline: tuple = None, outline_w: float = 2.0) -> None:
        pad = radius + (outline_w if outline else 0.0) + 3.0
        x0 = max(0, int(math.floor(cx - pad)))
        x1 = min(self.w - 1, int(math.ceil(cx + pad)))
        y0 = max(0, int(math.floor(cy - pad)))
        y1 = min(self.h - 1, int(math.ceil(cy + pad)))
        fr, fg, fb, fa = rgba
        for y in range(y0, y1 + 1):
            dy = y + 0.5 - cy
            for x in range(x0, x1 + 1):
                dx = x + 0.5 - cx
                d = math.hypot(dx, dy) - radius
                if outline is not None:
                    cov_out = self._cov(d - outline_w)
                    cov_in = self._cov(d)
                    if cov_out > 0.0:
                        or_, og, ob, oa = outline
                        self.blend_px(x, y, or_, og, ob, oa * cov_out)
                    if cov_in > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov_in)
                else:
                    cov = self._cov(d)
                    if cov > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov)

    def fill_ellipse(self, cx: float, cy: float, rx: float, ry: float, angle: float,
                     rgba: tuple, outline: tuple = None, outline_w: float = 2.0) -> None:
        if rx <= 0.2 or ry <= 0.2:
            return
        pad = max(rx, ry) + (outline_w if outline else 0.0) + 3.0
        x0 = max(0, int(math.floor(cx - pad)))
        x1 = min(self.w - 1, int(math.ceil(cx + pad)))
        y0 = max(0, int(math.floor(cy - pad)))
        y1 = min(self.h - 1, int(math.ceil(cy + pad)))
        ca, sa = math.cos(-angle), math.sin(-angle)
        fr, fg, fb, fa = rgba
        scale_min = min(rx, ry)
        for y in range(y0, y1 + 1):
            py = y + 0.5 - cy
            for x in range(x0, x1 + 1):
                px = x + 0.5 - cx
                lx = px * ca - py * sa
                ly = px * sa + py * ca
                # Approximate pixel-space SDF for ellipse
                norm = math.hypot(lx / rx, ly / ry)
                d = (norm - 1.0) * scale_min
                if outline is not None:
                    cov_out = self._cov(d - outline_w)
                    cov_in = self._cov(d)
                    if cov_out > 0.0:
                        or_, og, ob, oa = outline
                        self.blend_px(x, y, or_, og, ob, oa * cov_out)
                    if cov_in > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov_in)
                else:
                    cov = self._cov(d)
                    if cov > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov)

    def draw_ring(self, cx: float, cy: float, radius: float, thickness: float, rgba: tuple,
                  start_ang: float = None, end_ang: float = None) -> None:
        if radius <= 0.5 or thickness <= 0.2:
            return
        half_t = thickness * 0.5
        pad = radius + half_t + 3.0
        x0 = max(0, int(math.floor(cx - pad)))
        x1 = min(self.w - 1, int(math.ceil(cx + pad)))
        y0 = max(0, int(math.floor(cy - pad)))
        y1 = min(self.h - 1, int(math.ceil(cy + pad)))
        fr, fg, fb, fa = rgba
        for y in range(y0, y1 + 1):
            dy = y + 0.5 - cy
            for x in range(x0, x1 + 1):
                dx = x + 0.5 - cx
                if start_ang is not None and end_ang is not None:
                    ang = math.atan2(dy, dx)
                    # Normalize angle diff into [-pi, pi]
                    mid = 0.5 * (start_ang + end_ang)
                    span = 0.5 * abs(end_ang - start_ang)
                    diff = (ang - mid + math.pi) % (2.0 * math.pi) - math.pi
                    if abs(diff) > span:
                        continue
                d = abs(math.hypot(dx, dy) - radius) - half_t
                cov = self._cov(d)
                if cov > 0.0:
                    self.blend_px(x, y, fr, fg, fb, fa * cov)

    def draw_capsule(self, x1: float, y1: float, x2: float, y2: float, radius: float,
                     rgba: tuple, outline: tuple = None, outline_w: float = 1.8) -> None:
        pad = radius + (outline_w if outline else 0.0) + 3.0
        min_x = max(0, int(math.floor(min(x1, x2) - pad)))
        max_x = min(self.w - 1, int(math.ceil(max(x1, x2) + pad)))
        min_y = max(0, int(math.floor(min(y1, y2) - pad)))
        max_y = min(self.h - 1, int(math.ceil(max(y1, y2) + pad)))
        vx, vy = x2 - x1, y2 - y1
        len_sq = vx * vx + vy * vy
        fr, fg, fb, fa = rgba
        for y in range(min_y, max_y + 1):
            py = y + 0.5 - y1
            for x in range(min_x, max_x + 1):
                px = x + 0.5 - x1
                t = 0.0 if len_sq < 1e-6 else max(0.0, min(1.0, (px * vx + py * vy) / len_sq))
                d = math.hypot(px - vx * t, py - vy * t) - radius
                if outline is not None:
                    cov_out = self._cov(d - outline_w)
                    cov_in = self._cov(d)
                    if cov_out > 0.0:
                        or_, og, ob, oa = outline
                        self.blend_px(x, y, or_, og, ob, oa * cov_out)
                    if cov_in > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov_in)
                else:
                    cov = self._cov(d)
                    if cov > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov)

    def fill_triangle(self, p1: tuple, p2: tuple, p3: tuple, rgba: tuple,
                      outline: tuple = None, outline_w: float = 1.8) -> None:
        pad = (outline_w if outline else 0.0) + 3.0
        min_x = max(0, int(math.floor(min(p1[0], p2[0], p3[0]) - pad)))
        max_x = min(self.w - 1, int(math.ceil(max(p1[0], p2[0], p3[0]) + pad)))
        min_y = max(0, int(math.floor(min(p1[1], p2[1], p3[1]) - pad)))
        max_y = min(self.h - 1, int(math.ceil(max(p1[1], p2[1], p3[1]) + pad)))
        verts = [p1, p2, p3]
        fr, fg, fb, fa = rgba

        def tri_sdf(px: float, py: float) -> float:
            inside = True
            min_d2 = 1e18
            for i in range(3):
                ax, ay = verts[i]
                bx, by = verts[(i + 1) % 3]
                ex, ey = bx - ax, by - ay
                wx, wy = px - ax, py - ay
                proj = max(0.0, min(1.0, (wx * ex + wy * ey) / max(1e-6, ex * ex + ey * ey)))
                dx, dy = wx - ex * proj, wy - ey * proj
                min_d2 = min(min_d2, dx * dx + dy * dy)
            # winding check
            s1 = (p2[0] - p1[0]) * (py - p1[1]) - (p2[1] - p1[1]) * (px - p1[0])
            s2 = (p3[0] - p2[0]) * (py - p2[1]) - (p3[1] - p2[1]) * (px - p2[0])
            s3 = (p1[0] - p3[0]) * (py - p3[1]) - (p1[1] - p3[1]) * (px - p3[0])
            inside = (s1 >= 0 and s2 >= 0 and s3 >= 0) or (s1 <= 0 and s2 <= 0 and s3 <= 0)
            d = math.sqrt(min_d2)
            return -d if inside else d

        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                d = tri_sdf(x + 0.5, y + 0.5)
                if outline is not None:
                    cov_out = self._cov(d - outline_w)
                    cov_in = self._cov(d)
                    if cov_out > 0.0:
                        or_, og, ob, oa = outline
                        self.blend_px(x, y, or_, og, ob, oa * cov_out)
                    if cov_in > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov_in)
                else:
                    cov = self._cov(d)
                    if cov > 0.0:
                        self.blend_px(x, y, fr, fg, fb, fa * cov)

    def fill_star4(self, cx: float, cy: float, r_outer: float, r_inner: float,
                   angle: float, rgba: tuple) -> None:
        pts = []
        for i in range(8):
            ang = angle + i * (math.pi / 4.0)
            r = r_outer if (i % 2 == 0) else r_inner
            pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
        center = (cx, cy)
        for i in range(8):
            self.fill_triangle(center, pts[i], pts[(i + 1) % 8], rgba)

    def to_rgba_bytes(self) -> bytearray:
        out = bytearray(self.w * self.h * 4)
        for i, v in enumerate(self.buf):
            out[i] = max(0, min(255, int(round(v * 255.0))))
        return out


def make_sheet(path: str, frame_w: int, frame_h: int, frame_count: int, draw_fn) -> None:
    sheet = Canvas(frame_w * frame_count, frame_h)
    for i in range(frame_count):
        frame = Canvas(frame_w, frame_h)
        draw_fn(frame, i, frame_count)
        # Copy frame into horizontal strip
        for y in range(frame_h):
            src_row = y * frame_w * 4
            dst_row = (y * sheet.w + i * frame_w) * 4
            sheet.buf[dst_row : dst_row + frame_w * 4] = frame.buf[src_row : src_row + frame_w * 4]
    save_png_rgba(path, sheet.w, sheet.h, sheet.to_rgba_bytes())


# ---------------------------------------------------------------------------
# A. ONE-SHOT VFX SPRITESHEETS
# ---------------------------------------------------------------------------
def draw_vfx_water(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - 0.85 * max(0.0, (t - 0.50) / 0.50)
    # Expanding water ripple on soil (kept strictly within 128x128 bounds)
    if t > 0.12:
        rt = (t - 0.12) / 0.88
        c.draw_ring(64, 76, 10 + rt * 36, 4.5 * (1.0 - rt * 0.45), (0.30, 0.82, 1.0, 0.9 * fade))
        if rt > 0.25:
            c.draw_ring(64, 76, 6 + (rt - 0.25) * 32, 3.0, (0.78, 0.96, 1.0, 0.75 * fade))
    # Falling splash droplets + rebound spray
    drops = [(-22, -40, 0.0), (0, -50, 0.08), (20, -36, 0.04), (-10, -26, 0.12), (14, -22, 0.15)]
    for dx, sy, delay in drops:
        dt = max(0.0, min(1.0, (t - delay) / 0.65))
        if dt < 1.0:
            x = 64 + dx * (0.4 + dt * 0.9)
            y = (58 + sy) + dt * (76 - (58 + sy)) - math.sin(dt * math.pi) * 16
            r = 5.5 * (1.0 - dt * 0.35)
            c.fill_ellipse(x, y, r * 0.75, r * 1.25, 0.15, (0.28, 0.80, 1.0, 0.95 * fade), (0.10, 0.45, 0.75, 0.75 * fade), 1.4)
    # Rising mist bubbles
    for k in range(4):
        ang = k * 1.57 + 0.4
        bx = 64 + math.cos(ang) * (14 + t * 26)
        by = 76 - t * 34 - (k % 2) * 10
        c.fill_circle(bx, by, 4.5 * (1.0 - t * 0.35), (0.80, 0.97, 1.0, 0.8 * fade))


def draw_vfx_plant(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - max(0.0, (t - 0.6) / 0.4)
    # Expanding spring-green energy ring
    c.draw_ring(64, 80, 10 + t * 40, 5.0 * (1.0 - t * 0.5), (0.48, 0.92, 0.35, 0.85 * fade))
    # Soil clods arcing out
    for k in range(6):
        ang = -math.pi * 0.15 - (k / 5.0) * math.pi * 0.7
        dist = t * (34 + (k % 2) * 14)
        px = 64 + math.cos(ang) * dist
        py = 84 + math.sin(ang) * dist * 0.7 + t * t * 26
        c.fill_circle(px, py, 5.2 * (1.0 - t * 0.4), (0.62, 0.38, 0.18, fade), (0.35, 0.20, 0.08, fade), 1.3)
    # Central sprout sparkle
    c.fill_star4(64, 62 - t * 22, 16 * math.sin(min(1.0, t * 1.3) * math.pi), 5, t * 1.5, (0.68, 1.0, 0.45, fade))
    c.fill_star4(44, 52 - t * 16, 9 * fade, 3, -t * 2.0, (1.0, 0.96, 0.55, fade))
    c.fill_star4(86, 54 - t * 18, 9 * fade, 3, t * 2.0, (1.0, 0.96, 0.55, fade))


def draw_vfx_weed(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - 0.82 * max(0.0, (t - 0.50) / 0.50)
    # Crisp sickle slash arc with glowing aqua-steel trail
    if t < 0.78:
        st = t / 0.78
        c.draw_ring(64, 68, 34, 8.0 * (1.0 - st * 0.35), (0.55, 0.92, 0.98, 0.90 * (1.0 - st * 0.25)), -2.6 + st * 0.8, -0.3 + st * 0.9)
        c.draw_ring(64, 68, 34, 3.5 * (1.0 - st * 0.35), (1.0, 1.0, 1.0, 0.95 * (1.0 - st * 0.25)), -2.5 + st * 0.8, -0.4 + st * 0.9)
    # Cut flying grass blades
    for k in range(5):
        ang = -0.3 - k * 0.55
        dist = 10 + t * 44
        bx = 64 + math.cos(ang) * dist
        by = 76 + math.sin(ang) * dist * 0.8 + t * t * 18
        c.fill_ellipse(bx, by, 8.5, 3.0, ang + t * 3.0, (0.42, 0.85, 0.28, fade), (0.15, 0.45, 0.10, fade), 1.3)


def draw_vfx_spray(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - max(0.0, (t - 0.55) / 0.45)
    # Expanding mint-aqua aerosol mist puffs
    puffs = [(-18, -12), (18, -10), (0, -24), (-14, 10), (16, 12), (0, 0)]
    for idx, (ox, oy) in enumerate(puffs):
        px = 64 + ox * (0.4 + t * 1.4)
        py = 66 + oy * (0.4 + t * 1.3) - t * 10
        r = (10 + (idx % 3) * 3) * (0.5 + math.sin(min(1.0, t * 1.2) * math.pi * 0.6))
        c.fill_circle(px, py, r, (0.68, 0.98, 0.82, 0.55 * fade))
    # Neutralizing star flashes
    c.fill_star4(52, 54 - t * 12, 12 * math.sin(t * math.pi), 3.5, t * 2.2, (1.0, 0.95, 0.48, fade))
    c.fill_star4(78, 60 - t * 15, 10 * math.sin(t * math.pi), 3.0, -t * 2.2, (0.55, 1.0, 0.92, fade))


def draw_vfx_fert(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - max(0.0, (t - 0.6) / 0.4)
    # Spiral golden growth aura rising
    c.draw_ring(64, 84 - t * 28, 18 + t * 26, 4.5, (1.0, 0.86, 0.25, 0.85 * fade))
    for k in range(6):
        ang = t * 5.0 + k * (math.pi / 3.0)
        rx = 26 * (1.0 - t * 0.35)
        sx = 64 + math.cos(ang) * rx
        sy = 88 - t * 56 + math.sin(ang) * 9
        c.fill_star4(sx, sy, 10.5 * fade, 3.2 * fade, ang, (1.0, 0.92, 0.38, fade))
    c.fill_star4(64, 58 - t * 34, 18 * math.sin(min(1.0, t * 1.3) * math.pi), 5.5, t, (1.0, 0.98, 0.72, fade))


def draw_vfx_shovel(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - max(0.0, (t - 0.55) / 0.45)
    # Dust cloud + earthy clods
    for k in range(5):
        ang = (k / 5.0) * math.pi * 2.0 + 0.3
        dx = math.cos(ang) * (10 + t * 30)
        dy = math.sin(ang) * (6 + t * 18)
        c.fill_circle(64 + dx, 78 + dy - t * 8, 12 * (0.5 + t * 0.7), (0.78, 0.66, 0.50, 0.5 * fade))
    for k in range(6):
        ang = -0.2 - (k / 5.0) * 2.7
        dist = 8 + t * 42
        c.fill_circle(64 + math.cos(ang) * dist, 80 + math.sin(ang) * dist + t * t * 28, 4.8 * fade, (0.58, 0.36, 0.16, fade), (0.34, 0.18, 0.08, fade), 1.3)


def draw_vfx_harvest(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - 0.82 * max(0.0, (t - 0.55) / 0.45)
    # Warm golden sunburst ring
    c.draw_ring(64, 68, 12 + t * 40, 5.5 * (1.0 - t * 0.4), (1.0, 0.85, 0.22, 0.92 * fade))
    # Flying golden coins & stars
    for k in range(6):
        ang = -math.pi * 0.15 - (k / 5.0) * math.pi * 0.7
        dist = 10 + t * 44
        cx = 64 + math.cos(ang) * dist
        cy = 72 + math.sin(ang) * dist - t * 12
        if k % 2 == 0:
            c.fill_circle(cx, cy, 7.0 * (1.0 - t * 0.25), (1.0, 0.84, 0.22, fade), (0.68, 0.42, 0.04, fade), 1.6)
            c.fill_circle(cx - 1.5, cy - 1.5, 2.5, (1.0, 0.97, 0.75, 0.85 * fade))
        else:
            c.fill_star4(cx, cy, 11.0 * fade, 3.8 * fade, t * 2.5 + k, (1.0, 0.94, 0.48, fade))


def draw_vfx_levelup(c: Canvas, i: int, n: int):
    t = i / float(n - 1)
    fade = 1.0 - 0.82 * max(0.0, (t - 0.60) / 0.40)
    # Grand celebratory double golden aura + fireworks stars (160x160 frame)
    c.draw_ring(80, 86, 16 + t * 52, 6.5 * (1.0 - t * 0.35), (1.0, 0.88, 0.26, 0.92 * fade))
    if t > 0.2:
        c.draw_ring(80, 86, 10 + (t - 0.2) * 48, 4.5, (0.55, 0.98, 0.65, 0.82 * fade))
    for k in range(8):
        ang = t * 4.0 + k * (math.pi / 4.0)
        rx = 22 + t * 34
        sx = 80 + math.cos(ang) * rx
        sy = 108 - t * 72 + math.sin(ang) * 14
        col = (1.0, 0.90, 0.32, fade) if k % 2 == 0 else (0.48, 0.96, 1.0, fade)
        c.fill_star4(sx, sy, 13.0 * fade, 4.2 * fade, ang, col)


# ---------------------------------------------------------------------------
# B. LOOPING CHARACTER, HAZARD & AMBIENT SPRITESHEETS
# ---------------------------------------------------------------------------
def draw_dog_frame(c: Canvas, i: int, n: int, alert: bool):
    phase = (i / float(n)) * math.pi * 2.0
    bob = -abs(math.sin(phase)) * (7.5 if alert else 2.2)
    tail_swing = math.sin(phase * (2.0 if alert else 1.0)) * (14.0 if alert else 9.0)
    squish = math.sin(phase) * (0.06 if alert else 0.025)

    # Ground shadow
    c.fill_ellipse(64, 108, 32 - bob * 0.4, 9, 0.0, (0.14, 0.34, 0.12, 0.34))

    # Wagging tail
    c.draw_capsule(86, 86 + bob, 98 + tail_swing * 0.6, 66 + bob - abs(tail_swing) * 0.3, 5.5,
                   (0.92, 0.62, 0.22, 1.0), (0.48, 0.28, 0.07, 1.0), 2.2)

    # Body
    c.fill_ellipse(68, 86 + bob, 22 * (1.0 + squish), 18 * (1.0 - squish), 0.0,
                   (0.95, 0.67, 0.30, 1.0), (0.48, 0.28, 0.07, 1.0), 2.5)
    c.fill_ellipse(60, 90 + bob, 11, 12, 0.0, (1.0, 0.95, 0.84, 1.0))

    # Paws
    c.fill_ellipse(49, 101 + bob * 0.6, 7.5, 5.2, 0.0, (1.0, 0.95, 0.84, 1.0), (0.48, 0.28, 0.07, 1.0), 2.0)
    c.fill_ellipse(76, 101 + bob * 0.6, 7.5, 5.2, 0.0, (1.0, 0.95, 0.84, 1.0), (0.48, 0.28, 0.07, 1.0), 2.0)

    # Head & ears
    hx, hy = 56, 54 + bob * 1.1
    ear_twitch = 3.0 if (not alert and i == 3) else (math.sin(phase) * 2.5 if alert else 0.0)
    c.fill_triangle((39, 44 + bob), (34, 22 + bob + ear_twitch), (51, 36 + bob),
                    (0.85, 0.51, 0.17, 1.0), (0.48, 0.28, 0.07, 1.0), 2.2)
    c.fill_triangle((73, 44 + bob), (78, 22 + bob - ear_twitch), (61, 36 + bob),
                    (0.85, 0.51, 0.17, 1.0), (0.48, 0.28, 0.07, 1.0), 2.2)
    c.fill_circle(hx, hy, 20.5, (0.95, 0.67, 0.30, 1.0), (0.48, 0.28, 0.07, 1.0), 2.5)

    # Muzzle
    c.fill_ellipse(hx - 2, hy + 7, 11.5, 8.2, 0.0, (1.0, 0.96, 0.86, 1.0))
    c.fill_ellipse(hx - 2, hy + 3.5, 4.2, 3.0, 0.0, (0.14, 0.09, 0.08, 1.0))

    # Eyes (blink on idle frame 4)
    if not alert and i == 4:
        c.draw_capsule(hx - 11, hy - 3, hx - 5, hy - 3, 1.4, (0.14, 0.09, 0.08, 1.0))
        c.draw_capsule(hx + 5, hy - 3, hx + 11, hy - 3, 1.4, (0.14, 0.09, 0.08, 1.0))
    else:
        c.fill_circle(hx - 8, hy - 4, 3.0, (0.14, 0.09, 0.08, 1.0))
        c.fill_circle(hx + 8, hy - 4, 3.0, (0.14, 0.09, 0.08, 1.0))
        c.fill_circle(hx - 9, hy - 5, 1.0, (1.0, 1.0, 1.0, 0.9))
        c.fill_circle(hx + 7, hy - 5, 1.0, (1.0, 1.0, 1.0, 0.9))

    # Open barking mouth & shockwave in alert mode
    if alert:
        mouth_open = 4.5 + abs(math.sin(phase)) * 3.0
        c.fill_ellipse(hx - 2, hy + 11, 5.5, mouth_open, 0.0, (0.85, 0.22, 0.28, 1.0), (0.35, 0.12, 0.08, 1.0), 1.5)
        wave_r = 12 + (i % 3) * 7
        c.draw_ring(98, 36 + bob, wave_r, 3.0, (1.0, 0.78, 0.16, 0.9), -0.9, 0.7)
        c.fill_star4(98, 36 + bob, 9.0, 3.0, phase * 0.5, (1.0, 0.90, 0.28, 0.95))

    # Red collar + bell
    c.draw_capsule(42, 70 + bob, 69, 70 + bob, 3.2, (0.90, 0.22, 0.27, 1.0))
    c.fill_circle(55, 74 + bob, 3.8, (1.0, 0.82, 0.40, 1.0), (0.55, 0.35, 0.0, 1.0), 1.3)


def draw_anim_bug(c: Canvas, i: int, n: int):
    phase = (i / float(n)) * math.pi * 2.0
    # Cute green caterpillar arching & crawling on crop
    arch = math.sin(phase)
    segs = [
        (36, 72 + arch * 3, 7.2),
        (48, 66 - arch * 5, 7.8),
        (61, 64 - arch * 7, 8.2),
        (74, 67 - arch * 4, 8.2),
        (87, 70 + arch * 2, 9.0),
    ]
    for idx, (sx, sy, sr) in enumerate(segs):
        col = (0.72, 0.95, 0.36, 1.0) if idx % 2 else (0.58, 0.88, 0.25, 1.0)
        c.fill_circle(sx, sy, sr, col, (0.18, 0.38, 0.08, 1.0), 2.0)
    # Head eye & twitching antennae
    hx, hy, _ = segs[-1]
    c.fill_circle(hx + 3, hy - 2, 2.0, (0.1, 0.1, 0.1, 1.0))
    ant_w = math.cos(phase) * 3.0
    c.draw_capsule(hx + 1, hy - 8, hx - 3, hy - 17 + ant_w, 1.2, (0.18, 0.38, 0.08, 1.0))
    c.draw_capsule(hx + 5, hy - 8, hx + 11, hy - 16 - ant_w, 1.2, (0.18, 0.38, 0.08, 1.0))


def draw_anim_weed(c: Canvas, i: int, n: int):
    phase = (i / float(n)) * math.pi * 2.0
    sway = math.sin(phase) * 6.5
    # Left & right swaying weed clusters
    for base_x, base_y, scale in ((34, 96, 1.0), (94, 92, 0.92)):
        blades = [(-14, -20, 0.8), (-4, -28, 1.0), (8, -24, 0.9), (16, -16, 0.75)]
        for bx, by, bs in blades:
            tip_x = base_x + bx * scale + sway * bs
            tip_y = base_y + by * scale
            c.fill_triangle(
                (base_x - 4 * scale, base_y),
                (base_x + 4 * scale, base_y),
                (tip_x, tip_y),
                (0.38, 0.78, 0.22, 1.0),
                (0.14, 0.36, 0.08, 1.0),
                1.6,
            )


def draw_anim_mature_sparkle(c: Canvas, i: int, n: int):
    phase = (i / float(n)) * math.pi * 2.0
    stars = [
        (36, 56, 0.0, 12.0),
        (94, 48, 2.1, 10.5),
        (64, 30, 4.2, 13.0),
        (46, 84, 1.1, 8.5),
        (86, 78, 3.4, 9.0),
    ]
    for sx, sy, offset, max_r in stars:
        pulse = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(phase + offset))
        y_float = sy + math.sin(phase + offset) * 4.5
        c.fill_star4(sx, y_float, max_r * pulse, 3.0 * pulse, phase * 0.5 + offset, (1.0, 0.94, 0.42, 0.95 * pulse))
        c.fill_circle(sx, y_float, 2.8 * pulse, (1.0, 1.0, 0.92, 0.9 * pulse))


def draw_anim_butterfly(c: Canvas, i: int, n: int):
    # 96x96 frame
    phase = (i / float(n)) * math.pi * 2.0
    flap = 0.35 + 0.65 * abs(math.sin(phase))
    bob = math.sin(phase * 2.0) * 3.0
    cx, cy = 48, 48 + bob
    # Wings (upper & lower, left & right)
    c.fill_ellipse(cx - 12 * flap, cy - 8, 13 * flap, 10, -0.35, (1.0, 0.84, 0.28, 0.95), (0.65, 0.38, 0.08, 0.95), 1.6)
    c.fill_ellipse(cx + 12 * flap, cy - 8, 13 * flap, 10, 0.35, (1.0, 0.84, 0.28, 0.95), (0.65, 0.38, 0.08, 0.95), 1.6)
    c.fill_ellipse(cx - 9 * flap, cy + 6, 9 * flap, 7, 0.4, (1.0, 0.62, 0.42, 0.92), (0.65, 0.38, 0.08, 0.92), 1.5)
    c.fill_ellipse(cx + 9 * flap, cy + 6, 9 * flap, 7, -0.4, (1.0, 0.62, 0.42, 0.92), (0.65, 0.38, 0.08, 0.92), 1.5)
    # Body & antennae
    c.draw_capsule(cx, cy - 9, cx, cy + 9, 2.5, (0.28, 0.16, 0.08, 1.0))
    c.draw_capsule(cx - 1, cy - 9, cx - 5, cy - 16, 0.9, (0.28, 0.16, 0.08, 1.0))
    c.draw_capsule(cx + 1, cy - 9, cx + 5, cy - 16, 0.9, (0.28, 0.16, 0.08, 1.0))


def main():
    ensure_dirs()
    # One-shot VFX sheets (8 frames @ 128x128, levelup 10 frames @ 160x160)
    make_sheet(os.path.join(VFX_DIR, "vfx_water_sheet.png"), 128, 128, 8, draw_vfx_water)
    make_sheet(os.path.join(VFX_DIR, "vfx_plant_sheet.png"), 128, 128, 8, draw_vfx_plant)
    make_sheet(os.path.join(VFX_DIR, "vfx_weed_sheet.png"), 128, 128, 8, draw_vfx_weed)
    make_sheet(os.path.join(VFX_DIR, "vfx_spray_sheet.png"), 128, 128, 8, draw_vfx_spray)
    make_sheet(os.path.join(VFX_DIR, "vfx_fert_sheet.png"), 128, 128, 8, draw_vfx_fert)
    make_sheet(os.path.join(VFX_DIR, "vfx_shovel_sheet.png"), 128, 128, 8, draw_vfx_shovel)
    make_sheet(os.path.join(VFX_DIR, "vfx_harvest_sheet.png"), 128, 128, 8, draw_vfx_harvest)
    make_sheet(os.path.join(VFX_DIR, "vfx_levelup_sheet.png"), 160, 160, 10, draw_vfx_levelup)

    # Looping animation sheets
    make_sheet(os.path.join(ANIM_DIR, "anim_dog_idle_sheet.png"), 128, 128, 6, lambda c, i, n: draw_dog_frame(c, i, n, False))
    make_sheet(os.path.join(ANIM_DIR, "anim_dog_alert_sheet.png"), 128, 128, 6, lambda c, i, n: draw_dog_frame(c, i, n, True))
    make_sheet(os.path.join(ANIM_DIR, "anim_bug_sheet.png"), 128, 128, 6, draw_anim_bug)
    make_sheet(os.path.join(ANIM_DIR, "anim_weed_sheet.png"), 128, 128, 6, draw_anim_weed)
    make_sheet(os.path.join(ANIM_DIR, "anim_mature_sparkle_sheet.png"), 128, 128, 8, draw_anim_mature_sparkle)
    make_sheet(os.path.join(ANIM_DIR, "anim_butterfly_sheet.png"), 96, 96, 6, draw_anim_butterfly)

    print("Generated all 14 sequence spritesheets successfully.")


if __name__ == "__main__":
    main()
