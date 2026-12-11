#!/usr/bin/env python3
"""
Procedural high-craft SVG sprite and WAV audio asset generator for SoloFarm.
Generates all crisp 2D vector sprites (compatible with Godot 4's ThorVG SVG rasterizer)
and warm synthesized WAV sound effects + loopable countryside BGM.
"""

import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES_SOIL = os.path.join(ROOT, "assets", "sprites", "soil")
SPRITES_CROPS = os.path.join(ROOT, "assets", "sprites", "crops")
SPRITES_WORLD = os.path.join(ROOT, "assets", "sprites", "world")
SPRITES_UI = os.path.join(ROOT, "assets", "sprites", "ui")
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")


def ensure_dirs():
    for d in (SPRITES_SOIL, SPRITES_CROPS, SPRITES_WORLD, SPRITES_UI, AUDIO_DIR):
        os.makedirs(d, exist_ok=True)


def write_svg(path: str, width: int, height: int, body: str, defs: str = "") -> None:
    svg = (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}">\n'
    )
    if defs:
        svg += f"  <defs>\n{defs}\n  </defs>\n"
    svg += body + "\n</svg>\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


# ---------------------------------------------------------------------------
# 1. SOIL TILES (220x130 isometric/angled cozy farm diamond plots)
# ---------------------------------------------------------------------------
def generate_soil_tiles():
    # Diamond vertices centered at (110, 62), width 196, height 98, depth 16
    cx, cy = 110, 58
    hw, hh = 96, 46
    top = (cx, cy - hh)
    right = (cx + hw, cy)
    bottom = (cx, cy + hh)
    left = (cx - hw, cy)
    depth = 16

    def pts(list_xy):
        return " ".join(f"{x},{y}" for x, y in list_xy)

    # Locked uncultivated grassy plot
    locked_defs = """
    <linearGradient id="grassTop" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#8FD468"/>
      <stop offset="100%" stop-color="#6BB348"/>
    </linearGradient>"""
    locked_body = f"""
  <polygon points="{pts([(left[0], left[1]+depth), (bottom[0], bottom[1]+depth), (right[0], right[1]+depth), right, bottom, left])}" fill="#5A8F3D" stroke="#456F2E" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="{pts([top, right, bottom, left])}" fill="url(#grassTop)" stroke="#4C8532" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="{pts([(cx, cy-34), (cx+72, cy), (cx, cy+34), (cx-72, cy)])}" fill="none" stroke="#A7E47D" stroke-width="2" stroke-dasharray="7 6" opacity="0.75"/>
  <!-- Cute tufts and pebbles -->
  <path d="M84 52 Q80 42 74 44 Q82 48 84 56 Q87 44 93 43 Q88 50 88 56 Z" fill="#4B8E32"/>
  <path d="M138 66 Q135 57 129 59 Q136 62 138 69 Q142 58 147 58 Q142 64 142 69 Z" fill="#4B8E32"/>
  <ellipse cx="105" cy="70" rx="6" ry="3.5" fill="#9DA89E"/>
  <ellipse cx="114" cy="72" rx="4" ry="2.5" fill="#B5BEB6"/>
  <!-- Wooden corner stakes -->
  <rect x="{left[0]+6}" y="{left[1]-10}" width="6" height="16" rx="2" fill="#8C5A2B" stroke="#5A3615" stroke-width="1.5"/>
  <rect x="{right[0]-12}" y="{right[1]-10}" width="6" height="16" rx="2" fill="#8C5A2B" stroke="#5A3615" stroke-width="1.5"/>
"""
    write_svg(os.path.join(SPRITES_SOIL, "soil_locked.svg"), 220, 130, locked_body, locked_defs)

    tiers = {
        "normal": {
            "top_a": "#B97D4B", "top_b": "#995E31", "rim": "#6E3F1C",
            "side_l": "#7F4D26", "side_r": "#663A19", "furrow": "#7D4822",
            "wet_a": "#734220", "wet_b": "#542E14", "wet_furrow": "#3F200B",
            "sparkle": ""
        },
        "red": {
            "top_a": "#D26946", "top_b": "#B24C2B", "rim": "#7D2C16",
            "side_l": "#993D21", "side_r": "#7C2D16", "furrow": "#8E361B",
            "wet_a": "#8B341C", "wet_b": "#692210", "wet_furrow": "#4E170A",
            "sparkle": '<circle cx="80" cy="56" r="2.2" fill="#FFD1B3" opacity="0.7"/><circle cx="136" cy="52" r="1.8" fill="#FFD1B3" opacity="0.6"/>'
        },
        "black": {
            "top_a": "#5C514B", "top_b": "#3E3531", "rim": "#231D1A",
            "side_l": "#362E2A", "side_r": "#261F1C", "furrow": "#2D2522",
            "wet_a": "#372E2A", "wet_b": "#201916", "wet_furrow": "#140F0D",
            "sparkle": '<circle cx="82" cy="52" r="2.2" fill="#A8E6CF" opacity="0.75"/><circle cx="134" cy="64" r="2" fill="#A8E6CF" opacity="0.75"/>'
        },
        "gold": {
            "top_a": "#F2BD4B", "top_b": "#D09026", "rim": "#945C0F",
            "side_l": "#BA7A1B", "side_r": "#945C0F", "furrow": "#B47418",
            "wet_a": "#BA7E1E", "wet_b": "#8E5A10", "wet_furrow": "#6B4107",
            "sparkle": '<polygon points="78,48 80,53 85,55 80,57 78,62 76,57 71,55 76,53" fill="#FFF7B2" opacity="0.9"/><polygon points="139,56 141,60 145,61 141,63 139,67 137,63 133,61 137,60" fill="#FFF7B2" opacity="0.85"/>'
        },
    }

    for key, pal in tiers.items():
        for wet in (False, True):
            ta = pal["wet_a"] if wet else pal["top_a"]
            tb = pal["wet_b"] if wet else pal["top_b"]
            fur = pal["wet_furrow"] if wet else pal["furrow"]
            defs = f"""
    <linearGradient id="soilTop_{key}_{wet}" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="{ta}"/>
      <stop offset="100%" stop-color="{tb}"/>
    </linearGradient>"""
            # Soil mounds/furrows along isometric slant
            furrows = ""
            for offset in (-20, -7, 7, 20):
                y_off = cy + offset
                dx = int(hw * (1.0 - abs(offset) / float(hh)) * 0.72)
                furrows += f'  <line x1="{cx-dx}" y1="{y_off}" x2="{cx+dx}" y2="{y_off}" stroke="{fur}" stroke-width="3.5" stroke-linecap="round" opacity="0.65"/>\n'
                furrows += f'  <line x1="{cx-dx}" y1="{y_off-2}" x2="{cx+dx}" y2="{y_off-2}" stroke="#FFFFFF" stroke-width="1.2" stroke-linecap="round" opacity="{0.18 if wet else 0.12}"/>\n'

            sheen = ""
            if wet:
                sheen = '  <ellipse cx="110" cy="56" rx="46" ry="18" fill="#8CD8FF" opacity="0.14"/>\n'

            body = f"""
  <!-- Wooden/Earthen raised edge -->
  <polygon points="{pts([left, bottom, (bottom[0], bottom[1]+depth), (left[0], left[1]+depth)])}" fill="{pal['side_l']}" stroke="{pal['rim']}" stroke-width="2.2" stroke-linejoin="round"/>
  <polygon points="{pts([bottom, right, (right[0], right[1]+depth), (bottom[0], bottom[1]+depth)])}" fill="{pal['side_r']}" stroke="{pal['rim']}" stroke-width="2.2" stroke-linejoin="round"/>
  <!-- Top face -->
  <polygon points="{pts([top, right, bottom, left])}" fill="url(#soilTop_{key}_{wet})" stroke="{pal['rim']}" stroke-width="2.4" stroke-linejoin="round"/>
  <polygon points="{pts([(cx, cy-hh+5), (cx+hw-10, cy), (cx, cy+hh-5), (cx-hw+10, cy)])}" fill="none" stroke="#FFFFFF" stroke-width="1.4" opacity="0.22"/>
{furrows}{sheen}  {pal['sparkle']}
"""
            suffix = "_wet" if wet else ""
            write_svg(os.path.join(SPRITES_SOIL, f"soil_{key}{suffix}.svg"), 220, 130, body, defs)


# ---------------------------------------------------------------------------
# 2. CROP GROWTH STAGES & 14 BESPOKE CROPS (160x160 viewBox)
# ---------------------------------------------------------------------------
def generate_crop_sprites():
    # Stage 0: Seed mound
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_seed.svg"), 160, 160,
        """
  <ellipse cx="80" cy="118" rx="34" ry="13" fill="#6F401C" opacity="0.45"/>
  <path d="M52 118 Q80 96 108 118 Z" fill="#8D5524" stroke="#5A3310" stroke-width="2.5"/>
  <ellipse cx="70" cy="109" rx="5" ry="3.2" transform="rotate(-20 70 109)" fill="#F7DC6F" stroke="#B7950B" stroke-width="1.4"/>
  <ellipse cx="83" cy="105" rx="5" ry="3.2" transform="rotate(15 83 105)" fill="#F9E79F" stroke="#B7950B" stroke-width="1.4"/>
  <ellipse cx="92" cy="111" rx="4.5" ry="3" transform="rotate(-10 92 111)" fill="#F4D03F" stroke="#B7950B" stroke-width="1.4"/>
"""
    )

    # Stage 1: Sprout
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_sprout.svg"), 160, 160,
        """
  <ellipse cx="80" cy="120" rx="22" ry="8" fill="#3D200B" opacity="0.35"/>
  <path d="M80 120 Q79 98 80 84" stroke="#389C43" stroke-width="5" stroke-linecap="round" fill="none"/>
  <path d="M80 92 C66 86 55 76 58 67 C68 65 77 75 80 88 Z" fill="#86EF5B" stroke="#297532" stroke-width="2.2"/>
  <path d="M80 90 C94 84 105 74 102 65 C92 63 83 73 80 86 Z" fill="#68DA40" stroke="#297532" stroke-width="2.2"/>
  <circle cx="67" cy="74" r="2.5" fill="#E3FFD9" opacity="0.85"/>
"""
    )

    # Stage 2: Growing leafy plant
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_growing.svg"), 160, 160,
        """
  <ellipse cx="80" cy="122" rx="30" ry="11" fill="#2E1808" opacity="0.35"/>
  <path d="M80 120 L80 74" stroke="#2D8A3E" stroke-width="6" stroke-linecap="round"/>
  <path d="M80 104 C56 100 42 86 45 73 C60 72 74 84 80 98 Z" fill="#5ED142" stroke="#21682B" stroke-width="2.4"/>
  <path d="M80 100 C104 96 118 82 115 69 C100 68 86 80 80 94 Z" fill="#4BC133" stroke="#21682B" stroke-width="2.4"/>
  <path d="M80 84 C62 72 54 54 62 45 C74 48 80 65 80 80 Z" fill="#7DE85C" stroke="#21682B" stroke-width="2.4"/>
  <path d="M80 82 C98 70 106 52 98 43 C86 46 80 63 80 78 Z" fill="#69D748" stroke="#21682B" stroke-width="2.4"/>
"""
    )

    # Stage 3: Flowering (with customizable blossom colors per crop!)
    # Plus Stage 5: Withered
    write_svg(
        os.path.join(SPRITES_CROPS, "stage_withered.svg"), 160, 160,
        """
  <ellipse cx="80" cy="122" rx="30" ry="10" fill="#2A1708" opacity="0.4"/>
  <path d="M80 121 Q74 96 64 82" stroke="#6E5233" stroke-width="5" stroke-linecap="round" fill="none"/>
  <path d="M80 121 Q87 95 98 84" stroke="#5E4429" stroke-width="4.5" stroke-linecap="round" fill="none"/>
  <path d="M74 96 C58 98 48 106 52 114 C64 114 72 104 74 96 Z" fill="#8C6D46" stroke="#4D371F" stroke-width="2"/>
  <path d="M88 94 C104 96 113 105 108 113 C96 113 90 103 88 94 Z" fill="#7D5E3A" stroke="#4D371F" stroke-width="2"/>
  <path d="M64 82 C54 78 46 84 48 92 C58 92 63 87 64 82 Z" fill="#9E7E53" stroke="#4D371F" stroke-width="2"/>
"""
    )

    # Generic flowering template with petal color per crop
    def make_flowering(crop_id: str, petal: str, center: str):
        body = f"""
  <ellipse cx="80" cy="123" rx="34" ry="12" fill="#2A1506" opacity="0.35"/>
  <path d="M80 120 L80 60" stroke="#2A843B" stroke-width="6" stroke-linecap="round"/>
  <path d="M80 108 C54 104 38 88 43 74 C60 72 74 86 80 100 Z" fill="#52C83B" stroke="#1E6026" stroke-width="2.4"/>
  <path d="M80 106 C106 102 122 86 117 72 C100 70 86 84 80 98 Z" fill="#46B830" stroke="#1E6026" stroke-width="2.4"/>
  <path d="M80 86 C60 74 52 54 60 44 C73 48 80 68 80 82 Z" fill="#72DF54" stroke="#1E6026" stroke-width="2.4"/>
  <path d="M80 84 C100 72 108 52 100 42 C87 46 80 66 80 80 Z" fill="#63CF46" stroke="#1E6026" stroke-width="2.4"/>
  <!-- Cute blossoms -->
  <g transform="translate(60, 56)">
    <circle cx="0" cy="-7" r="6" fill="{petal}"/><circle cx="7" cy="-2" r="6" fill="{petal}"/>
    <circle cx="4" cy="6" r="6" fill="{petal}"/><circle cx="-4" cy="6" r="6" fill="{petal}"/>
    <circle cx="-7" cy="-2" r="6" fill="{petal}"/><circle cx="0" cy="0" r="5" fill="{center}"/>
  </g>
  <g transform="translate(99, 54) scale(0.9)">
    <circle cx="0" cy="-7" r="6" fill="{petal}"/><circle cx="7" cy="-2" r="6" fill="{petal}"/>
    <circle cx="4" cy="6" r="6" fill="{petal}"/><circle cx="-4" cy="6" r="6" fill="{petal}"/>
    <circle cx="-7" cy="-2" r="6" fill="{petal}"/><circle cx="0" cy="0" r="5" fill="{center}"/>
  </g>
  <g transform="translate(80, 40) scale(1.05)">
    <circle cx="0" cy="-7" r="6" fill="{petal}"/><circle cx="7" cy="-2" r="6" fill="{petal}"/>
    <circle cx="4" cy="6" r="6" fill="{petal}"/><circle cx="-4" cy="6" r="6" fill="{petal}"/>
    <circle cx="-7" cy="-2" r="6" fill="{petal}"/><circle cx="0" cy="0" r="5" fill="{center}"/>
  </g>
"""
        write_svg(os.path.join(SPRITES_CROPS, f"crop_{crop_id}_flowering.svg"), 160, 160, body)

    flower_colors = {
        "radish": ("#FFFFFF", "#FFE066"),
        "carrot": ("#FFFDF0", "#A8E66B"),
        "cabbage": ("#FFF2A6", "#76C945"),
        "corn": ("#F5DF7B", "#D9A426"),
        "potato": ("#E6D6FF", "#FFD43B"),
        "strawberry": ("#FFFFFF", "#FFD43B"),
        "tomato": ("#FFE85C", "#E09F1F"),
        "eggplant": ("#D4A5FF", "#FFD43B"),
        "sunflower": ("#FFE066", "#8B5A2B"),
        "watermelon": ("#FFF078", "#74C646"),
        "blueberry": ("#FFEFF7", "#C6D8FF"),
        "rose": ("#FF7A99", "#FFD1DC"),
        "pineapple": ("#FF9EBB", "#FFE066"),
        "golden_apple": ("#FFF5BA", "#FFB703"),
    }
    for cid, (p, c) in flower_colors.items():
        make_flowering(cid, p, c)

    # Mature crop artwork (bespoke high-charm cartoon vector sprites)
    crops_mature = {}

    # 1. Radish (白萝卜)
    crops_mature["radish"] = (
        """
    <linearGradient id="radBody" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFFFFF"/>
      <stop offset="70%" stop-color="#F2F0E6"/>
      <stop offset="100%" stop-color="#D7D2C3"/>
    </linearGradient>""",
        """
  <ellipse cx="80" cy="124" rx="34" ry="12" fill="#321C09" opacity="0.4"/>
  <!-- Lush leafy crown -->
  <path d="M80 78 C55 62 42 36 55 24 C70 28 76 54 80 72 Z" fill="#63D443" stroke="#1E6B29" stroke-width="2.5"/>
  <path d="M80 78 C72 48 75 22 86 18 C96 24 92 52 80 72 Z" fill="#7CEB56" stroke="#1E6B29" stroke-width="2.5"/>
  <path d="M80 78 C104 64 116 40 105 28 C90 32 84 56 80 72 Z" fill="#4EC034" stroke="#1E6B29" stroke-width="2.5"/>
  <!-- Plump white radish body -->
  <path d="M58 84 C55 66 105 66 102 84 C100 108 87 124 80 128 C73 124 60 108 58 84 Z" fill="url(#radBody)" stroke="#7F7867" stroke-width="2.6"/>
  <path d="M62 84 C64 72 96 72 98 84" fill="none" stroke="#99D467" stroke-width="5" stroke-linecap="round" opacity="0.45"/>
  <ellipse cx="70" cy="86" rx="5" ry="11" transform="rotate(-10 70 86)" fill="#FFFFFF" opacity="0.8"/>
  <!-- Cute secondary mini radish -->
  <path d="M104 96 C103 86 124 86 123 96 C122 108 116 116 113 118 C110 116 105 108 104 96 Z" fill="url(#radBody)" stroke="#7F7867" stroke-width="2.2"/>
  <path d="M113 88 C108 75 112 65 117 65 C120 72 117 82 113 88 Z" fill="#63D443" stroke="#1E6B29" stroke-width="2"/>
"""
    )

    # 2. Carrot (胡萝卜)
    crops_mature["carrot"] = (
        """
    <linearGradient id="carBody" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFA938"/>
      <stop offset="100%" stop-color="#E65C1C"/>
    </linearGradient>""",
        """
  <ellipse cx="80" cy="124" rx="35" ry="12" fill="#321C09" opacity="0.4"/>
  <!-- Feathery green carrot tops -->
  <path d="M78 76 C60 56 46 38 56 26 C68 30 74 52 78 70 Z" fill="#5DD142" stroke="#1E6B29" stroke-width="2.4"/>
  <path d="M80 76 C78 46 80 22 90 22 C96 32 90 56 80 72 Z" fill="#77E857" stroke="#1E6B29" stroke-width="2.4"/>
  <path d="M82 76 C100 58 114 42 106 30 C94 34 86 56 82 72 Z" fill="#49BD34" stroke="#1E6B29" stroke-width="2.4"/>
  <!-- Main carrot -->
  <path d="M62 80 C60 66 98 66 96 80 C92 105 84 123 79 127 C74 123 66 105 62 80 Z" fill="url(#carBody)" stroke="#9C380B" stroke-width="2.6"/>
  <line x1="68" y1="86" x2="77" y2="86" stroke="#B84512" stroke-width="2" stroke-linecap="round"/>
  <line x1="81" y1="98" x2="89" y2="98" stroke="#B84512" stroke-width="2" stroke-linecap="round"/>
  <line x1="71" y1="108" x2="78" y2="108" stroke="#B84512" stroke-width="2" stroke-linecap="round"/>
  <!-- Side carrot -->
  <path d="M98 92 C97 82 120 82 118 92 C115 107 110 118 107 120 C104 118 100 107 98 92 Z" fill="url(#carBody)" stroke="#9C380B" stroke-width="2.2"/>
  <path d="M108 84 C105 70 112 60 118 64 C118 72 113 80 108 84 Z" fill="#63D443" stroke="#1E6B29" stroke-width="2"/>
"""
    )

    # 3. Cabbage (大白菜)
    crops_mature["cabbage"] = (
        """
    <radialGradient id="cabCore" cx="0.45" cy="0.45" r="0.6">
      <stop offset="0%" stop-color="#E8FFD1"/>
      <stop offset="65%" stop-color="#8DE261"/>
      <stop offset="100%" stop-color="#48B336"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="122" rx="40" ry="13" fill="#2A1708" opacity="0.4"/>
  <!-- Outer frilly leaves -->
  <path d="M38 98 C28 74 44 52 64 58 C68 78 58 104 42 106 Z" fill="#46B035" stroke="#1E6B29" stroke-width="2.5"/>
  <path d="M122 98 C132 74 116 52 96 58 C92 78 102 104 118 106 Z" fill="#3CA12C" stroke="#1E6B29" stroke-width="2.5"/>
  <!-- Plump cabbage head -->
  <ellipse cx="80" cy="86" rx="33" ry="32" fill="url(#cabCore)" stroke="#23742D" stroke-width="2.8"/>
  <!-- Rib lines -->
  <path d="M80 116 C68 102 64 78 74 58" fill="none" stroke="#FAFFE8" stroke-width="4" stroke-linecap="round" opacity="0.8"/>
  <path d="M80 116 C92 102 96 78 86 58" fill="none" stroke="#F0FFD9" stroke-width="3.5" stroke-linecap="round" opacity="0.7"/>
  <path d="M58 84 C66 64 94 64 102 84" fill="none" stroke="#2D8A3E" stroke-width="2.2" opacity="0.6"/>
"""
    )

    # 4. Corn (甜玉米)
    crops_mature["corn"] = (
        """
    <linearGradient id="cornGold" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFE45E"/>
      <stop offset="100%" stop-color="#F29F05"/>
    </linearGradient>""",
        """
  <ellipse cx="80" cy="124" rx="34" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Tall stalk & broad leaves -->
  <path d="M80 122 L80 34" stroke="#3A9D3F" stroke-width="7" stroke-linecap="round"/>
  <path d="M80 108 C50 102 36 86 42 74 C58 76 72 90 80 102 Z" fill="#4EC13D" stroke="#1E6828" stroke-width="2.4"/>
  <path d="M80 104 C110 98 124 82 118 70 C102 72 88 86 80 98 Z" fill="#42AD34" stroke="#1E6828" stroke-width="2.4"/>
  <!-- Left & right golden corn cobs -->
  <g transform="translate(64, 72) rotate(-20)">
    <ellipse cx="0" cy="0" rx="11" ry="22" fill="url(#cornGold)" stroke="#A66500" stroke-width="2.4"/>
    <line x1="-6" y1="-12" x2="6" y2="-12" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-8" y1="-4" x2="8" y2="-4" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-8" y1="4" x2="8" y2="4" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-6" y1="12" x2="6" y2="12" stroke="#D18400" stroke-width="1.5"/>
    <path d="M-12 2 C-14 18 -4 24 0 24 C4 24 14 18 12 2 C6 14 -6 14 -12 2 Z" fill="#70D948" stroke="#1E6828" stroke-width="2"/>
  </g>
  <g transform="translate(96, 70) rotate(18)">
    <ellipse cx="0" cy="0" rx="11" ry="22" fill="url(#cornGold)" stroke="#A66500" stroke-width="2.4"/>
    <line x1="-6" y1="-12" x2="6" y2="-12" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-8" y1="-4" x2="8" y2="-4" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-8" y1="4" x2="8" y2="4" stroke="#D18400" stroke-width="1.5"/>
    <line x1="-6" y1="12" x2="6" y2="12" stroke="#D18400" stroke-width="1.5"/>
    <path d="M-12 2 C-14 18 -4 24 0 24 C4 24 14 18 12 2 C6 14 -6 14 -12 2 Z" fill="#63CF3E" stroke="#1E6828" stroke-width="2"/>
  </g>
  <!-- Top tassel -->
  <path d="M80 34 Q72 22 68 24 M80 34 Q80 18 82 20 M80 34 Q90 22 93 26" stroke="#E8B931" stroke-width="3" stroke-linecap="round" fill="none"/>
"""
    )

    # 5. Potato (土豆)
    crops_mature["potato"] = (
        """
    <radialGradient id="potGrad" cx="0.35" cy="0.35" r="0.7">
      <stop offset="0%" stop-color="#F2C879"/>
      <stop offset="100%" stop-color="#B87E35"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="123" rx="38" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Bushy green foliage -->
  <path d="M80 100 L66 56 M80 100 L80 46 M80 100 L96 58" stroke="#2F8E3D" stroke-width="5" stroke-linecap="round"/>
  <circle cx="56" cy="64" r="14" fill="#5AD043" stroke="#1E6828" stroke-width="2.2"/>
  <circle cx="80" cy="52" r="16" fill="#6FE252" stroke="#1E6828" stroke-width="2.2"/>
  <circle cx="104" cy="64" r="14" fill="#4EC137" stroke="#1E6828" stroke-width="2.2"/>
  <!-- Clustered golden potatoes -->
  <ellipse cx="64" cy="108" rx="16" ry="11" transform="rotate(-12 64 108)" fill="url(#potGrad)" stroke="#754917" stroke-width="2.5"/>
  <ellipse cx="96" cy="110" rx="15" ry="10.5" transform="rotate(14 96 110)" fill="url(#potGrad)" stroke="#754917" stroke-width="2.5"/>
  <ellipse cx="80" cy="114" rx="17" ry="11.5" fill="url(#potGrad)" stroke="#754917" stroke-width="2.5"/>
  <circle cx="74" cy="111" r="1.6" fill="#754917" opacity="0.7"/>
  <circle cx="86" cy="115" r="1.6" fill="#754917" opacity="0.7"/>
"""
    )

    # 6. Strawberry (红草莓)
    crops_mature["strawberry"] = (
        """
    <radialGradient id="strRed" cx="0.35" cy="0.3" r="0.7">
      <stop offset="0%" stop-color="#FF6B7B"/>
      <stop offset="65%" stop-color="#E6223C"/>
      <stop offset="100%" stop-color="#A60F24"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="123" rx="38" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Bushy strawberry leaves -->
  <circle cx="55" cy="72" r="17" fill="#4AC139" stroke="#1E6B29" stroke-width="2.4"/>
  <circle cx="105" cy="72" r="17" fill="#3FA830" stroke="#1E6B29" stroke-width="2.4"/>
  <circle cx="80" cy="60" r="20" fill="#64DA4D" stroke="#1E6B29" stroke-width="2.4"/>
  <!-- Three plump strawberries -->
  <g transform="translate(56, 94) rotate(-10)">
    <path d="M-12 -6 C-13 -15 13 -15 12 -6 C11 8 3 16 0 17 C-3 16 -11 8 -12 -6 Z" fill="url(#strRed)" stroke="#7D0919" stroke-width="2.2"/>
    <path d="M-9 -12 L0 -7 L9 -12 L4 -16 L0 -12 L-4 -16 Z" fill="#5BD642" stroke="#1E6B29" stroke-width="1.6"/>
    <circle cx="-4" cy="-2" r="1.2" fill="#FFE875"/><circle cx="4" cy="-1" r="1.2" fill="#FFE875"/><circle cx="0" cy="6" r="1.2" fill="#FFE875"/>
  </g>
  <g transform="translate(104, 94) rotate(12)">
    <path d="M-12 -6 C-13 -15 13 -15 12 -6 C11 8 3 16 0 17 C-3 16 -11 8 -12 -6 Z" fill="url(#strRed)" stroke="#7D0919" stroke-width="2.2"/>
    <path d="M-9 -12 L0 -7 L9 -12 L4 -16 L0 -12 L-4 -16 Z" fill="#5BD642" stroke="#1E6B29" stroke-width="1.6"/>
    <circle cx="-4" cy="-2" r="1.2" fill="#FFE875"/><circle cx="4" cy="-1" r="1.2" fill="#FFE875"/><circle cx="0" cy="6" r="1.2" fill="#FFE875"/>
  </g>
  <g transform="translate(80, 102) scale(1.15)">
    <path d="M-12 -6 C-13 -15 13 -15 12 -6 C11 8 3 16 0 17 C-3 16 -11 8 -12 -6 Z" fill="url(#strRed)" stroke="#7D0919" stroke-width="2.2"/>
    <path d="M-9 -12 L0 -7 L9 -12 L4 -16 L0 -12 L-4 -16 Z" fill="#6BE652" stroke="#1E6B29" stroke-width="1.6"/>
    <circle cx="-4" cy="-2" r="1.2" fill="#FFE875"/><circle cx="4" cy="-1" r="1.2" fill="#FFE875"/><circle cx="0" cy="6" r="1.2" fill="#FFE875"/>
    <circle cx="-5" cy="4" r="1.2" fill="#FFE875"/><circle cx="5" cy="5" r="1.2" fill="#FFE875"/>
  </g>
"""
    )

    # 7. Tomato (西红柿)
    crops_mature["tomato"] = (
        """
    <radialGradient id="tomRed" cx="0.35" cy="0.3" r="0.7">
      <stop offset="0%" stop-color="#FF7F5C"/>
      <stop offset="60%" stop-color="#EE2E24"/>
      <stop offset="100%" stop-color="#A8130D"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="124" rx="36" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Wooden stake & vine -->
  <rect x="77" y="30" width="6" height="92" rx="2" fill="#9A6433" stroke="#5E3918" stroke-width="2"/>
  <path d="M80 100 Q54 78 68 56 Q88 42 102 68 Q96 92 80 100" fill="none" stroke="#2D8A3E" stroke-width="5" stroke-linecap="round"/>
  <circle cx="62" cy="54" r="13" fill="#52C83B" stroke="#1E6B29" stroke-width="2"/>
  <circle cx="96" cy="52" r="14" fill="#64DA4D" stroke="#1E6B29" stroke-width="2"/>
  <!-- Glossy tomatoes -->
  <circle cx="58" cy="86" r="14" fill="url(#tomRed)" stroke="#7A0B07" stroke-width="2.3"/>
  <ellipse cx="53" cy="80" rx="4" ry="2.5" transform="rotate(-25 53 80)" fill="#FFD3C9" opacity="0.85"/>
  <path d="M54 72 L58 76 L62 72 L58 74 Z" fill="#46B830" stroke="#1E6B29" stroke-width="1.5"/>

  <circle cx="100" cy="82" r="13" fill="url(#tomRed)" stroke="#7A0B07" stroke-width="2.3"/>
  <ellipse cx="95" cy="76" rx="3.8" ry="2.2" transform="rotate(-25 95 76)" fill="#FFD3C9" opacity="0.85"/>
  <path d="M96 69 L100 73 L104 69 L100 71 Z" fill="#46B830" stroke="#1E6B29" stroke-width="1.5"/>

  <circle cx="80" cy="100" r="15" fill="url(#tomRed)" stroke="#7A0B07" stroke-width="2.4"/>
  <ellipse cx="74" cy="94" rx="4.5" ry="2.8" transform="rotate(-25 74 94)" fill="#FFD3C9" opacity="0.85"/>
  <path d="M75 85 L80 90 L85 85 L80 87 Z" fill="#5BD642" stroke="#1E6B29" stroke-width="1.5"/>
"""
    )

    # 8. Eggplant (紫茄子)
    crops_mature["eggplant"] = (
        """
    <linearGradient id="eggGrad" x1="0.2" y1="0" x2="0.8" y2="1">
      <stop offset="0%" stop-color="#B057FF"/>
      <stop offset="60%" stop-color="#6F23B5"/>
      <stop offset="100%" stop-color="#400E75"/>
    </linearGradient>""",
        """
  <ellipse cx="80" cy="124" rx="36" ry="12" fill="#2B1607" opacity="0.4"/>
  <path d="M80 120 L80 48" stroke="#2B8439" stroke-width="6" stroke-linecap="round"/>
  <circle cx="62" cy="54" r="15" fill="#58CE41" stroke="#1E6828" stroke-width="2.2"/>
  <circle cx="96" cy="54" r="15" fill="#48B834" stroke="#1E6828" stroke-width="2.2"/>
  <!-- Hanging glossy eggplants -->
  <g transform="translate(62, 86) rotate(12)">
    <path d="M-8 -16 C-12 0 -14 20 0 22 C14 20 12 0 8 -16 Z" fill="url(#eggGrad)" stroke="#2D0754" stroke-width="2.4"/>
    <path d="M-10 -14 Q0 -6 10 -14 L4 -21 L-4 -21 Z" fill="#57C942" stroke="#1E6828" stroke-width="2"/>
    <ellipse cx="-3" cy="2" rx="2.5" ry="9" fill="#E3BFFF" opacity="0.5"/>
  </g>
  <g transform="translate(97, 88) rotate(-14)">
    <path d="M-8 -16 C-12 0 -14 20 0 22 C14 20 12 0 8 -16 Z" fill="url(#eggGrad)" stroke="#2D0754" stroke-width="2.4"/>
    <path d="M-10 -14 Q0 -6 10 -14 L4 -21 L-4 -21 Z" fill="#57C942" stroke="#1E6828" stroke-width="2"/>
    <ellipse cx="-3" cy="2" rx="2.5" ry="9" fill="#E3BFFF" opacity="0.5"/>
  </g>
"""
    )

    # 9. Sunflower (向日葵)
    petals = ""
    for i in range(12):
        ang = i * 30
        petals += f'    <ellipse cx="0" cy="-26" rx="7.5" ry="15" transform="rotate({ang})" fill="#FFD43B" stroke="#CC8800" stroke-width="1.8"/>\n'
    crops_mature["sunflower"] = (
        """
    <radialGradient id="sunDisk" cx="0.4" cy="0.4" r="0.6">
      <stop offset="0%" stop-color="#8C5327"/>
      <stop offset="100%" stop-color="#4A270D"/>
    </radialGradient>""",
        f"""
  <ellipse cx="80" cy="124" rx="34" ry="12" fill="#2B1607" opacity="0.4"/>
  <path d="M80 122 L80 58" stroke="#31913E" stroke-width="7" stroke-linecap="round"/>
  <path d="M80 104 C54 96 42 82 48 70 C62 72 74 86 80 98 Z" fill="#56CB40" stroke="#1E6828" stroke-width="2.4"/>
  <path d="M80 96 C106 88 118 74 112 62 C98 64 86 78 80 90 Z" fill="#48B834" stroke="#1E6828" stroke-width="2.4"/>
  <g transform="translate(80, 54)">
{petals}
    <circle cx="0" cy="0" r="17" fill="url(#sunDisk)" stroke="#381C06" stroke-width="2.5"/>
    <circle cx="-5" cy="-5" r="1.8" fill="#B87A45"/><circle cx="5" cy="-5" r="1.8" fill="#B87A45"/>
    <circle cx="0" cy="0" r="1.8" fill="#B87A45"/><circle cx="-6" cy="5" r="1.8" fill="#B87A45"/>
    <circle cx="6" cy="5" r="1.8" fill="#B87A45"/>
  </g>
"""
    )

    # 10. Watermelon (大西瓜)
    crops_mature["watermelon"] = (
        """
    <radialGradient id="watBody" cx="0.35" cy="0.35" r="0.7">
      <stop offset="0%" stop-color="#5FD957"/>
      <stop offset="70%" stop-color="#2B9E38"/>
      <stop offset="100%" stop-color="#176121"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="124" rx="44" ry="13" fill="#2B1607" opacity="0.45"/>
  <!-- Curly vine & leaves -->
  <path d="M40 108 Q50 86 74 84 Q96 82 118 100" fill="none" stroke="#2D8C3D" stroke-width="4.5" stroke-linecap="round"/>
  <circle cx="48" cy="88" r="11" fill="#5ED142" stroke="#1E6828" stroke-width="2"/>
  <circle cx="114" cy="86" r="12" fill="#4BC133" stroke="#1E6828" stroke-width="2"/>
  <!-- Big plump watermelon -->
  <ellipse cx="82" cy="96" rx="30" ry="26" fill="url(#watBody)" stroke="#0F4D18" stroke-width="2.8"/>
  <!-- Dark green tiger stripes -->
  <path d="M62 76 Q54 96 63 116" fill="none" stroke="#12581E" stroke-width="4.5" stroke-linecap="round"/>
  <path d="M76 71 Q70 96 76 121" fill="none" stroke="#12581E" stroke-width="4.5" stroke-linecap="round"/>
  <path d="M90 71 Q96 96 90 121" fill="none" stroke="#12581E" stroke-width="4.5" stroke-linecap="round"/>
  <path d="M104 77 Q111 96 103 115" fill="none" stroke="#12581E" stroke-width="4.5" stroke-linecap="round"/>
  <ellipse cx="69" cy="83" rx="6" ry="3.5" transform="rotate(-25 69 83)" fill="#D2FFD4" opacity="0.65"/>
"""
    )

    # 11. Blueberry (蓝莓)
    crops_mature["blueberry"] = (
        """
    <radialGradient id="bluBerry" cx="0.35" cy="0.3" r="0.7">
      <stop offset="0%" stop-color="#88A8FF"/>
      <stop offset="55%" stop-color="#3C5AD9"/>
      <stop offset="100%" stop-color="#1E2C8A"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="123" rx="38" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Lush blueberry shrub -->
  <circle cx="54" cy="84" r="22" fill="#3BAE3A" stroke="#1A5C22" stroke-width="2.4"/>
  <circle cx="106" cy="84" r="22" fill="#359E34" stroke="#1A5C22" stroke-width="2.4"/>
  <circle cx="80" cy="68" r="26" fill="#52C848" stroke="#1A5C22" stroke-width="2.4"/>
  <!-- Clusters of blueberries -->
  <circle cx="58" cy="78" r="9.5" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="72" cy="88" r="10" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="88" cy="70" r="9.5" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="102" cy="84" r="10" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="84" cy="96" r="10.5" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="70" cy="64" r="8.5" fill="url(#bluBerry)" stroke="#141F66" stroke-width="2"/>
  <circle cx="69" cy="84" r="2.2" fill="#DDE6FF" opacity="0.85"/>
  <circle cx="81" cy="92" r="2.4" fill="#DDE6FF" opacity="0.85"/>
  <circle cx="99" cy="80" r="2.2" fill="#DDE6FF" opacity="0.85"/>
"""
    )

    # 12. Rose (红玫瑰)
    crops_mature["rose"] = (
        """
    <radialGradient id="roseGrad" cx="0.4" cy="0.35" r="0.65">
      <stop offset="0%" stop-color="#FF708D"/>
      <stop offset="60%" stop-color="#D91641"/>
      <stop offset="100%" stop-color="#8A0826"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="124" rx="34" ry="12" fill="#2B1607" opacity="0.4"/>
  <path d="M80 122 L62 66 M80 122 L80 54 M80 122 L98 66" stroke="#267D34" stroke-width="5" stroke-linecap="round"/>
  <path d="M74 102 C54 96 44 82 50 74 C64 76 72 88 74 102 Z" fill="#46B830" stroke="#1E5F24" stroke-width="2.2"/>
  <path d="M86 102 C106 96 116 82 110 74 C96 76 88 88 86 102 Z" fill="#3EA62A" stroke="#1E5F24" stroke-width="2.2"/>
  <!-- Three velvety rose blooms -->
  <g transform="translate(58, 62)">
    <circle cx="0" cy="0" r="14" fill="url(#roseGrad)" stroke="#6B041B" stroke-width="2.2"/>
    <path d="M-7 -2 C-7 -8 7 -8 7 -2 C7 5 -4 6 -4 0 C-4 -3 3 -3 3 0" fill="none" stroke="#FFB3C3" stroke-width="2.2" stroke-linecap="round"/>
  </g>
  <g transform="translate(102, 62)">
    <circle cx="0" cy="0" r="14" fill="url(#roseGrad)" stroke="#6B041B" stroke-width="2.2"/>
    <path d="M-7 -2 C-7 -8 7 -8 7 -2 C7 5 -4 6 -4 0 C-4 -3 3 -3 3 0" fill="none" stroke="#FFB3C3" stroke-width="2.2" stroke-linecap="round"/>
  </g>
  <g transform="translate(80, 48) scale(1.18)">
    <circle cx="0" cy="0" r="15" fill="url(#roseGrad)" stroke="#6B041B" stroke-width="2.2"/>
    <path d="M-8 -2 C-8 -9 8 -9 8 -2 C8 6 -4 7 -4 0 C-4 -4 4 -4 4 0" fill="none" stroke="#FFC7D4" stroke-width="2.4" stroke-linecap="round"/>
  </g>
"""
    )

    # 13. Pineapple (菠萝)
    crops_mature["pineapple"] = (
        """
    <linearGradient id="pinBody" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#FFCF40"/>
      <stop offset="100%" stop-color="#D97E0D"/>
    </linearGradient>""",
        """
  <ellipse cx="80" cy="124" rx="36" ry="12" fill="#2B1607" opacity="0.4"/>
  <!-- Spiky leaf crown -->
  <path d="M80 62 L52 34 L72 52 L66 20 L80 48 L94 20 L88 52 L108 34 Z" fill="#46B83B" stroke="#1B6622" stroke-width="2.4" stroke-linejoin="round"/>
  <!-- Golden pineapple body -->
  <ellipse cx="80" cy="92" rx="26" ry="30" fill="url(#pinBody)" stroke="#8A4B04" stroke-width="2.6"/>
  <!-- Criss-cross pattern -->
  <path d="M60 76 L98 106 M60 94 L88 118 M70 66 L104 92" stroke="#A65E07" stroke-width="2" opacity="0.7"/>
  <path d="M100 76 L62 106 M100 94 L72 118 M90 66 L56 92" stroke="#A65E07" stroke-width="2" opacity="0.7"/>
  <!-- Base leaves -->
  <path d="M80 120 C56 120 40 108 44 96 C58 102 70 112 80 120 Z" fill="#3EA634" stroke="#1B6622" stroke-width="2"/>
  <path d="M80 120 C104 120 120 108 116 96 C102 102 90 112 80 120 Z" fill="#35942C" stroke="#1B6622" stroke-width="2"/>
"""
    )

    # 14. Golden Apple (黄金果)
    crops_mature["golden_apple"] = (
        """
    <radialGradient id="goldFruit" cx="0.35" cy="0.3" r="0.7">
      <stop offset="0%" stop-color="#FFF9B0"/>
      <stop offset="50%" stop-color="#FFD028"/>
      <stop offset="100%" stop-color="#D47B00"/>
    </radialGradient>""",
        """
  <ellipse cx="80" cy="124" rx="38" ry="12" fill="#2B1607" opacity="0.45"/>
  <!-- Mini golden fruit shrub -->
  <path d="M80 122 L80 62" stroke="#7D4E24" stroke-width="7" stroke-linecap="round"/>
  <circle cx="56" cy="64" r="22" fill="#4AC139" stroke="#1B6622" stroke-width="2.4"/>
  <circle cx="104" cy="64" r="22" fill="#3FA830" stroke="#1B6622" stroke-width="2.4"/>
  <circle cx="80" cy="48" r="25" fill="#68DF50" stroke="#1B6622" stroke-width="2.4"/>
  <!-- Three glowing golden apples -->
  <circle cx="62" cy="68" r="12" fill="url(#goldFruit)" stroke="#9C5700" stroke-width="2.2"/>
  <ellipse cx="58" cy="63" rx="3.5" ry="2" transform="rotate(-25 58 63)" fill="#FFFFFF" opacity="0.85"/>
  <circle cx="98" cy="70" r="12" fill="url(#goldFruit)" stroke="#9C5700" stroke-width="2.2"/>
  <ellipse cx="94" cy="65" rx="3.5" ry="2" transform="rotate(-25 94 65)" fill="#FFFFFF" opacity="0.85"/>
  <circle cx="80" cy="52" r="14" fill="url(#goldFruit)" stroke="#9C5700" stroke-width="2.4"/>
  <ellipse cx="75" cy="46" rx="4" ry="2.4" transform="rotate(-25 75 46)" fill="#FFFFFF" opacity="0.9"/>
  <!-- Star sparkles -->
  <polygon points="44,36 46,42 52,44 46,46 44,52 42,46 36,44 42,42" fill="#FFF7A8"/>
  <polygon points="116,38 118,43 123,45 118,47 116,52 114,47 109,45 114,43" fill="#FFF7A8"/>
"""
    )

    for cid, (defs, body) in crops_mature.items():
        write_svg(os.path.join(SPRITES_CROPS, f"crop_{cid}_mature.svg"), 160, 160, body, defs)

    # Hazards & Overlays (160x160)
    write_svg(
        os.path.join(SPRITES_CROPS, "hazard_weed.svg"), 160, 160,
        """
  <!-- Wild weeds around plot corners -->
  <g transform="translate(36, 110)">
    <path d="M0 10 Q-10 -6 -16 -4 Q-6 2 0 12 Q-2 -10 4 -14 Q4 0 4 12 Q12 -4 18 -2 Q10 6 6 12 Z" fill="#55AA30" stroke="#225711" stroke-width="2"/>
  </g>
  <g transform="translate(122, 108)">
    <path d="M0 10 Q-12 -4 -18 -2 Q-8 4 -2 12 Q0 -12 6 -14 Q6 0 4 12 Q12 -6 17 -4 Q9 6 6 12 Z" fill="#64BC3B" stroke="#225711" stroke-width="2"/>
  </g>
"""
    )

    write_svg(
        os.path.join(SPRITES_CROPS, "hazard_bug.svg"), 160, 160,
        """
  <!-- Cute green/orange caterpillar pest -->
  <g transform="translate(114, 72) rotate(-18)">
    <circle cx="-14" cy="2" r="7" fill="#9CE640" stroke="#2C5E12" stroke-width="2"/>
    <circle cx="-5" cy="-1" r="7.5" fill="#B5F255" stroke="#2C5E12" stroke-width="2"/>
    <circle cx="5" cy="1" r="7.5" fill="#9CE640" stroke="#2C5E12" stroke-width="2"/>
    <circle cx="15" cy="-1" r="8" fill="#C9FA6B" stroke="#2C5E12" stroke-width="2"/>
    <circle cx="18" cy="-3" r="1.8" fill="#1A1A1A"/>
    <path d="M16 -8 Q14 -15 10 -16 M20 -8 Q24 -14 27 -14" stroke="#2C5E12" stroke-width="2" fill="none" stroke-linecap="round"/>
  </g>
"""
    )

    write_svg(
        os.path.join(SPRITES_CROPS, "hazard_dry.svg"), 160, 160,
        """
  <!-- Parched soil cracks + warning droplet -->
  <path d="M46 118 L58 112 L68 122 M94 114 L106 120 L114 112" stroke="#4D290E" stroke-width="2.5" fill="none" stroke-linecap="round" opacity="0.75"/>
  <g transform="translate(42, 66)">
    <circle cx="0" cy="0" r="14" fill="#FFF3D1" stroke="#E07A1F" stroke-width="2.2"/>
    <path d="M0 -8 C5 -1 6 3 6 5 A6 6 0 1 1 -6 5 C-6 3 -5 -1 0 -8 Z" fill="#3DB2FF" stroke="#1565A8" stroke-width="1.6"/>
    <line x1="-5" y1="6" x2="5" y2="-4" stroke="#E63946" stroke-width="2.4" stroke-linecap="round"/>
  </g>
"""
    )


# ---------------------------------------------------------------------------
# 3. WORLD SCENERY (Farmhouse, Dog, Doghouse, Scarecrow, Mailbox, Tree, Clouds)
# ---------------------------------------------------------------------------
def generate_world_sprites():
    # Farmhouse / Wooden Barn
    house_defs = """
    <linearGradient id="roofRed" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#E85A42"/>
      <stop offset="100%" stop-color="#B83521"/>
    </linearGradient>
    <linearGradient id="wallWood" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FFF0D4"/>
      <stop offset="100%" stop-color="#E6C99E"/>
    </linearGradient>"""
    house_body = """
  <ellipse cx="140" cy="212" rx="115" ry="22" fill="#2A5E22" opacity="0.32"/>
  <!-- Chimney -->
  <rect x="186" y="42" width="26" height="54" rx="3" fill="#B55D44" stroke="#6E2E1E" stroke-width="3"/>
  <rect x="182" y="38" width="34" height="10" rx="3" fill="#C96D52" stroke="#6E2E1E" stroke-width="3"/>
  <!-- Cottage walls -->
  <rect x="52" y="106" width="176" height="104" rx="6" fill="url(#wallWood)" stroke="#6B4223" stroke-width="3.5"/>
  <!-- Timber framing -->
  <line x1="52" y1="136" x2="228" y2="136" stroke="#A66D3E" stroke-width="5"/>
  <!-- Roof -->
  <polygon points="32,114 140,34 248,114" fill="url(#roofRed)" stroke="#701E11" stroke-width="4" stroke-linejoin="round"/>
  <polygon points="48,112 140,46 232,112" fill="none" stroke="#FF9B85" stroke-width="2" opacity="0.5"/>
  <!-- Attic round window -->
  <circle cx="140" cy="88" r="14" fill="#9EE0FF" stroke="#6B4223" stroke-width="3.5"/>
  <line x1="140" y1="74" x2="140" y2="102" stroke="#6B4223" stroke-width="2.5"/>
  <line x1="126" y1="88" x2="154" y2="88" stroke="#6B4223" stroke-width="2.5"/>
  <!-- Wooden front door -->
  <path d="M118 210 L118 158 C118 148 162 148 162 158 L162 210 Z" fill="#9C5B2E" stroke="#542C10" stroke-width="3.2"/>
  <circle cx="152" cy="184" r="3.5" fill="#FFD166"/>
  <!-- Side window + flower box -->
  <rect x="70" y="154" width="32" height="30" rx="4" fill="#8CD8FF" stroke="#6B4223" stroke-width="3"/>
  <line x1="86" y1="154" x2="86" y2="184" stroke="#6B4223" stroke-width="2.2"/>
  <rect x="66" y="182" width="40" height="10" rx="3" fill="#8C5327" stroke="#542C10" stroke-width="2"/>
  <circle cx="75" cy="180" r="4" fill="#FF6B8B"/><circle cx="86" cy="179" r="4" fill="#FFD43B"/><circle cx="97" cy="180" r="4" fill="#FF6B8B"/>
  <!-- Side window right -->
  <rect x="178" y="154" width="32" height="30" rx="4" fill="#8CD8FF" stroke="#6B4223" stroke-width="3"/>
  <line x1="194" y1="154" x2="194" y2="184" stroke="#6B4223" stroke-width="2.2"/>
"""
    write_svg(os.path.join(SPRITES_WORLD, "farmhouse.svg"), 280, 240, house_body, house_defs)

    # Doghouse
    write_svg(
        os.path.join(SPRITES_WORLD, "doghouse.svg"), 140, 140,
        """
  <ellipse cx="70" cy="120" rx="52" ry="12" fill="#2A5E22" opacity="0.3"/>
  <rect x="28" y="64" width="84" height="56" rx="4" fill="#E3AA6B" stroke="#6B4223" stroke-width="3"/>
  <polygon points="18,68 70,28 122,68" fill="#D94F38" stroke="#752013" stroke-width="3.2" stroke-linejoin="round"/>
  <path d="M50 120 L50 88 C50 75 90 75 90 88 L90 120 Z" fill="#3D2212" stroke="#6B4223" stroke-width="2.5"/>
  <!-- Cute bone plaque -->
  <rect x="52" y="47" width="36" height="10" rx="5" fill="#FFFDF5" stroke="#8C6D46" stroke-width="1.8"/>
"""
    )

    # Guard Dog Idle & Alert
    dog_idle = """
  <ellipse cx="60" cy="102" rx="34" ry="10" fill="#2A5E22" opacity="0.32"/>
  <!-- Tail -->
  <path d="M84 82 Q100 68 94 58" fill="none" stroke="#E59838" stroke-width="8" stroke-linecap="round"/>
  <!-- Body -->
  <ellipse cx="64" cy="82" rx="22" ry="18" fill="#F2AA4C" stroke="#7A4811" stroke-width="2.8"/>
  <ellipse cx="56" cy="86" rx="12" ry="12" fill="#FFF2D6"/>
  <!-- Paws -->
  <ellipse cx="46" cy="96" rx="7" ry="5" fill="#FFF2D6" stroke="#7A4811" stroke-width="2.2"/>
  <ellipse cx="72" cy="96" rx="7" ry="5" fill="#FFF2D6" stroke="#7A4811" stroke-width="2.2"/>
  <!-- Head -->
  <circle cx="52" cy="52" r="20" fill="#F2AA4C" stroke="#7A4811" stroke-width="2.8"/>
  <!-- Ears -->
  <polygon points="36,42 32,22 47,34" fill="#D9822B" stroke="#7A4811" stroke-width="2.5" stroke-linejoin="round"/>
  <polygon points="68,42 72,22 57,34" fill="#D9822B" stroke="#7A4811" stroke-width="2.5" stroke-linejoin="round"/>
  <!-- Muzzle & eyes -->
  <ellipse cx="50" cy="59" rx="11" ry="8" fill="#FFF4DC"/>
  <circle cx="44" cy="48" r="2.8" fill="#231815"/>
  <circle cx="60" cy="48" r="2.8" fill="#231815"/>
  <ellipse cx="50" cy="56" rx="4" ry="2.8" fill="#231815"/>
  <path d="M46 62 Q50 66 54 62" fill="none" stroke="#231815" stroke-width="2" stroke-linecap="round"/>
  <!-- Red collar -->
  <path d="M38 67 Q52 74 66 67" fill="none" stroke="#E63946" stroke-width="5" stroke-linecap="round"/>
  <circle cx="51" cy="72" r="3.5" fill="#FFD166" stroke="#8C5A00" stroke-width="1.2"/>
"""
    write_svg(os.path.join(SPRITES_WORLD, "guard_dog_idle.svg"), 120, 120, dog_idle)

    dog_alert = dog_idle + """
  <!-- Barking alert star -->
  <polygon points="94,20 98,28 106,30 98,34 94,42 90,34 82,30 90,28" fill="#FFD93D" stroke="#D9531E" stroke-width="1.8"/>
"""
    write_svg(os.path.join(SPRITES_WORLD, "guard_dog_alert.svg"), 120, 120, dog_alert)

    # Scarecrow
    write_svg(
        os.path.join(SPRITES_WORLD, "scarecrow.svg"), 120, 160,
        """
  <ellipse cx="60" cy="144" rx="26" ry="8" fill="#2A5E22" opacity="0.32"/>
  <rect x="57" y="76" width="6" height="68" fill="#7D4E24" stroke="#4D2C10" stroke-width="2"/>
  <rect x="24" y="76" width="72" height="6" rx="3" fill="#7D4E24" stroke="#4D2C10" stroke-width="2"/>
  <!-- Shirt -->
  <path d="M40 72 L80 72 L84 106 L36 106 Z" fill="#4B8CD9" stroke="#224D82" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M24 72 L42 72 L42 86 L24 84 Z" fill="#4B8CD9" stroke="#224D82" stroke-width="2.2"/>
  <path d="M78 72 L96 72 L96 84 L78 86 Z" fill="#4B8CD9" stroke="#224D82" stroke-width="2.2"/>
  <!-- Pumpkin/sack head -->
  <circle cx="60" cy="52" r="18" fill="#F2C879" stroke="#8C5D1B" stroke-width="2.5"/>
  <circle cx="53" cy="50" r="2.3" fill="#2B1B0E"/><circle cx="67" cy="50" r="2.3" fill="#2B1B0E"/>
  <path d="M52 59 Q60 64 68 59" fill="none" stroke="#2B1B0E" stroke-width="2" stroke-linecap="round"/>
  <!-- Straw hat -->
  <ellipse cx="60" cy="36" rx="28" ry="7" fill="#F7D060" stroke="#9C6D14" stroke-width="2.4"/>
  <path d="M44 36 L48 18 L72 18 L76 36 Z" fill="#F7D060" stroke="#9C6D14" stroke-width="2.4"/>
  <rect x="46" y="30" width="28" height="5" fill="#E63946"/>
"""
    )

    # Tree
    write_svg(
        os.path.join(SPRITES_WORLD, "tree.svg"), 180, 220,
        """
  <ellipse cx="90" cy="198" rx="48" ry="14" fill="#26541F" opacity="0.32"/>
  <path d="M76 198 C78 158 78 134 72 118 L108 118 C102 134 102 158 104 198 Z" fill="#8C5327" stroke="#4D290F" stroke-width="3"/>
  <circle cx="56" cy="100" r="38" fill="#4BB543" stroke="#1E6822" stroke-width="3"/>
  <circle cx="124" cy="100" r="38" fill="#3FA238" stroke="#1E6822" stroke-width="3"/>
  <circle cx="90" cy="68" r="46" fill="#68D456" stroke="#1E6822" stroke-width="3"/>
  <circle cx="72" cy="56" r="14" fill="#92EE78" opacity="0.5"/>
  <circle cx="66" cy="92" r="6" fill="#FF5A5F" stroke="#9E1C20" stroke-width="1.5"/>
  <circle cx="110" cy="84" r="6" fill="#FF5A5F" stroke="#9E1C20" stroke-width="1.5"/>
  <circle cx="94" cy="52" r="6" fill="#FF5A5F" stroke="#9E1C20" stroke-width="1.5"/>
"""
    )

    # Fluffy clouds
    write_svg(
        os.path.join(SPRITES_WORLD, "cloud_1.svg"), 200, 90,
        """
  <circle cx="56" cy="56" r="24" fill="#FFFFFF" opacity="0.92"/>
  <circle cx="90" cy="44" r="30" fill="#FFFFFF" opacity="0.95"/>
  <circle cx="128" cy="52" r="26" fill="#FFFFFF" opacity="0.92"/>
  <circle cx="154" cy="60" r="18" fill="#FFFFFF" opacity="0.9"/>
  <rect x="52" y="54" width="102" height="26" rx="13" fill="#FFFFFF" opacity="0.94"/>
"""
    )

    # Mailbox
    write_svg(
        os.path.join(SPRITES_WORLD, "mailbox.svg"), 100, 120,
        """
  <ellipse cx="50" cy="110" rx="20" ry="7" fill="#2A5E22" opacity="0.3"/>
  <rect x="46" y="64" width="8" height="46" fill="#8C5327" stroke="#4D290F" stroke-width="2"/>
  <path d="M26 66 L26 42 C26 28 74 28 74 42 L74 66 Z" fill="#4BA3E3" stroke="#1E5280" stroke-width="2.8"/>
  <rect x="34" y="42" width="22" height="5" rx="2" fill="#E6F4FF"/>
  <!-- Red mail flag -->
  <line x1="68" y1="54" x2="68" y2="28" stroke="#E63946" stroke-width="3.5" stroke-linecap="round"/>
  <polygon points="68,28 84,33 68,38" fill="#E63946"/>
"""
    )


# ---------------------------------------------------------------------------
# 4. TOOL & HUD UI ICONS (64x64 crisp rounded icons)
# ---------------------------------------------------------------------------
def generate_ui_icons():
    # Hand / Harvest
    write_svg(
        os.path.join(SPRITES_UI, "tool_hand.svg"), 64, 64,
        """
  <path d="M22 36 L22 18 C22 14 27 14 27 18 L27 30 L27 14 C27 10 33 10 33 14 L33 29 L33 15 C33 11 39 11 39 15 L39 30 L39 20 C39 16 45 16 45 20 L45 38 C45 48 39 54 31 54 C24 54 18 48 15 39 C13 34 19 32 22 36 Z" fill="#FFFDF7" stroke="#4A3520" stroke-width="2.8" stroke-linejoin="round"/>
"""
    )

    # Seed bag
    write_svg(
        os.path.join(SPRITES_UI, "tool_seed.svg"), 64, 64,
        """
  <path d="M22 18 L42 18 L37 25 L27 25 Z" fill="#D4A373" stroke="#5C3D21" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M16 48 C16 32 22 25 32 25 C42 25 48 32 48 48 C48 53 42 56 32 56 C22 56 16 53 16 48 Z" fill="#E9C46A" stroke="#5C3D21" stroke-width="2.8"/>
  <path d="M25 25 L39 25" stroke="#D95D39" stroke-width="3.5" stroke-linecap="round"/>
  <path d="M32 46 L32 36 M32 40 C26 39 24 34 27 32 C30 32 32 36 32 40 Z M32 39 C38 38 40 33 37 31 C34 31 32 35 32 39 Z" stroke="#2D8A3E" stroke-width="2" fill="#63D443"/>
"""
    )

    # Watering can
    write_svg(
        os.path.join(SPRITES_UI, "tool_water.svg"), 64, 64,
        """
  <path d="M40 24 C50 20 54 34 44 40" fill="none" stroke="#1E6091" stroke-width="4" stroke-linecap="round"/>
  <polygon points="22,36 10,24 14,20 26,31" fill="#4EA8DE" stroke="#1E6091" stroke-width="2.2" stroke-linejoin="round"/>
  <rect x="20" y="27" width="24" height="23" rx="6" fill="#56CFE1" stroke="#1E6091" stroke-width="2.6"/>
  <ellipse cx="32" cy="27" rx="10" ry="3.5" fill="#90E0EF" stroke="#1E6091" stroke-width="2"/>
  <circle cx="10" cy="30" r="2.2" fill="#56CFE1"/><circle cx="7" cy="36" r="2.2" fill="#56CFE1"/>
"""
    )

    # Weed sickle / shears
    write_svg(
        os.path.join(SPRITES_UI, "tool_weed.svg"), 64, 64,
        """
  <path d="M18 46 L32 32" stroke="#9A5B2C" stroke-width="6" stroke-linecap="round"/>
  <path d="M28 36 C24 22 36 10 50 14 C40 18 36 28 34 38 Z" fill="#D9E4EC" stroke="#455A64" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M44 48 Q40 38 34 40 Q40 44 44 50 Q46 38 52 38 Q48 45 48 50 Z" fill="#63D443" stroke="#1E6828" stroke-width="1.8"/>
"""
    )

    # Pesticide spray
    write_svg(
        os.path.join(SPRITES_UI, "tool_bug.svg"), 64, 64,
        """
  <rect x="20" y="25" width="22" height="28" rx="6" fill="#6EEB83" stroke="#1B6633" stroke-width="2.6"/>
  <rect x="24" y="34" width="14" height="11" rx="2" fill="#FFFDF2"/>
  <circle cx="31" cy="39.5" r="3" fill="#E63946"/>
  <path d="M27 25 L27 16 L40 16 L44 19 L36 21 L36 25 Z" fill="#FFD166" stroke="#8C5A00" stroke-width="2.2" stroke-linejoin="round"/>
  <circle cx="49" cy="18" r="2" fill="#B5F8FE"/><circle cx="54" cy="14" r="2.2" fill="#B5F8FE"/><circle cx="53" cy="22" r="2" fill="#B5F8FE"/>
"""
    )

    # Fertilizer sack
    write_svg(
        os.path.join(SPRITES_UI, "tool_fert.svg"), 64, 64,
        """
  <path d="M16 48 C15 32 22 22 32 22 C42 22 49 32 48 48 C48 54 41 56 32 56 C23 56 16 54 16 48 Z" fill="#F4A261" stroke="#7A3B12" stroke-width="2.6"/>
  <path d="M23 15 L41 15 L36 22 L28 22 Z" fill="#E76F51" stroke="#7A3B12" stroke-width="2.2"/>
  <polygon points="34,29 25,41 32,41 29,51 39,38 32,38" fill="#FFE66D" stroke="#A66500" stroke-width="1.6" stroke-linejoin="round"/>
"""
    )

    # Shovel
    write_svg(
        os.path.join(SPRITES_UI, "tool_shovel.svg"), 64, 64,
        """
  <line x1="20" y1="44" x2="46" y2="18" stroke="#9C5B2E" stroke-width="6" stroke-linecap="round"/>
  <path d="M42 14 L50 22" stroke="#6B3D1A" stroke-width="5" stroke-linecap="round"/>
  <path d="M12 52 L16 38 L26 48 Z" fill="#CFD8DC" stroke="#455A64" stroke-width="2.4" stroke-linejoin="round"/>
"""
    )

    # Coin icon
    write_svg(
        os.path.join(SPRITES_UI, "icon_coin.svg"), 64, 64,
        """
  <circle cx="32" cy="32" r="25" fill="#FFCA28" stroke="#B26A00" stroke-width="3.5"/>
  <circle cx="32" cy="32" r="19" fill="#FFE066" stroke="#D48800" stroke-width="2"/>
  <rect x="27" y="27" width="10" height="10" rx="1.5" fill="#D48800"/>
"""
    )

    # Gem / Voucher icon
    write_svg(
        os.path.join(SPRITES_UI, "icon_gem.svg"), 64, 64,
        """
  <polygon points="18,16 46,16 56,28 32,54 8,28" fill="#4CC9F0" stroke="#1D5D9B" stroke-width="3" stroke-linejoin="round"/>
  <polygon points="24,16 40,16 44,28 32,50 20,28" fill="#90E0EF" opacity="0.65"/>
  <line x1="8" y1="28" x2="56" y2="28" stroke="#1D5D9B" stroke-width="2"/>
"""
    )


# ---------------------------------------------------------------------------
# 5. COZY SOUND EFFECTS & LOOPABLE BGM (16-bit 44.1kHz mono WAV)
# ---------------------------------------------------------------------------
SAMPLE_RATE = 44100


def write_wav(path: str, samples):
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        packed = bytearray()
        for s in samples:
            val = max(-0.98, min(0.98, s))
            packed.extend(struct.pack("<h", int(val * 32767)))
        wf.writeframes(bytes(packed))


def synth_note(freq: float, dur: float, amp: float = 0.35, wave_type: str = "sine",
               attack: float = 0.008, decay: float = 0.08) -> list:
    n = int(SAMPLE_RATE * dur)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = 1.0
        if t < attack:
            env = t / max(0.001, attack)
        else:
            env = math.exp(-(t - attack) / max(0.005, decay))
        if t > dur - 0.015:
            env *= max(0.0, (dur - t) / 0.015)

        if wave_type == "sine":
            val = math.sin(2.0 * math.pi * freq * t) + 0.25 * math.sin(4.0 * math.pi * freq * t)
        elif wave_type == "triangle":
            p = (t * freq) % 1.0
            val = 4.0 * abs(p - 0.5) - 1.0
        else:
            val = math.sin(2.0 * math.pi * freq * t)
        out.append(val * env * amp)
    return out


def mix_into(buf: list, start_sec: float, src: list):
    idx = int(start_sec * SAMPLE_RATE)
    for i, v in enumerate(src):
        pos = idx + i
        if 0 <= pos < len(buf):
            buf[pos] += v


def generate_audio():
    rng = random.Random(42)

    # 1. Soft wooden UI click
    write_wav(os.path.join(AUDIO_DIR, "sfx_click.wav"), synth_note(680, 0.06, 0.28, "triangle", 0.002, 0.02))

    # 2. Plant seed (earthy pat + soft sprout chime)
    buf = [0.0] * int(SAMPLE_RATE * 0.28)
    mix_into(buf, 0.0, synth_note(220, 0.09, 0.35, "triangle", 0.004, 0.03))
    mix_into(buf, 0.06, synth_note(523.25, 0.14, 0.25, "sine", 0.005, 0.06))
    mix_into(buf, 0.11, synth_note(659.25, 0.16, 0.24, "sine", 0.005, 0.07))
    write_wav(os.path.join(AUDIO_DIR, "sfx_plant.wav"), buf)

    # 3. Water splash (bubbly droplets)
    buf = [0.0] * int(SAMPLE_RATE * 0.42)
    for k, f in enumerate((420, 560, 740, 620, 880)):
        mix_into(buf, k * 0.055, synth_note(f, 0.12, 0.22, "sine", 0.004, 0.04))
    write_wav(os.path.join(AUDIO_DIR, "sfx_water.wav"), buf)

    # 4. Weed snip
    buf = [0.0] * int(SAMPLE_RATE * 0.2)
    mix_into(buf, 0.0, synth_note(950, 0.06, 0.2, "triangle", 0.002, 0.02))
    mix_into(buf, 0.07, synth_note(1180, 0.07, 0.2, "triangle", 0.002, 0.02))
    write_wav(os.path.join(AUDIO_DIR, "sfx_weed.wav"), buf)

    # 5. Pesticide spray
    n_spray = int(SAMPLE_RATE * 0.28)
    spray = []
    for i in range(n_spray):
        t = i / SAMPLE_RATE
        env = math.sin(min(1.0, t / 0.04) * math.pi * 0.5) * math.exp(-t / 0.11)
        noise = rng.uniform(-0.22, 0.22)
        spray.append(noise * env + 0.15 * math.sin(2 * math.pi * (800 - t * 600) * t) * env)
    write_wav(os.path.join(AUDIO_DIR, "sfx_spray.wav"), spray)

    # 6. Fertilizer sparkle
    buf = [0.0] * int(SAMPLE_RATE * 0.45)
    for k, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        mix_into(buf, k * 0.06, synth_note(f, 0.18, 0.22, "sine", 0.005, 0.08))
    write_wav(os.path.join(AUDIO_DIR, "sfx_fert.wav"), buf)

    # 7. Shovel scoop
    buf = [0.0] * int(SAMPLE_RATE * 0.22)
    for i in range(len(buf)):
        t = i / SAMPLE_RATE
        f = 180 - 90 * min(1.0, t / 0.15)
        buf[i] = (0.35 * math.sin(2 * math.pi * f * t) + rng.uniform(-0.08, 0.08)) * math.exp(-t / 0.07)
    write_wav(os.path.join(AUDIO_DIR, "sfx_shovel.wav"), buf)

    # 8. Harvest chime
    buf = [0.0] * int(SAMPLE_RATE * 0.42)
    for k, f in enumerate((587.33, 739.99, 880.0, 1174.66)):
        mix_into(buf, k * 0.055, synth_note(f, 0.2, 0.26, "sine", 0.004, 0.08))
    write_wav(os.path.join(AUDIO_DIR, "sfx_harvest.wav"), buf)

    # 9. Coin clink (classic double chime)
    buf = [0.0] * int(SAMPLE_RATE * 0.38)
    mix_into(buf, 0.0, synth_note(987.77, 0.12, 0.26, "sine", 0.003, 0.05))
    mix_into(buf, 0.08, synth_note(1318.51, 0.26, 0.28, "sine", 0.003, 0.11))
    write_wav(os.path.join(AUDIO_DIR, "sfx_coin.wav"), buf)

    # 10. Steal crop (cheeky blip + coin)
    buf = [0.0] * int(SAMPLE_RATE * 0.36)
    mix_into(buf, 0.0, synth_note(660, 0.08, 0.22, "triangle", 0.003, 0.03))
    mix_into(buf, 0.07, synth_note(880, 0.08, 0.22, "triangle", 0.003, 0.03))
    mix_into(buf, 0.14, synth_note(1318.51, 0.2, 0.24, "sine", 0.003, 0.09))
    write_wav(os.path.join(AUDIO_DIR, "sfx_steal.wav"), buf)

    # 11. Cute double dog bark ("Woof woof!")
    buf = [0.0] * int(SAMPLE_RATE * 0.45)
    for start in (0.0, 0.18):
        dur = 0.12
        n = int(SAMPLE_RATE * dur)
        for i in range(n):
            t = i / SAMPLE_RATE
            f = 340 - 160 * (t / dur)
            env = math.sin((t / dur) * math.pi)
            val = (0.45 * math.sin(2 * math.pi * f * t) + 0.25 * math.sin(4 * math.pi * f * t)) * env
            idx = int(start * SAMPLE_RATE) + i
            if idx < len(buf):
                buf[idx] += val
    write_wav(os.path.join(AUDIO_DIR, "sfx_dog.wav"), buf)

    # 12. Level up fanfare
    buf = [0.0] * int(SAMPLE_RATE * 0.9)
    notes = [(0.0, 523.25), (0.11, 659.25), (0.22, 783.99), (0.35, 1046.50)]
    for start, freq in notes:
        mix_into(buf, start, synth_note(freq, 0.45, 0.26, "sine", 0.006, 0.18))
    mix_into(buf, 0.35, synth_note(523.25, 0.5, 0.16, "triangle", 0.01, 0.22))
    write_wav(os.path.join(AUDIO_DIR, "sfx_levelup.wav"), buf)

    # 13. Soft error bonk
    buf = [0.0] * int(SAMPLE_RATE * 0.22)
    mix_into(buf, 0.0, synth_note(190, 0.16, 0.28, "triangle", 0.005, 0.07))
    write_wav(os.path.join(AUDIO_DIR, "sfx_error.wav"), buf)

    # 14. Seamless cozy pastoral loop BGM (16 seconds at 120 BPM = 32 beats)
    total_dur = 16.0
    bgm = [0.0] * int(SAMPLE_RATE * total_dur)
    # Gentle C-major pentatonic kalimba melody + warm bass pad
    chords = [
        (0.0, [261.63, 329.63, 392.00]),   # C
        (2.0, [220.00, 261.63, 329.63]),   # Am
        (4.0, [174.61, 220.00, 261.63]),   # F
        (6.0, [196.00, 246.94, 293.66]),   # G
        (8.0, [261.63, 329.63, 392.00]),   # C
        (10.0, [220.00, 261.63, 329.63]),  # Am
        (12.0, [174.61, 220.00, 261.63]),  # F
        (14.0, [196.00, 246.94, 293.66]),  # G
    ]
    for start, freqs in chords:
        for f in freqs:
            mix_into(bgm, start, synth_note(f * 0.5, 1.9, 0.055, "sine", 0.08, 1.1))

    melody = [
        (0.0, 523.25), (0.5, 659.25), (1.0, 783.99), (1.5, 659.25),
        (2.0, 587.33), (2.5, 523.25), (3.0, 440.00), (3.5, 523.25),
        (4.0, 698.46), (4.5, 659.25), (5.0, 587.33), (5.5, 523.25),
        (6.0, 587.33), (6.5, 659.25), (7.0, 783.99), (7.5, 587.33),
        (8.0, 523.25), (8.5, 659.25), (9.0, 783.99), (9.5, 880.00),
        (10.0, 783.99), (10.5, 659.25), (11.0, 587.33), (11.5, 523.25),
        (12.0, 440.00), (12.5, 523.25), (13.0, 659.25), (13.5, 587.33),
        (14.0, 523.25), (14.5, 493.88), (15.0, 392.00), (15.5, 493.88),
    ]
    for start, f in melody:
        mix_into(bgm, start, synth_note(f, 0.55, 0.11, "sine", 0.015, 0.25))

    write_wav(os.path.join(AUDIO_DIR, "bgm_farm.wav"), bgm)


def main():
    ensure_dirs()
    generate_soil_tiles()
    generate_crop_sprites()
    generate_world_sprites()
    generate_ui_icons()
    generate_audio()
    import generate_spritesheets
    generate_spritesheets.main()
    print("All SoloFarm SVG sprites, sequence spritesheets, and WAV audio assets generated successfully.")


if __name__ == "__main__":
    main()
