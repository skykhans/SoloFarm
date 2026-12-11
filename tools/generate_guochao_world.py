#!/usr/bin/env python3
"""
Generates Q-style Guochao auspicious cloud prop and chibi friend portraits.
"""

import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORLD_DIR = os.path.join(ROOT, "assets", "sprites", "world")
UI_DIR = os.path.join(ROOT, "assets", "sprites", "ui")


def ensure_dirs():
    os.makedirs(WORLD_DIR, exist_ok=True)
    os.makedirs(UI_DIR, exist_ok=True)


def write_svg(path: str, w: int, h: int, body: str, defs: str = "", vw: int = 0, vh: int = 0):
    vb_w = vw if vw > 0 else w
    vb_h = vh if vh > 0 else h
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {vb_w} {vb_h}">\n'
    if defs:
        svg += f"  <defs>\n{defs}\n  </defs>\n"
    svg += body + "\n</svg>\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


def generate_world_clouds():
    # Chinese Auspicious Cloud (工笔祥云)
    write_svg(os.path.join(WORLD_DIR, "cloud_1.svg"), 200, 90, """
  <path d="M24 64 Q44 64 56 54 Q66 36 88 38 Q106 24 126 36 Q148 34 156 50 Q176 52 178 64 Q162 72 134 70 L46 70 Q28 70 24 64 Z" fill="#FAF1DC" stroke="#9C7B53" stroke-width="2.4" stroke-linejoin="round" opacity="0.92"/>
  <path d="M48 64 Q56 56 66 58 Q72 62 66 66" fill="none" stroke="#B39166" stroke-width="2" stroke-linecap="round"/>
  <path d="M126 64 Q134 54 146 56 Q152 62 144 66" fill="none" stroke="#B39166" stroke-width="2" stroke-linecap="round"/>
""")


def generate_chibi_portraits():
    def make_portrait(filename: str, bg: str, robe: str, trim: str, hair: str,
                      hat_type: str, blush: str = "#E86D58", beard: bool = False):
        if hat_type == "jade_crown":
            hat_svg = f"""
  <path d="M22 30 Q48 10 74 30 Z" fill="{robe}" stroke="#422616" stroke-width="2.6"/>
  <path d="M20 30 Q48 22 76 30" fill="none" stroke="{trim}" stroke-width="5" stroke-linecap="round"/>
  <circle cx="48" cy="22" r="5" fill="{trim}" stroke="#422616" stroke-width="1.8"/>
  <path d="M74 28 Q88 22 90 32" fill="none" stroke="#C73A28" stroke-width="3.5" stroke-linecap="round"/>"""
        elif hat_type == "straw":
            hat_svg = f"""
  <ellipse cx="48" cy="26" rx="34" ry="8" fill="#E8C46D" stroke="#422616" stroke-width="2.4"/>
  <path d="M30 25 Q48 8 66 25 Z" fill="#DFB252" stroke="#422616" stroke-width="2.4"/>
  <path d="M32 23 Q48 27 64 23" fill="none" stroke="#C73A28" stroke-width="3.5"/>"""
        elif hat_type == "flower":
            hat_svg = f"""
  <circle cx="24" cy="30" r="8" fill="#F27289" stroke="#422616" stroke-width="2"/>
  <circle cx="72" cy="30" r="8" fill="#F27289" stroke="#422616" stroke-width="2"/>
  <circle cx="48" cy="20" r="5" fill="{trim}" stroke="#422616" stroke-width="1.8"/>"""
        else:
            hat_svg = f"""
  <path d="M24 28 Q48 16 72 28" fill="none" stroke="{trim}" stroke-width="5" stroke-linecap="round"/>
  <circle cx="48" cy="22" r="5" fill="#4BA165" stroke="#422616" stroke-width="1.8"/>"""

        beard_svg = ""
        if beard:
            beard_svg = f'<path d="M34 62 Q48 78 62 62 Q58 76 48 80 Q38 76 34 62 Z" fill="{hair}" stroke="#422616" stroke-width="2"/>'

        body = f"""
  <rect x="3" y="3" width="90" height="90" rx="45" fill="{bg}" stroke="#E9B949" stroke-width="4"/>
  <circle cx="48" cy="48" r="42" fill="none" stroke="#422616" stroke-width="2.4"/>
  <path d="M18 86 Q24 66 48 66 Q72 66 78 86 Z" fill="{robe}" stroke="#422616" stroke-width="2.6"/>
  <path d="M34 68 L48 82 L62 68" fill="none" stroke="{trim}" stroke-width="3.5" stroke-linejoin="round"/>
  <ellipse cx="48" cy="46" rx="26" ry="26" fill="{hair}" stroke="#422616" stroke-width="2.4"/>
  <ellipse cx="48" cy="48" rx="22" ry="20" fill="#F9CEA4" stroke="#422616" stroke-width="2.4"/>
  <ellipse cx="33" cy="53" rx="5" ry="3.2" fill="{blush}" opacity="0.55"/>
  <ellipse cx="63" cy="53" rx="5" ry="3.2" fill="{blush}" opacity="0.55"/>
  <path d="M32 39 Q37 36 42 39" fill="none" stroke="#422616" stroke-width="2.6" stroke-linecap="round"/>
  <path d="M54 39 Q59 36 64 39" fill="none" stroke="#422616" stroke-width="2.6" stroke-linecap="round"/>
  <circle cx="38" cy="46" r="4.5" fill="#2A160B"/>
  <circle cx="58" cy="46" r="4.5" fill="#2A160B"/>
  <circle cx="36.5" cy="44.5" r="1.6" fill="#FFFFFF"/>
  <circle cx="56.5" cy="44.5" r="1.6" fill="#FFFFFF"/>
  <path d="M43 56 Q48 61 53 56" fill="none" stroke="#422616" stroke-width="2.2" stroke-linecap="round"/>
  {beard_svg}
  <path d="M26 42 Q32 24 48 26 Q64 24 70 42 Q60 32 48 34 Q36 32 26 42 Z" fill="{hair}" stroke="#422616" stroke-width="2.2"/>
  {hat_svg}
"""
        write_svg(os.path.join(UI_DIR, filename), 192, 192, body, vw=96, vh=96)

    make_portrait("avatar_friend_xiaomei.svg", "#FADBE0", "#D94F6B", "#F6D87B", "#3A2216", "flower")
    make_portrait("avatar_friend_laowang.svg", "#F5DFB8", "#9E3B24", "#E9B949", "#2C1B12", "jade_crown", beard=True)
    make_portrait("avatar_friend_aqiang.svg", "#D4ECD8", "#2F7D4E", "#E9B949", "#2A1810", "straw")
    make_portrait("avatar_friend_lili.svg", "#EAD9F7", "#7A4BB8", "#F6D87B", "#3B2216", "flower")
    make_portrait("avatar_friend_xiaoming.svg", "#D6E8F8", "#2B5B8C", "#E9B949", "#28170F", "band")
    make_portrait("avatar_friend_azhai.svg", "#E6DFCE", "#5B6E7D", "#D9A84E", "#352218", "straw")


def main():
    ensure_dirs()
    generate_world_clouds()
    generate_chibi_portraits()
    print("Generated Guochao cloud prop and chibi friend portraits.")


if __name__ == "__main__":
    main()
