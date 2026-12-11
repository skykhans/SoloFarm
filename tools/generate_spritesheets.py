#!/usr/bin/env python3
"""
Pure-Python anti-aliased RGBA PNG spritesheet generator for SoloFarm.
Produces horizontal sequence frames (SpriteSheets) for AnimatedSprite2D:
  - assets/sprites/anim/*.png  (looping ambient animations)
"""

import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ANIM_DIR = os.path.join(ROOT, "assets", "sprites", "anim")


def ensure_dirs():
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
    make_sheet(os.path.join(ANIM_DIR, "anim_mature_sparkle_sheet.png"), 128, 128, 8, draw_anim_mature_sparkle)
    make_sheet(os.path.join(ANIM_DIR, "anim_butterfly_sheet.png"), 96, 96, 6, draw_anim_butterfly)

    print("Generated two ambient sequence spritesheets.")


if __name__ == "__main__":
    main()
