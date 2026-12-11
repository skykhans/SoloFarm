#!/usr/bin/env python3
"""
Generates Q-style Guochao (Chinese rice-paper, dark-umber ink, jade, cinnabar, gold)
world props, auspicious clouds, courtyard pavilion farmhouse, and chibi portraits.
"""

import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORLD_DIR = os.path.join(ROOT, "assets", "sprites", "world")
UI_DIR = os.path.join(ROOT, "assets", "sprites", "ui")


def ensure_dirs():
    os.makedirs(WORLD_DIR, exist_ok=True)
    os.makedirs(UI_DIR, exist_ok=True)


def write_svg(path: str, w: int, h: int, body: str, defs: str = ""):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n'
    if defs:
        svg += f"  <defs>\n{defs}\n  </defs>\n"
    svg += body + "\n</svg>\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


def generate_world_props():
    # 1. Traditional Chinese Jade-Tiled Courtyard Farmhouse (飞檐青瓦农舍)
    house_defs = """
    <linearGradient id="gcRoof" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#489B62"/>
      <stop offset="65%" stop-color="#2D6E45"/>
      <stop offset="100%" stop-color="#1E4D2F"/>
    </linearGradient>
    <linearGradient id="gcWall" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#FAF1DC"/>
      <stop offset="100%" stop-color="#E6D2AE"/>
    </linearGradient>"""
    house_body = """
  <!-- Diorama stone base shadow -->
  <ellipse cx="140" cy="214" rx="116" ry="20" fill="#59452D" opacity="0.28"/>
  <!-- Stone foundation platform -->
  <path d="M40 202 L240 202 L248 214 L32 214 Z" fill="#B8AC96" stroke="#422616" stroke-width="2.8" stroke-linejoin="round"/>
  <!-- Walls & red lacquer pillars -->
  <rect x="54" y="108" width="172" height="94" rx="4" fill="url(#gcWall)" stroke="#422616" stroke-width="3.2"/>
  <rect x="52" y="108" width="14" height="94" fill="#9E2B1E" stroke="#422616" stroke-width="2.6"/>
  <rect x="214" y="108" width="14" height="94" fill="#9E2B1E" stroke="#422616" stroke-width="2.6"/>
  <rect x="108" y="114" width="10" height="88" fill="#7C4422" stroke="#422616" stroke-width="2.2"/>
  <rect x="162" y="114" width="10" height="88" fill="#7C4422" stroke="#422616" stroke-width="2.2"/>
  <!-- Moon window & lattice windows -->
  <circle cx="84" cy="156" r="16" fill="#4B301B" stroke="#E9B949" stroke-width="2.8"/>
  <circle cx="84" cy="156" r="12" fill="#8CC5AE"/>
  <line x1="84" y1="144" x2="84" y2="168" stroke="#422616" stroke-width="2"/>
  <line x1="72" y1="156" x2="96" y2="156" stroke="#422616" stroke-width="2"/>
  <circle cx="196" cy="156" r="16" fill="#4B301B" stroke="#E9B949" stroke-width="2.8"/>
  <circle cx="196" cy="156" r="12" fill="#8CC5AE"/>
  <line x1="196" y1="144" x2="196" y2="168" stroke="#422616" stroke-width="2"/>
  <line x1="184" y1="156" x2="208" y2="156" stroke="#422616" stroke-width="2"/>
  <!-- Double wooden doors with brass knockers -->
  <rect x="118" y="138" width="44" height="64" fill="#A64228" stroke="#422616" stroke-width="2.8"/>
  <line x1="140" y1="138" x2="140" y2="202" stroke="#422616" stroke-width="2.4"/>
  <circle cx="133" cy="170" r="4" fill="#E9B949" stroke="#422616" stroke-width="1.4"/>
  <circle cx="147" cy="170" r="4" fill="#E9B949" stroke="#422616" stroke-width="1.4"/>
  <!-- Plaque above door -->
  <rect x="116" y="114" width="48" height="18" rx="4" fill="#4B2814" stroke="#E9B949" stroke-width="2.4"/>
  <circle cx="140" cy="123" r="4" fill="#E9B949"/>
  <!-- Sweeping Chinese upturned jade-tiled roof (飞檐) -->
  <path d="M16 112 Q60 100 140 32 Q220 100 264 112 Q242 122 224 116 L56 116 Q38 122 16 112 Z" fill="url(#gcRoof)" stroke="#422616" stroke-width="3.4" stroke-linejoin="round"/>
  <!-- Roof tile ribs -->
  <path d="M68 112 Q95 84 140 44 M98 112 Q118 82 140 44 M182 112 Q162 82 140 44 M212 112 Q185 84 140 44" fill="none" stroke="#183D25" stroke-width="2" opacity="0.65"/>
  <!-- Golden roof ridge & upturned dragon finials -->
  <path d="M112 42 Q140 30 168 42" fill="none" stroke="#E9B949" stroke-width="6" stroke-linecap="round"/>
  <circle cx="140" cy="30" r="7" fill="#E9B949" stroke="#422616" stroke-width="2"/>
  <circle cx="24" cy="108" r="5" fill="#E9B949" stroke="#422616" stroke-width="1.8"/>
  <circle cx="256" cy="108" r="5" fill="#E9B949" stroke="#422616" stroke-width="1.8"/>
  <!-- Hanging red lanterns -->
  <g transform="translate(56, 130)">
    <line x1="0" y1="-14" x2="0" y2="-6" stroke="#422616" stroke-width="2"/>
    <ellipse cx="0" cy="2" rx="9" ry="11" fill="#D93B2B" stroke="#422616" stroke-width="2"/>
    <rect x="-5" y="-10" width="10" height="3.5" fill="#E9B949" stroke="#422616" stroke-width="1.2"/>
    <rect x="-5" y="11" width="10" height="3.5" fill="#E9B949" stroke="#422616" stroke-width="1.2"/>
    <line x1="0" y1="14" x2="0" y2="21" stroke="#E9B949" stroke-width="2.5"/>
  </g>
  <g transform="translate(224, 130)">
    <line x1="0" y1="-14" x2="0" y2="-6" stroke="#422616" stroke-width="2"/>
    <ellipse cx="0" cy="2" rx="9" ry="11" fill="#D93B2B" stroke="#422616" stroke-width="2"/>
    <rect x="-5" y="-10" width="10" height="3.5" fill="#E9B949" stroke="#422616" stroke-width="1.2"/>
    <rect x="-5" y="11" width="10" height="3.5" fill="#E9B949" stroke="#422616" stroke-width="1.2"/>
    <line x1="0" y1="14" x2="0" y2="21" stroke="#E9B949" stroke-width="2.5"/>
  </g>
"""
    write_svg(os.path.join(WORLD_DIR, "farmhouse.svg"), 280, 240, house_body, house_defs)

    # 2. Chinese Courtyard Doghouse (琉璃瓦红木犬舍)
    write_svg(os.path.join(WORLD_DIR, "doghouse.svg"), 140, 140, """
  <ellipse cx="70" cy="120" rx="52" ry="12" fill="#59452D" opacity="0.28"/>
  <rect x="28" y="64" width="84" height="54" rx="4" fill="#A64228" stroke="#422616" stroke-width="3"/>
  <path d="M10 68 Q35 60 70 28 Q105 60 130 68 Q116 74 106 70 L34 70 Q24 74 10 68 Z" fill="#378052" stroke="#422616" stroke-width="3" stroke-linejoin="round"/>
  <path d="M48 118 L48 86 C48 72 92 72 92 86 L92 118 Z" fill="#3B2112" stroke="#E9B949" stroke-width="2.6"/>
  <circle cx="70" cy="30" r="5" fill="#E9B949" stroke="#422616" stroke-width="1.6"/>
  <rect x="52" y="48" width="36" height="11" rx="4" fill="#FAF1DC" stroke="#422616" stroke-width="1.8"/>
  <circle cx="70" cy="53.5" r="2.8" fill="#C73A28"/>
""")

    # 3. Guochao Conical-Hat Scarecrow (斗笠侠客稻草人)
    write_svg(os.path.join(WORLD_DIR, "scarecrow.svg"), 120, 160, """
  <ellipse cx="60" cy="144" rx="28" ry="8" fill="#59452D" opacity="0.28"/>
  <rect x="57" y="76" width="6" height="68" fill="#7C4825" stroke="#422616" stroke-width="2"/>
  <rect x="22" y="76" width="76" height="6" rx="3" fill="#7C4825" stroke="#422616" stroke-width="2"/>
  <!-- Red flowing ribbon -->
  <path d="M74 62 Q94 56 102 64 Q90 66 76 68 Z" fill="#C73A28" stroke="#422616" stroke-width="1.6"/>
  <!-- Emerald & Gold robe -->
  <path d="M38 72 L82 72 L86 108 L34 108 Z" fill="#2F7D4E" stroke="#422616" stroke-width="2.5" stroke-linejoin="round"/>
  <rect x="35" y="92" width="50" height="7" fill="#E9B949" stroke="#422616" stroke-width="1.6"/>
  <path d="M22 72 L40 72 L40 86 L22 84 Z" fill="#3C8F5B" stroke="#422616" stroke-width="2.2"/>
  <path d="M80 72 L98 72 L98 84 L80 86 Z" fill="#3C8F5B" stroke="#422616" stroke-width="2.2"/>
  <!-- Chibi head -->
  <circle cx="60" cy="54" r="18" fill="#F8D29D" stroke="#422616" stroke-width="2.5"/>
  <circle cx="52" cy="57" r="3" fill="#E57A66" opacity="0.45"/>
  <circle cx="68" cy="57" r="3" fill="#E57A66" opacity="0.45"/>
  <circle cx="53" cy="52" r="2.4" fill="#2B160B"/><circle cx="67" cy="52" r="2.4" fill="#2B160B"/>
  <path d="M53 60 Q60 65 67 60" fill="none" stroke="#422616" stroke-width="2" stroke-linecap="round"/>
  <!-- Conical Bamboo Hat (斗笠) -->
  <polygon points="24,42 60,15 96,42" fill="#E7C271" stroke="#422616" stroke-width="2.6" stroke-linejoin="round"/>
  <path d="M26 42 Q60 48 94 42" fill="none" stroke="#422616" stroke-width="2.4"/>
  <circle cx="60" cy="15" r="3.8" fill="#C73A28" stroke="#422616" stroke-width="1.4"/>
""")

    # 4. Guochao Peach-Blossom / Ancient Pine Tree (桃花树)
    write_svg(os.path.join(WORLD_DIR, "tree.svg"), 180, 220, """
  <ellipse cx="90" cy="198" rx="48" ry="14" fill="#59452D" opacity="0.28"/>
  <path d="M74 198 C78 160 80 134 68 112 L106 112 C98 134 98 160 104 198 Z" fill="#6E4123" stroke="#422616" stroke-width="3"/>
  <circle cx="54" cy="100" r="36" fill="#3E8A57" stroke="#422616" stroke-width="2.8"/>
  <circle cx="126" cy="98" r="36" fill="#2F7246" stroke="#422616" stroke-width="2.8"/>
  <circle cx="90" cy="66" r="46" fill="#52A66C" stroke="#422616" stroke-width="2.8"/>
  <circle cx="72" cy="54" r="14" fill="#82D196" opacity="0.45"/>
  <!-- Peach blossoms & tiny red lantern -->
  <circle cx="60" cy="88" r="6" fill="#F99AA8" stroke="#8C2838" stroke-width="1.4"/>
  <circle cx="114" cy="84" r="6.5" fill="#F99AA8" stroke="#8C2838" stroke-width="1.4"/>
  <circle cx="92" cy="48" r="6" fill="#FFB3BE" stroke="#8C2838" stroke-width="1.4"/>
  <circle cx="78" cy="70" r="5" fill="#FFD1DA" stroke="#8C2838" stroke-width="1.2"/>
""")

    # 5. Chinese Auspicious Cloud (工笔祥云)
    write_svg(os.path.join(WORLD_DIR, "cloud_1.svg"), 200, 90, """
  <path d="M24 64 Q44 64 56 54 Q66 36 88 38 Q106 24 126 36 Q148 34 156 50 Q176 52 178 64 Q162 72 134 70 L46 70 Q28 70 24 64 Z" fill="#FAF1DC" stroke="#9C7B53" stroke-width="2.4" stroke-linejoin="round" opacity="0.92"/>
  <path d="M48 64 Q56 56 66 58 Q72 62 66 66" fill="none" stroke="#B39166" stroke-width="2" stroke-linecap="round"/>
  <path d="M126 64 Q134 54 146 56 Q152 62 144 66" fill="none" stroke="#B39166" stroke-width="2" stroke-linecap="round"/>
""")

    # 6. Cinnabar & Gold Mailbox (朱红雕花木信箱)
    write_svg(os.path.join(WORLD_DIR, "mailbox.svg"), 100, 120, """
  <ellipse cx="50" cy="110" rx="20" ry="7" fill="#59452D" opacity="0.28"/>
  <rect x="46" y="64" width="8" height="46" fill="#6E4123" stroke="#422616" stroke-width="2"/>
  <path d="M24 66 L24 42 C24 27 76 27 76 42 L76 66 Z" fill="#B83324" stroke="#422616" stroke-width="2.8"/>
  <rect x="32" y="42" width="24" height="5" rx="2" fill="#E9B949" stroke="#422616" stroke-width="1.2"/>
  <line x1="70" y1="54" x2="70" y2="24" stroke="#422616" stroke-width="3" stroke-linecap="round"/>
  <polygon points="70,24 88,30 70,36" fill="#E9B949" stroke="#422616" stroke-width="1.6"/>
""")

    # 7. Pennant Flag Banner (inspired by the red "關" flag in reference!)
    write_svg(os.path.join(WORLD_DIR, "flag_banner.svg"), 90, 130, """
  <ellipse cx="30" cy="118" rx="18" ry="6" fill="#59452D" opacity="0.28"/>
  <line x1="28" y1="118" x2="28" y2="18" stroke="#5C341A" stroke-width="5" stroke-linecap="round"/>
  <polygon points="24,18 28,6 32,18" fill="#D9D4C8" stroke="#422616" stroke-width="2"/>
  <path d="M30 22 L78 30 L70 38 L78 46 L70 54 L78 62 L30 66 Z" fill="#C73A28" stroke="#422616" stroke-width="2.4" stroke-linejoin="round"/>
  <rect x="34" y="28" width="32" height="32" fill="none" stroke="#E9B949" stroke-width="1.8"/>
  <circle cx="50" cy="44" r="9" fill="none" stroke="#E9B949" stroke-width="2.2"/>
  <path d="M44 44 L56 44 M50 38 L50 50" stroke="#E9B949" stroke-width="2.2" stroke-linecap="round"/>
""")


def generate_chibi_portraits():
    # Chibi Q-style portraits matching the reference (2.5-head rosy cheeks, shiny dark eyes, ink outlines)
    def make_portrait(filename: str, bg: str, robe: str, trim: str, hair: str,
                      hat_type: str, blush: str = "#E86D58", beard: bool = False):
        hat_svg = ""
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
  <!-- Shoulders & Robe -->
  <path d="M18 86 Q24 66 48 66 Q72 66 78 86 Z" fill="{robe}" stroke="#422616" stroke-width="2.6"/>
  <path d="M34 68 L48 82 L62 68" fill="none" stroke="{trim}" stroke-width="3.5" stroke-linejoin="round"/>
  <!-- Back Hair -->
  <ellipse cx="48" cy="46" rx="26" ry="26" fill="{hair}" stroke="#422616" stroke-width="2.4"/>
  <!-- Chibi Face -->
  <ellipse cx="48" cy="48" rx="22" ry="20" fill="#F9CEA4" stroke="#422616" stroke-width="2.4"/>
  <!-- Rosy Cheeks -->
  <ellipse cx="33" cy="53" rx="5" ry="3.2" fill="{blush}" opacity="0.55"/>
  <ellipse cx="63" cy="53" rx="5" ry="3.2" fill="{blush}" opacity="0.55"/>
  <!-- Expressive Shiny Eyes & Brows -->
  <path d="M32 39 Q37 36 42 39" fill="none" stroke="#422616" stroke-width="2.6" stroke-linecap="round"/>
  <path d="M54 39 Q59 36 64 39" fill="none" stroke="#422616" stroke-width="2.6" stroke-linecap="round"/>
  <circle cx="38" cy="46" r="4.5" fill="#2A160B"/>
  <circle cx="58" cy="46" r="4.5" fill="#2A160B"/>
  <circle cx="36.5" cy="44.5" r="1.6" fill="#FFFFFF"/>
  <circle cx="56.5" cy="44.5" r="1.6" fill="#FFFFFF"/>
  <!-- Cheerful Smile -->
  <path d="M43 56 Q48 61 53 56" fill="none" stroke="#422616" stroke-width="2.2" stroke-linecap="round"/>
  {beard_svg}
  <!-- Bangs -->
  <path d="M26 42 Q32 24 48 26 Q64 24 70 42 Q60 32 48 34 Q36 32 26 42 Z" fill="{hair}" stroke="#422616" stroke-width="2.2"/>
  {hat_svg}
"""
        write_svg(os.path.join(UI_DIR, filename), 96, 96, body)

    # Player Farmer Portrait (inspired by reference green-and-gold jade hero!)
    make_portrait("avatar_farmer.svg", "#F4E4BE", "#2F7D4E", "#E9B949", "#2D1C12", "jade_crown")

    # 6 Friend Portraits matching FRIEND_PROFILES IDs
    make_portrait("avatar_friend_xiaomei.svg", "#FADBE0", "#D94F6B", "#F6D87B", "#3A2216", "flower")
    make_portrait("avatar_friend_laowang.svg", "#F5DFB8", "#9E3B24", "#E9B949", "#2C1B12", "jade_crown", beard=True)
    make_portrait("avatar_friend_aqiang.svg", "#D4ECD8", "#2F7D4E", "#E9B949", "#2A1810", "straw")
    make_portrait("avatar_friend_lili.svg", "#EAD9F7", "#7A4BB8", "#F6D87B", "#3B2216", "flower")
    make_portrait("avatar_friend_xiaoming.svg", "#D6E8F8", "#2B5B8C", "#E9B949", "#28170F", "band")
    make_portrait("avatar_friend_azhai.svg", "#E6DFCE", "#5B6E7D", "#D9A84E", "#352218", "straw")


def main():
    ensure_dirs()
    generate_world_props()
    generate_chibi_portraits()
    print("Generated Guochao world props and chibi portraits.")


if __name__ == "__main__":
    main()
