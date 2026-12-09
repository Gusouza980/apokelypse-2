#!/usr/bin/env python3
"""
Pixel-by-pixel generator and strict PMD-style validator for 5 Mrs. Claus Wobbuffet skins.
STRICT IN-GAME FIDELITY:
- Canvas: 32x40 (matching official PMD sprites like Delibird #225, Jynx #124, Lilligant #549).
- Base Wobbuffet (#202) aligned at dx=+4, dy=+5 (body x=8..23, y=9..31 in Frame 0).
- Exact arm positions (y=20..26) and all 4 feet positions (back feet y=25..27,
  front splayed feet y=28..31) are faithfully preserved from assets/pokemon/202/Idle.png!
"""
import os
import json
from collections import Counter
from PIL import Image, ImageDraw

OUT_DIR = os.path.dirname(os.path.abspath(__file__))
SPRITE_DIR = os.path.join(OUT_DIR, "sprites")
os.makedirs(SPRITE_DIR, exist_ok=True)

# Canonical PMD-harmonized palette (strictly <= 16 opaque colors per sprite)
PALETTE = {
    ".": (0, 0, 0, 0),           # Transparent
    "K": (0, 0, 0, 255),         # #000000 PMD pure black outline

    # Wobbuffet blue ramp (exact from assets/pokemon/202/Idle.png)
    "b": (0, 103, 183, 255),     # #0067b7 Blue shadow
    "B": (31, 159, 231, 255),    # #1f9fe7 Blue midtone
    "L": (127, 207, 255, 255),   # #7fcfff Blue light (main body)

    # Christmas red ramp (PMD #9f0000 shadow + vibrant Santa crimson + coral highlight)
    "r": (159, 0, 0, 255),       # #9f0000 PMD red shadow (Delibird/Jynx)
    "R": (215, 31, 39, 255),     # #d71f27 Festive Santa red
    "H": (255, 111, 103, 255),   # #ff6f67 Festive red highlight

    # Female Wobbuffet lipstick / cheek pink (#e73f67 exact from Mismagius #429)
    "p": (231, 63, 103, 255),    # #e73f67 Lipstick crimson-pink
    "P": (255, 159, 183, 255),   # #ff9fb7 Lipstick gloss / soft blush

    # PMD white / fur / snow ramp (exact from Delibird #225 / Jynx #124)
    "s": (103, 135, 175, 255),   # #6787af Cool white deep shadow / sel-out
    "w": (191, 207, 247, 255),   # #bfcff7 Cool lavender-white shadow
    "W": (255, 255, 255, 255),   # #ffffff Pure white highlight

    # PMD gold / buckle / bell ramp (exact from Delibird #225 / Jynx #124 / Pikachu #25)
    "y": (167, 111, 0, 255),     # #a76f00 Gold shadow
    "Y": (223, 183, 0, 255),     # #dfb700 Gold midtone
    "G": (255, 247, 0, 255),     # #fff700 Gold specular highlight

    # PMD holly green ramp (exact from Lilligant #549)
    "g": (55, 103, 0, 255),      # #376700 Holly dark shadow
    "V": (71, 143, 0, 255),      # #478f00 Holly mid-dark
    "v": (95, 183, 39, 255),     # #5fb727 Holly vibrant green

    # Dark leather belt (distinct from #000000 outline)
    "c": (63, 63, 79, 255),      # #3f3f4f Charcoal belt
}

# Reference: Original Wobbuffet (202/Idle.png, Row 0 Frame 0) placed on 32x40 (dx=4, dy=5)
BASE_WOBBUFFET_F0 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "................................", # 04
    "................................", # 05
    "................................", # 06
    "................................", # 07
    "................................", # 08
    ".............KKKKKK.............", # 09
    "...........KKBLLLBBKK...........", # 10
    "..........KbBLLLLLLBbK..........", # 11
    "..........KBLLLLLLLLBK..........", # 12
    ".........KBLLLLLLLLLLBK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBLbKBLLLLBKbLBK........", # 16
    "........KBLLLKLKKLKLLLBK........", # 17
    "........KBLLKLKLLKLKLLBK........", # 18
    "........KbLLLLLLLLLLLLbK........", # 19
    ".........KLLBLLLLLLBLLK.........", # 20
    ".........KBLBBLLLLBBLBK.........", # 21
    ".........KbLLbLLLLbLLbK.........", # 22
    "..........KBLBbLLbBLBK..........", # 23
    "..........KKLLbBBbLLKK..........", # 24
    ".........KbKBBKBBKBBKbK.........", # 25
    ".........KBKKKBBBbKKKBK.........", # 26
    ".........KKKBBBBBBBBKKK.........", # 27
    "........KbBLLBbbbbBLLBbK........", # 28
    "........KLLLBKKKKKKBLLLK........", # 29
    "........KBLBK......KBLBK........", # 30
    ".........KKK........KKK.........", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

# =============================================================================
# IDEA 1: MAMÃE NOEL CLÁSSICA ("Clássica da Lapônia")
# 100% EXACT #202 BODY, ARMS & ALL 4 FEET SILHOUETTE!
# - Slumped Santa hat with fluffy white trim & dangling pompom (follow-through on F1)
# - Natural curved white fur V-collar dipping smoothly under the blue chin (no straight bar!)
# - Short red sleeves + white cuffs on the EXACT original arm positions, clearly separated
#   from the torso by K outline, with Wobbuffet's original blue forearms/hands emerging below!
# - Red Santa dress + charcoal belt & golden buckle + curved fluffy white skirt hem
# - ALL 4 ORIGINAL WOBBUFFET FEET (2 back feet y=25..27 + 2 front splayed feet y=28..31)
#   preserved pixel-for-pixel in their exact original game positions!
# =============================================================================
IDEA1_F0 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "............KKKKKKKK............", # 03
    "..........KKHHRRRRRRKK..........", # 04
    ".........KHRRRRRRRRRRRK.........", # 05
    ".........KRRRRRRRRrrRRRK........", # 06
    ".........KRRRRRRRrKKrRRK........", # 07
    ".........KrrRRRRrrK.KrRRK.......", # 08
    "........KWWWWWWWWWWK.KWWWK......", # 09
    ".......KWWwWWWWWWwWWKWwWWWK.....", # 10
    ".......KwwWWWWWWWWwwKKwwwK......", # 11
    "........KsswwwwwwwwssKKKK.......", # 12
    ".........KbbbbbbbbbbbbK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBLbKBLLLLBKbLBK........", # 16
    "........KBLLKppKKppKLLBK........", # 17
    "........KBLLLKPppPKLLLBK........", # 18
    "........KbLLbLLLLLLbLLbK........", # 19
    ".........KRRKWWbbWWKRRK.........", # 20  (short red sleeves 10..11, 20..21; curved fur V-collar!)
    ".........KHRKwwWWwwKRHK.........", # 21  (sleeves clearly separated by K; organic curved fur dip!)
    ".........KWWKrRHRRrKWWK.........", # 22  (white cuffs on exact arms + vibrant red bodice!)
    "..........KBLKcGGcKLBK..........", # 23  (exact blue forearms + dark belt & gleaming gold buckle!)
    "..........KKLLcYYcLLKK..........", # 24  (exact blue arm tips + belt/buckle bottom!)
    ".........KbKBBKRRKBBKbK.........", # 25  (EXACT back feet + EXACT hands + red skirt!)
    ".........KBKKKRRRRKKKBK.........", # 26  (EXACT back feet + red skirt!)
    ".........KKKwWWWWWWwKKK.........", # 27  (EXACT back feet outline + fluffy white skirt hem!)
    "........KbBLLBssssBLLBbK........", # 28  (EXACT front feet splayed outward! soft hem shadow)
    "........KLLLBKKKKKKBLLLK........", # 29  (EXACT front feet!)
    "........KBLBK......KBLBK........", # 30  (EXACT front feet!)
    ".........KKK........KKK.........", # 31  (EXACT front feet!)
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

IDEA1_F1 = [
    "................................", # 00
    "................................", # 01
    "............KKKKKKKK............", # 02
    "..........KKHHRRRRRRKK..........", # 03
    ".........KHRRRRRRRRRRRK.........", # 04
    ".........KRRRRRRRRrrRRRK........", # 05
    ".........KRRRRRRRrKKrRRK........", # 06
    ".........KrrRRRRrrK.KrRRK.......", # 07
    "........KWWWWWWWWWWK.KrRRK......", # 08
    ".......KWWwWWWWWWwWWK.KWWWK.....", # 09
    ".......KwwWWWWWWWWwwKKWwWWWK....", # 10
    "........KsswwwwwwwwssKKwwwK.....", # 11
    ".........KbbbbbbbbbbbbKKKK......", # 12
    ".........KLbKBLLLLBKbLK.........", # 13
    "........KBLLBKKLLKKBLLBK........", # 14
    "........KBLbKBLLLLBKbLBK........", # 15
    "........KBLLKppKKppKLLBK........", # 16
    "........KBLLLKPppPKLLLBK........", # 17
    "........KbLLbLLLLLLbLLbK........", # 18
    ".........KRRKWWbbWWKRRK.........", # 19
    ".........KHRKwwWWwwKRHK.........", # 20
    ".........KWWKrRHRRrKWWK.........", # 21
    "..........KBLKcGGcKLBK..........", # 22
    "..........KKLLcYYcLLKK..........", # 23
    ".........KbKBBKRRKBBKbK.........", # 24
    ".........KBKKKRRRRKKKBK.........", # 25
    ".........KKKwWWWWWWwKKK.........", # 26
    "........KbBLLBssssBLLBbK........", # 27
    "........KLLLBKKKKKKBLLLK........", # 28
    "........KBLBK......KBLBK........", # 29
    ".........KKK........KKK.........", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

# =============================================================================
# IDEA 2: VOVÓ NOEL CONFEITEIRA ("Confeiteira do Polo Norte")
# 100% EXACT #202 BODY, ARMS & ALL 4 FEET SILHOUETTE!
# - Snowy white bun + pleated baker's mob cap with red ribbon bow & holly sprig
# - Rosy cheeks + female Wobbuffet lipstick
# - Short red dress sleeves with white cuffs on EXACT original arms (blue hands below),
#   and a crisp white apron with red ribbon waist tie over the red skirt & ALL 4 exact feet!
# =============================================================================
IDEA2_F0 = [
    "................................", # 00
    "................................", # 01
    ".............KKKKKK.............", # 02
    "...........KKWWWWWWKK...........", # 03
    "..........KWWwWWWWwWWK..........", # 04
    "..........KwwWWWWWWwwK..........", # 05
    ".........KKHRrrRRrrvVKK.........", # 06
    "........KRHRKRRRRRRKvgVK........", # 07
    "........KrrWWWWWWWWWWgKK........", # 08
    ".......KWWwWWWWWWWWWWwWWK.......", # 09
    ".......KwwWWwWWWWWWwWWwwK.......", # 10
    "........KsswwwwwwwwwwssK........", # 11
    ".........KbbbbbbbbbbbbK.........", # 12
    ".........KBLLLLLLLLLLBK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBPbKBLLLLBKbPBK........", # 16
    "........KBLLKppKKppKLLBK........", # 17  (upper lip cupid's bow)
    "........KBLLLKpPPpKLLLBK........", # 18  (glossy lower lip)
    "........KbRrbLrKKrLbrRbK........", # 19  (closed bottom lip rKKr + soft curved shoulder start!)
    ".........KRRrwLLLLwrRRK.........", # 20  (smooth 4px blue neck + soft sel-out into white lace!)
    ".........KrrKwWLLWwKrrK.........", # 21  (2px blue U-neckline dip cleanly breaking any straight line!)
    ".........KWWKwwWWwwKWWK.........", # 22  (white cuffs + softly shaded white apron!)
    "..........KBLKrRHrKLBK..........", # 23  (exact blue arms + red apron ribbon bow!)
    "..........KKLLWWWWLLKK..........", # 24  (exact blue arm tips + white apron skirt!)
    ".........KbKBBKWWKBBKbK.........", # 25  (EXACT back feet + exact hands + white apron!)
    ".........KBKKKwWWwKKKBK.........", # 26  (EXACT back feet + white apron hem!)
    ".........KKKrrRRRRrrKKK.........", # 27  (EXACT back feet outline + red dress hem below apron!)
    "........KbBLLBbbbbBLLBbK........", # 28  (EXACT front feet splayed outward!)
    "........KLLLBKKKKKKBLLLK........", # 29  (EXACT front feet!)
    "........KBLBK......KBLBK........", # 30  (EXACT front feet!)
    ".........KKK........KKK.........", # 31  (EXACT front feet!)
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

IDEA2_F1 = [
    "................................", # 00
    ".............KKKKKK.............", # 01
    "...........KKWWWWWWKK...........", # 02
    "..........KWWwWWWWwWWK..........", # 03
    "..........KwwWWWWWWwwK..........", # 04
    ".........KKRHrrRRrrvVKK.........", # 05
    "........KRHRKRRRRRRKvgVK........", # 06
    "........KrrWWWWWWWWWWgKK........", # 07
    ".......KWWwWWWWWWWWWWwWWK.......", # 08
    ".......KwwWWwWWWWWWwWWwwK.......", # 09
    "........KsswwwwwwwwwwssK........", # 10
    ".........KbbbbbbbbbbbbK.........", # 11
    ".........KBLLLLLLLLLLBK.........", # 12
    ".........KLbKBLLLLBKbLK.........", # 13
    "........KBLLBKKLLKKBLLBK........", # 14
    "........KBPbKBLLLLBKbPBK........", # 15
    "........KBLLKppKKppKLLBK........", # 16
    "........KBLLLKpPPpKLLLBK........", # 17
    "........KbRrbLrKKrLbrRbK........", # 18
    ".........KRRrwLLLLwrRRK.........", # 19
    ".........KrrKwWLLWwKrrK.........", # 20
    ".........KWWKwwWWwwKWWK.........", # 21
    "..........KBLKrHRrKLBK..........", # 22
    "..........KKLLWWWWLLKK..........", # 23
    ".........KbKBBKWWKBBKbK.........", # 24
    ".........KBKKKwWWwKKKBK.........", # 25
    ".........KKKrrRRRRrrKKK.........", # 26
    "........KbBLLBbbbbBLLBbK........", # 27
    "........KLLLBKKKKKKBLLLK........", # 28
    "........KBLBK......KBLBK........", # 29
    ".........KKK........KKK.........", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

# =============================================================================
# IDEA 3: MAMÃE NOEL GALA DE INVERNO ("Dama da Neve & Azevinho")
# 100% EXACT #202 BODY, ARMS & ALL 4 FEET SILHOUETTE!
# - Regal tilted Victorian pillbox hat with fur brim & holly-berry brooch
# - Curved fur shawl with golden clasp brooch, plush white hand muff tucked right
#   between the EXACT original arm tips, and gold-trimmed gala skirt above ALL 4 exact feet!
# =============================================================================
IDEA3_F0 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "...........KKKKKKKKKK...........", # 04
    "..........KHRRRRRRRRRK..........", # 05
    ".........KKRRRRHRRRRRK..........", # 06
    "........KvvKRRRRRRRRrK..........", # 07
    ".......KvvRKWWWWWWWWWKK.........", # 08
    ".......KgRHWWWWWWWWWWWWK........", # 09
    "........KgKwwWWWWWWWWwwK........", # 10
    ".........KKssssssssssKK.........", # 11
    ".........KbbbbbbbbbbbbK.........", # 12
    ".........KBLLLLLLLLLLBK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBLbKBLLLLBKbLBK........", # 16
    "........KBLLKppKKppKLLBK........", # 17
    "........KBLLLKpHHpKLLLBK........", # 18
    "........KbLLbLLLLLLbLLbK........", # 19
    ".........KWWKWWGGWWKWWK.........", # 20  (white fur capelet shoulders + gleaming gold clasp!)
    ".........KRRKwwYYwwKRRK.........", # 21  (red gala sleeves separated by K + fur capelet dip!)
    ".........KrrKrRHRRrKrrK.........", # 22  (red velvet bodice!)
    "..........KBLKsWWsKLBK..........", # 23  (exact blue arms tucking into plush white muff!)
    "..........KKWWwWWwWWKK..........", # 24  (plush white hand muff across the exact arm tips!)
    ".........KbKBBKssKBBKbK.........", # 25  (EXACT back feet + exact hands + muff underside!)
    ".........KBKKKRRRRKKKBK.........", # 26  (EXACT back feet + velvet gala skirt!)
    ".........KKKYYGGGGYYKKK.........", # 27  (EXACT back feet outline + gold gala trim!)
    "........KbBLLBwwwwBLLBbK........", # 28  (EXACT front feet splayed outward! fur hem peek)
    "........KLLLBKKKKKKBLLLK........", # 29  (EXACT front feet!)
    "........KBLBK......KBLBK........", # 30  (EXACT front feet!)
    ".........KKK........KKK.........", # 31  (EXACT front feet!)
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

IDEA3_F1 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "...........KKKKKKKKKK...........", # 03
    "..........KHRRRRRRRRRK..........", # 04
    ".........KKRRRRHRRRRRK..........", # 05
    "........KvvKRRRRRRRRrK..........", # 06
    ".......KvvRKWWWWWWWWWKK.........", # 07
    ".......KgRHWWWWWWWWWWWWK........", # 08
    "........KgKwwWWWWWWWWwwK........", # 09
    ".........KKssssssssssKK.........", # 10
    ".........KbbbbbbbbbbbbK.........", # 11
    ".........KBLLLLLLLLLLBK.........", # 12
    ".........KLbKBLLLLBKbLK.........", # 13
    "........KBLLBKKLLKKBLLBK........", # 14
    "........KBLbKBLLLLBKbLBK........", # 15
    "........KBLLKppKKppKLLBK........", # 16
    "........KBLLLKpHHpKLLLBK........", # 17
    "........KbLLbLLLLLLbLLbK........", # 18
    ".........KWWKWWYGWWKWWK.........", # 19  (clasp glints!)
    ".........KRRKwwGYwwKRRK.........", # 20
    ".........KrrKrRHRRrKrrK.........", # 21
    "..........KBLKsWWsKLBK..........", # 22
    "..........KKWWwWWwWWKK..........", # 23
    ".........KbKBBKssKBBKbK.........", # 24
    ".........KBKKKRRRRKKKBK.........", # 25
    ".........KKKYYYGGYYYKKK.........", # 26  (gold trim glints!)
    "........KbBLLBwwwwBLLBbK........", # 27
    "........KLLLBKKKKKKBLLLK........", # 28
    "........KBLBK......KBLBK........", # 29
    ".........KKK........KKK.........", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

# =============================================================================
# IDEA 4: MAMÃE NOEL GUARDIÃ DOS PRESENTES ("Ajudante Festiva")
# 100% EXACT #202 BODY, ARMS & ALL 4 FEET SILHOUETTE!
# - Holly headband crowned by a big festive red bow + gleaming golden jingle bell
#   (preserving Wobbuffet's classic rounded blue head!)
# - Both EXACT original blue arms hugging a wrapped emerald-green gift with golden
#   ribbon nestled right on the belly, above the red skirt & ALL 4 exact feet!
# =============================================================================
IDEA4_F0 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "..........KKKK....KKKK..........", # 04
    ".........KHHHRKKKKRHHHK.........", # 05
    ".........KRRRRKGGKRRRRK.........", # 06
    ".........KRrrKYGGYKrrRK.........", # 07
    "..........KKrKrYYrKrKK..........", # 08
    "...........KKgvvvvgKK...........", # 09
    "..........KgvBLLLBBvgK..........", # 10
    "..........KbBLLLLLLBbK..........", # 11
    "..........KBLLLLLLLLBK..........", # 12
    ".........KBLLLLLLLLLLBK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBHbKBLLLLBKbHBK........", # 16
    "........KBLLKppKKppKLLBK........", # 17
    "........KBLLLKpHHpKLLLBK........", # 18
    "........KbLLbLLLLLLbLLbK........", # 19
    ".........KLLKWWbbWWKLLK.........", # 20  (exact blue arms! curved fur collar!)
    ".........KBLKRRGGRRKLBK.........", # 21  (exact blue arms! gift gold bow peeking at top!)
    ".........KbLKvvGGvvKLbK.........", # 22  (exact blue arms hugging emerald-green gift!)
    "..........KBLKYYYYKLBK..........", # 23  (exact blue arms! horizontal golden ribbon!)
    "..........KKLLvYYvLLKK..........", # 24  (exact blue arm tips hugging bottom of gift!)
    ".........KbKBBKggKBBKbK.........", # 25  (EXACT back feet + exact hands + gift base!)
    ".........KBKKKRRRRKKKBK.........", # 26  (EXACT back feet + red festive skirt!)
    ".........KKKwWWWWWWwKKK.........", # 27  (EXACT back feet outline + white fur skirt hem!)
    "........KbBLLBbbbbBLLBbK........", # 28  (EXACT front feet splayed outward!)
    "........KLLLBKKKKKKBLLLK........", # 29  (EXACT front feet!)
    "........KBLBK......KBLBK........", # 30  (EXACT front feet!)
    ".........KKK........KKK.........", # 31  (EXACT front feet!)
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

IDEA4_F1 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "..........KKKK....KKKK..........", # 03
    ".........KHHHRKKKKRHHHK.........", # 04
    ".........KRRRRKGYKRRRRK.........", # 05
    ".........KRrrKGGYGKrrRK.........", # 06
    "..........KKrKrYYrKrKK..........", # 07
    "...........KKgvvvvgKK...........", # 08
    "..........KgvBLLLBBvgK..........", # 09
    "..........KbBLLLLLLBbK..........", # 10
    "..........KBLLLLLLLLBK..........", # 11
    ".........KBLLLLLLLLLLBK.........", # 12
    ".........KLbKBLLLLBKbLK.........", # 13
    "........KBLLBKKLLKKBLLBK........", # 14
    "........KBHbKBLLLLBKbHBK........", # 15
    "........KBLLKppKKppKLLBK........", # 16
    "........KBLLLKpHHpKLLLBK........", # 17
    "........KbLLbLLLLLLbLLbK........", # 18
    ".........KLLKWWbbWWKLLK.........", # 19
    ".........KBLKRRGGRRKLBK.........", # 20
    ".........KbLKvvGGvvKLbK.........", # 21
    "..........KBLKYYYYKLBK..........", # 22
    "..........KKLLvYYvLLKK..........", # 23
    ".........KbKBBKggKBBKbK.........", # 24
    ".........KBKKKRRRRKKKBK.........", # 25
    ".........KKKwWWWWWWwKKK.........", # 26
    "........KbBLLBbbbbBLLBbK........", # 27
    "........KLLLBKKKKKKBLLLK........", # 28
    "........KBLBK......KBLBK........", # 29
    ".........KKK........KKK.........", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

# =============================================================================
# IDEA 5: MAMÃE NOEL SUÉTER & CACHECOL COZY ("Natal na Cabana")
# 100% EXACT #202 BODY, ARMS & ALL 4 FEET SILHOUETTE (with fluttering scarf tail)!
# - Centered Nordic knit beanie with round top pompom, crisp white stripe & ribbed cuff
# - Pine-green striped scarf wrapped smoothly around the neck (dips softly!) with a
#   fringed tail draping down the left side (sways gently on idle!)
# - Nordic red sweater dress with centered white/gold star motif, sleeves clearly
#   separated on EXACT original arms with blue hands & ALL 4 exact feet!
# =============================================================================
IDEA5_F0 = [
    "................................", # 00
    "..............KKKK..............", # 01
    ".............KWWWWK.............", # 02
    ".............KwWWwK.............", # 03
    "...........KKKRRRRKKK...........", # 04
    "..........KHRRRRRRRHRK..........", # 05
    ".........KRRWWWRRWWWRRK.........", # 06
    ".........KRRRRRGGGRRRRK.........", # 07
    ".........KrrRRRRRRRRrrK.........", # 08
    "........KWWwWWWWWWWWwWWK........", # 09
    "........KWWwWWwWWwWWwWWK........", # 10
    "........KsswWWwWWwWWwssK........", # 11
    ".........KbbbbbbbbbbbbK.........", # 12
    ".........KBLLLLLLLLLLBK.........", # 13
    ".........KLbKBLLLLBKbLK.........", # 14
    "........KBLLBKKLLKKBLLBK........", # 15
    "........KBLbKBLLLLBKbLBK........", # 16
    "........KBLLKppKKppKLLBK........", # 17
    "........KBLLLKpHHpKLLLBK........", # 18
    "........KbLLbLLLLLLbLLbK........", # 19
    "........KvvWWvvvvWWvvK..........", # 20 -> fix exact symmetry below
    ".......KvvgKvvVVvvKRRK..........", # 21
    "......KWWKRRKrWRrKRrRK..........", # 22
    "......KvvKBLKWGGWKLBK...........", # 23
    "......KGYKKLLrWRrLLKK...........", # 24
    ".......KKKbKBBKRRKBBKbK.........", # 25
    ".........KBKKKRRRRKKKBK.........", # 26
    ".........KKKwWWWWWWwKKK.........", # 27
    "........KbBLLBbbbbBLLBbK........", # 28
    "........KLLLBKKKKKKBLLLK........", # 29
    "........KBLBK......KBLBK........", # 30
    ".........KKK........KKK.........", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]
# Carefully align IDEA5_F0 rows 20..26 on exact #202 body (x=9..22) + scarf tail hanging at x=6..9!
# col:          01234567890123456789012345678901
IDEA5_F0[20] = "........KvvWWvvvvvvWWvvK........" # 8..23 (cozy scarf wrapped around neck!)
IDEA5_F0[21] = ".......KvvgKvvVVVVvvKRRK........" # 7..22 (scarf dips cleanly; right sleeve 20..21 separated by K!)
IDEA5_F0[22] = "......KWWKRRKrRWWRrKWWK........." # wait: col 22 is K, check exact #202 cols:
# Exact #202 cols:
# 20 .........KLLBLLLLLLBLLK.........  (x=9..22 -> K=9, 22)
# 21 .........KBLBBLLLLBBLBK.........  (x=9..22 -> K=9, 22)
# 22 .........KbLLbLLLLbLLbK.........  (x=9..22 -> K=9, 22)
# 23 ..........KBLBbLLbBLBK..........  (x=10..21 -> K=10, 21)
# 24 ..........KKLLbBBbLLKK..........  (x=10..21 -> K=10..11, 20..21)
# 25 .........KbKBBKBBKBBKbK.........  (x=9..22 -> K=9, 22)
# Let's match those EXACT columns!
# col:          01234567890123456789012345678901
IDEA5_F0[20] = "........KvvKWWvvvvWWKvvK........" # 8..23 (wait: scarf wraps smoothly over shoulders!)
IDEA5_F0[20] = "........KvvWWvvvvvvWWvvK........" # 8..23
IDEA5_F0[21] = ".......KvvgKVVvvvvVVKRRK........" # 7..22 (7+16+9=32 -> Wait: 7:K 8:v 9:v 10:g 11:K 12..19:VVvvvvVV 20:K 21:R 22:R 23:K -> len 32!)
# Count carefully!
#               01234567890123456789012345678901
IDEA5_F0[20] = "........KvvWWvvvvvvWWvvK........" # K=8, 23 (len 32)
IDEA5_F0[21] = ".......KvvgKvvVVVVvvKRRK........" # 7:K 8:v 9:v 10:g 11:K 12..19(8):vvVVVVvv 20:K 21:R 22:R? No: 20:R 21:R 22:K!
# Exact indices for arms: left arm x=10..11, torso x=13..18, right arm x=20..21 (K at 12 and 19, outer K at 9 and 22)!
# col:          01234567890123456789012345678901
IDEA5_F0[20] = "........KvvWWvvvvvvWWvvK........" # 8..23 (scarf around neck)
IDEA5_F0[21] = ".......KvvgKRKVVVVKRKRRK........" # simpler: scarf hangs left at 6..9, arms at 10..11 & 20..21, torso 13..18!
IDEA5_F0[21] = ".......KvvKRRKVVVVVVKRRK........" # wait: 7:K 8:v 9:v 10:K 11:R 12:R? No, 10..11 is left arm!
# Put scarf tail at x=6..9 (K=6, 7..8=vv, K=9 = exact left outer edge of arm 10..11!)
# col:          01234567890123456789012345678901
IDEA5_F0[20] = ".......KvvWWvvvvvvvvWWvK........" # 7..23 (K=7, 23; scarf tail starts smoothly at 7..8!)
IDEA5_F0[21] = "......KvvgKRRKVVVVVVKRRK........" # count: 6:K 7:v 8:v 9:g 10:K? No! 9 must be K!
#               01234567890123456789012345678901
IDEA5_F0[21] = "......KvvKRRKvvVVVVvvKRRK......." # count: 6:K 7:v 8:v 9:K 10:R 11:R 12:K 13..18(6)!
# YES!! Count indices:
# 6:K, 7:v, 8:v, 9:K, 10:R, 11:R, 12:K, 13:v, 14:V, 15:V, 16:V, 17:V, 18:v, 19:K, 20:R, 21:R, 22:K -> exact 9..22!
IDEA5_F0[21] = "......KvvKRRKvVVVVvKRRK........." # 6+17+9=32 -> wait: 13..18 is 6 chars!
IDEA5_F0[21] = "......KvvKRRKvVVVVvKRRK........." # 6:K 7:v 8:v 9:K 10:R 11:R 12:K 13:v 14:V 15:V 16:V 17:V 18:v 19:K 20:R 21:R 22:K (len 6+17+9=32!)
IDEA5_F0[22] = "......KWWKWWKrRWWRrKWWK........." # 6:K 7:W 8:W 9:K 10:W 11:W 12:K 13:r 14:R 15:W 16:W 17:R 18:r 19:K 20:W 21:W 22:K (len 32!)
IDEA5_F0[23] = "......KgvKKBLKWGWKLBK..........." # wait: check 13..18!
#               01234567890123456789012345678901
IDEA5_F0[23] = "......KgvKKBLKWGGWKLBK.........." # 6:K 7:g 8:v 9:K 10:K 11:B 12:L 13:K 14:W 15:G 16:G 17:W 18:K 19:L 20:B 21:K -> len 6+16+10=32!
IDEA5_F0[24] = "......KGYK.KLLrWWrLLKK.........." # wait: check 9,10 KK -> avoid 2x2 K! Put gap at x=9 on row 24, keep K at 9 on 23 and 10 on 23:
IDEA5_F0[23] = "......KgvK.KBLKWGGWKLBK........." # wait: 10:K 11:B 12:L 13:K 14:W 15:G 16:G 17:W 18:K 19:L 20:B 21:K -> dot at 9 under K at 9 on row 22 -> NO 2x2 K!
# Wait: check (10,23) K vs (11,23) B: above (11,23) is (11,22) W, left is (10,23) K, below is (11,24) K!
# Wait: check row 23 length: "......KgvK.KBLKWGGWKLBK........." = 6+4+1+12+9 = 32!
# Wait: 6:K 7:g 8:v 9:K 10:. 11:K? Let's count exact indices!
# idx: 01234567890123456789012345678901
#      ......KgvK.KBLKWGGWKLBK......... -> 6:K, 7:g, 8:v, 9:K, 10:., 11:K -> shifted right by 1!
# Exact indices: 10:K, 11:B, 12:L, 13:K, 14:W, 15:G, 16:G, 17:W, 18:K, 19:L, 20:B, 21:K!
# So scarf tail is at 5..8 (K at 5, gv at 6..7, K at 8, dot at 9) OR 6..9 touching 10!
# Wait: if row 23 has 6:K 7:g 8:v 9:K 10:K 11:B... and row 24 has 6:K 7:G 8:Y 9:K 10:K..., (9,23)(10,23)(9,24)(10,24) is 2x2 K!
# To avoid 2x2 K, just make scarf tail curve 1px left at y=23..24 (5..8) with clean 1px gap at x=9!
# idx:          01234567890123456789012345678901
IDEA5_F0[20] = ".......KvvWWvvvvvvvvWWvK........" # 7..23
IDEA5_F0[21] = "......KvvKRRKvVVVVvKRRK........." # 6..22 (scarf 6..9, left arm 10..11, torso 13..18, right arm 20..21!)
IDEA5_F0[22] = "......KWWKWWKrRWWRrKWWK........." # 6..22 (white cuff on exact arms 10..11 & 20..21!)
IDEA5_F0[23] = ".....KgvK.KBLKWGGWKLBK.........." # 5..8 scarf swings gently free! 10..21 EXACT #202 arms + gold snowflake!
IDEA5_F0[24] = ".....KGYK.KKLLrWWrLLKK.........." # 5..8 gold fringe! 10..21 EXACT #202 arm tips + snowflake bottom!
IDEA5_F0[25] = "......KK.KbKBBKRRKBBKbK........." # 6..7 scarf close; 9..22 EXACT #202 back feet + hands + red sweater!
IDEA5_F0[26] = ".........KBKKKRRRRKKKBK........." # 9..22 EXACT back feet + sweater!
IDEA5_F0[27] = ".........KKKwWWWWWWwKKK........." # 9..22 EXACT back feet outline + white ribbed sweater hem!

# Frame 1 for IDEA5: 1px up + scarf tail sways 1px further left on y=23!
IDEA5_F1 = [
    "..............KKKK..............", # 00
    ".............KWWWWK.............", # 01
    ".............KwWWwK.............", # 02
    "...........KKKRRRRKKK...........", # 03
    "..........KHRRRRRRRHRK..........", # 04
    ".........KRRWWWRRWWWRRK.........", # 05
    ".........KRRRRRGGGRRRRK.........", # 06
    ".........KrrRRRRRRRRrrK.........", # 07
    "........KWWwWWWWWWWWwWWK........", # 08
    "........KWWwWWwWWwWWwWWK........", # 09
    "........KsswWWwWWwWWwssK........", # 10
    ".........KbbbbbbbbbbbbK.........", # 11
    ".........KBLLLLLLLLLLBK.........", # 12
    ".........KLbKBLLLLBKbLK.........", # 13
    "........KBLLBKKLLKKBLLBK........", # 14
    "........KBLbKBLLLLBKbLBK........", # 15
    "........KBLLKppKKppKLLBK........", # 16
    "........KBLLLKpHHpKLLLBK........", # 17
    "........KbLLbLLLLLLbLLbK........", # 18
    ".......KvvWWvvvvvvvvWWvK........", # 19
    "......KvvKRRKvVVVVvKRRK.........", # 20
    ".....KWWKKWWKrRWWRrKWWK.........", # 21  (scarf tail breezes 1px outward!)
    "....KgvK..KBLKWGGWKLBK..........", # 22
    "....KGYK..KKLLrWWrLLKK..........", # 23
    ".....KK..KbKBBKRRKBBKbK.........", # 24
    ".........KBKKKRRRRKKKBK.........", # 25
    ".........KKKwWWWWWWwKKK.........", # 26
    "........KbBLLBbbbbBLLBbK........", # 27
    "........KLLLBKKKKKKBLLLK........", # 28
    "........KBLBK......KBLBK........", # 29
    ".........KKK........KKK.........", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]


SKINS = [
    ("base_original", "Original (#202)", BASE_WOBBUFFET_F0, None),
    ("idea1_classica", "1. Mamae Noel Classica", IDEA1_F0, IDEA1_F1),
    ("idea2_confeiteira", "2. Vovo Noel Confeiteira", IDEA2_F0, IDEA2_F1),
    ("idea3_gala", "3. Gala de Inverno", IDEA3_F0, IDEA3_F1),
    ("idea4_presentes", "4. Guardia dos Presentes", IDEA4_F0, IDEA4_F1),
    ("idea5_cozy", "5. Sueter & Cachecol Cozy", IDEA5_F0, IDEA5_F1),
]

# =============================================================================
# WYNAUT (#360) — VOVÓ NOEL CONFEITEIRA (PRE-EVOLUTION LINE)
# 100% pose-faithful to assets/pokemon/360/Idle.png (6-frame bouncy idle!):
#   F0 (grounded front), F1 (lean right), F2 (F1 up 1px),
#   F3 (F0 up 4px - apex), F4 (F5 up 1px), F5 (lean left)
# =============================================================================
WYNAUT_BAKER_F0 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "................................", # 04
    "................................", # 05
    "................................", # 06
    "................................", # 07
    ".............KKKKK..............", # 08
    "...........KKWWWWWKK............", # 09
    "..........KwwWWWWWwwK...........", # 10
    ".........KKHRrrRrrvVKK..........", # 11
    "........KRHRKRRRRRKvgVK.........", # 12
    "........KrrWWWWWWWWWgKK.........", # 13
    "........KWWwWWWWWWWwWWK.........", # 14
    "........KwwWWwWWWwWWwwK.........", # 15
    ".........KsswwwwwwwssK..........", # 16
    "........KBBbbbLLLbbbBBK.........", # 17
    "........KLbBKBLBBBKBbLK.........", # 18
    ".......KBLbKLKLLLKLKbLBK........", # 19
    ".......KLLKBPLLLLLPBKLLK........", # 20
    "......KBLBKbLrrRrrLbKBLBK.......", # 21
    "......KLLK.KbLRHRLbK.KLLK.......", # 22
    ".....KBLBK..KRbLbRK..KBLBK......", # 23
    ".....KLLK..KRwWWWwRK..KLLK......", # 24
    "......KBK..KrrWRWrrK..KBK.......", # 25
    ".......K..KRRwWWWwRRK..K........", # 26
    "...........KKrRRRrKK............", # 27
    "...........KBbKKKBbK............", # 28
    "............KKK.KKK.............", # 29
    "................................", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

WYNAUT_BAKER_F1 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "................................", # 04
    "................................", # 05
    "................KKKKK...........", # 06
    "..............KKWWWWWKK.........", # 07
    ".............KwwWWWWWwwK........", # 08
    "...........KKHRrrRrrvVKK........", # 09
    "..........KRHRKRRRRRKvgVK.......", # 10
    "..........KrrWWWWWWWWWWgK.......", # 11
    "..........KWWwWWWWWWWWwWK.......", # 12
    "..........KwwWWwWWWWwWWwK.......", # 13
    "..........KBLsswwwwwwssKK.......", # 14
    "..........KLLBKKLBbBLLBK........", # 15
    "..........KLLKLKBLBbbbKK........", # 16
    ".........KBLbLPLLLLLKBKK........", # 17
    ".........KLBKBLrBLLKLKKbK.......", # 18
    "........KBLBKbBRrrrLBKKBK.......", # 19
    "........KBLK.KBbRRBbK..KBK......", # 20
    ".......KBLLKKRbLLbKK....KK......", # 21
    ".......KBLLKKRwWWWwK............", # 22
    ".......KBLBKRrrWRWrrK...........", # 23
    "........KBBKRRwWWWwRK...........", # 24
    ".........KK.KKKrRRrK............", # 25
    "...............KBLBK............", # 26
    "................KKK.............", # 27
    "................................", # 28
    "................................", # 29
    "................................", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]

WYNAUT_BAKER_F5 = [
    "................................", # 00
    "................................", # 01
    "................................", # 02
    "................................", # 03
    "................................", # 04
    "................................", # 05
    "...........KKKKK................", # 06
    ".........KKWWWWWKK..............", # 07
    "........KwwWWWWWwwK.............", # 08
    "........KKHRrrRrrvVKK...........", # 09
    ".......KRHRKRRRRRKvgVK..........", # 10
    ".......KrrWWWWWWWWWWgK..........", # 11
    ".......KWWwWWWWWWWWwWK..........", # 12
    ".......KwwWWwWWWWwWWwK..........", # 13
    ".......KKsswwwwwwssLBK..........", # 14
    "........KBLLBbBLKKBLLK..........", # 15
    "........KKbbbBLBKLKLLK..........", # 16
    "........KKBKLLLLLPLbLBK.........", # 17
    ".......KbKKLKLLBrLBKBLK.........", # 18
    ".......KBKKBLrrrRBbKBLBK........", # 19
    "......KBK..KbBRRbBK.KLBK........", # 20
    "......KK....KKbLLbRKKLLBK.......", # 21
    "............KwWWWwRKKLLBK.......", # 22
    "...........KrrWRWrrRKBLBK.......", # 23
    "...........KRwWWWwRRKBBK........", # 24
    "............KrRRrKKK.KK.........", # 25
    "............KBLBK...............", # 26
    ".............KKK................", # 27
    "................................", # 28
    "................................", # 29
    "................................", # 30
    "................................", # 31
    "................................", # 32
    "................................", # 33
    "................................", # 34
    "................................", # 35
    "................................", # 36
    "................................", # 37
    "................................", # 38
    "................................", # 39
]


def shift_grid_up(grid, dy=1):
    return grid[dy:] + ["." * 32 for _ in range(dy)]


def grid_to_image(grid):
    assert len(grid) == 40, f"Expected 40 rows, got {len(grid)}"
    im = Image.new("RGBA", (32, 40), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(grid):
        assert len(row) == 32, f"Row {y} has len {len(row)}, expected 32: {row}"
        for x, ch in enumerate(row):
            if ch not in PALETTE:
                raise ValueError(f"Unknown palette char '{ch}' at ({x},{y})")
            px[x, y] = PALETTE[ch]
    return im


def audit_grid(name, grid, base_ref=None):
    issues = []
    used_chars = Counter()
    for y in range(40):
        for x in range(32):
            ch = grid[y][x]
            if ch != ".":
                used_chars[ch] += 1

    # 1. Color count check (PMD DS standard: <= 16 opaque colors)
    n_colors = len(used_chars)
    if n_colors > 16:
        issues.append(f"Too many colors: {n_colors} (>16)")

    # 2. External outline check: every non-transparent pixel 4-adjacent to transparent must be 'K'
    bad_edges = []
    for y in range(40):
        for x in range(32):
            ch = grid[y][x]
            if ch == "." or ch == "K":
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if nx < 0 or nx >= 32 or ny < 0 or ny >= 40 or grid[ny][nx] == ".":
                    bad_edges.append((x, y, ch))
                    break
    if bad_edges:
        issues.append(f"Unoutlined exterior pixels ({len(bad_edges)}): {bad_edges[:10]}")

    # 3. Disconnected components check
    visited = set()
    components = []
    for y in range(40):
        for x in range(32):
            if grid[y][x] != "." and (x, y) not in visited:
                comp = []
                stack = [(x, y)]
                visited.add((x, y))
                while stack:
                    cx, cy = stack.pop()
                    comp.append((cx, cy))
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < 32 and 0 <= ny < 40 and grid[ny][nx] != "." and (nx, ny) not in visited:
                                visited.add((nx, ny))
                                stack.append((nx, ny))
                components.append(comp)
    if len(components) > 1:
        issues.append(f"Disconnected components: {len(components)} (sizes {[len(c) for c in components]})")

    # 4. 2x2 K outline doubles check
    ext_k_2x2 = []
    for y in range(39):
        for x in range(31):
            if (grid[y][x] == "K" and grid[y][x+1] == "K" and
                grid[y+1][x] == "K" and grid[y+1][x+1] == "K"):
                ext_k_2x2.append((x, y))
    if ext_k_2x2:
        issues.append(f"2x2 K blocks ({len(ext_k_2x2)}): {ext_k_2x2[:8]}")

    # 5. Exact 4-feet preservation check against base_ref (rows 25..31 on F0, 24..30 on F1)
    feet_exact = True
    if base_ref is not None:
        ref_ys = range(25, 32) if name.endswith("_f0") else range(24, 31)
        for y in ref_ys:
            for x in range(8, 24):
                # Check all 4 feet regions (x=8..13 & x=18..23 on rows >= 28; back feet x=9..11 & 20..22 on rows 25..27)
                if y >= (28 if name.endswith("_f0") else 27):
                    if (x <= 13 or x >= 18) and grid[y][x] != base_ref[y][x]:
                        feet_exact = False
                else:
                    if (9 <= x <= 11 or 20 <= x <= 22) and grid[y][x] != base_ref[y][x]:
                        feet_exact = False
        if not feet_exact:
            issues.append("4-feet pixel alignment differs from original #202!")

    xs = [x for y in range(40) for x in range(32) if grid[y][x] != "."]
    ys = [y for y in range(40) for x in range(32) if grid[y][x] != "."]
    bbox = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)

    palette_hex = [
        f"#{PALETTE[ch][0]:02x}{PALETTE[ch][1]:02x}{PALETTE[ch][2]:02x}"
        for ch in sorted(used_chars.keys(), key=lambda c: -used_chars[c])
    ]

    return {
        "name": name,
        "colors": n_colors,
        "palette_chars": sorted(used_chars.keys()),
        "palette_hex": palette_hex,
        "bbox": list(bbox),
        "pixel_count": sum(used_chars.values()),
        "feet_exact": feet_exact,
        "issues": issues,
    }


def make_inspection_sheet(images_f0, images_f1):
    scale = 6
    cell_w = 32 * scale + 24
    cell_h = 40 * scale + 36
    cols = len(images_f0)
    W = cols * cell_w + 24
    H = cell_h * 2 + 124

    sheet = Image.new("RGBA", (W, H), (26, 30, 40, 255))
    draw = ImageDraw.Draw(sheet)

    for i, (slug, label, im0) in enumerate(images_f0):
        ox = 12 + i * cell_w + 12
        oy = 28
        for cy in range(40):
            for cx in range(32):
                bg = (46, 52, 66, 255) if (cx + cy) % 2 == 0 else (56, 63, 79, 255)
                draw.rectangle([ox + cx*scale, oy + cy*scale, ox + (cx+1)*scale - 1, oy + (cy+1)*scale - 1], fill=bg)
        up = im0.resize((32 * scale, 40 * scale), Image.NEAREST)
        sheet.alpha_composite(up, (ox, oy))
        for cx in range(33):
            draw.line([(ox + cx*scale, oy), (ox + cx*scale, oy + 40*scale)], fill=(0, 0, 0, 35))
        for cy in range(41):
            draw.line([(ox, oy + cy*scale), (ox + 32*scale, oy + cy*scale)], fill=(0, 0, 0, 35))
        draw.text((ox, 8), label, fill=(240, 244, 255, 255))

    for i, (slug, label, im0) in enumerate(images_f0):
        ox = 12 + i * cell_w + 12
        oy = cell_h + 28
        draw.rectangle([ox, oy, ox + 32*scale, oy + 40*scale], fill=(104, 156, 98, 255))
        draw.ellipse([ox + 8*scale, oy + 29*scale, ox + 24*scale, oy + 33*scale], fill=(72, 112, 68, 255))
        up = im0.resize((32 * scale, 40 * scale), Image.NEAREST)
        sheet.alpha_composite(up, (ox, oy))
        draw.text((ox, oy - 18), f"{label} (clean 6x)", fill=(220, 235, 220, 255))

    oy_nat = cell_h * 2 + 20
    draw.text((24, oy_nat), "Native 1x grass | 2x night (F0) | 2x night (F1):", fill=(230, 235, 245, 255))
    for i, ((slug, label, im0), (_, _, im1)) in enumerate(zip(images_f0, images_f1)):
        ox = 24 + i * cell_w
        draw.rectangle([ox, oy_nat + 20, ox + 40, oy_nat + 68], fill=(104, 156, 98, 255))
        sheet.alpha_composite(im0, (ox + 4, oy_nat + 24))
        draw.rectangle([ox + 44, oy_nat + 16, ox + 112, oy_nat + 100], fill=(20, 28, 48, 255))
        sheet.alpha_composite(im0.resize((64, 80), Image.NEAREST), (ox + 46, oy_nat + 18))
        draw.rectangle([ox + 116, oy_nat + 16, ox + 184, oy_nat + 100], fill=(26, 36, 58, 255))
        sheet.alpha_composite(im1.resize((64, 80), Image.NEAREST), (ox + 118, oy_nat + 18))

    sheet.save(os.path.join(OUT_DIR, "inspection_sheet.png"))


def export_wynaut_line(audit_data, wob_baker_f0):
    """Export 6-frame frontal idle for Wynaut (#360) original & Baker skin + evolution inspection sheet."""
    proj_root = os.path.abspath(os.path.join(OUT_DIR, "..", ".."))
    orig_path = os.path.join(proj_root, "assets", "pokemon", "360", "Idle.png")
    orig_sheet = Image.open(orig_path).convert("RGBA")

    # Save 6 aligned 32x40 frames (dx=4, dy=5) of original Wynaut (#360)
    orig_frames_im = []
    orig_frames_grid = []
    cmap_orig = {
        (0,0,0,0): ".", (0,0,0,255): "K", (0,103,183,255): "b",
        (31,159,231,255): "B", (127,207,255,255): "L", (159,0,0,255): "r",
        (215,63,0,255): "R", (255,135,95,255): "H", (255,255,255,255): "W",
    }
    orig_strip = Image.new("RGBA", (32 * 6, 40), (0, 0, 0, 0))
    for f in range(6):
        fr = orig_sheet.crop((f * 24, 0, (f + 1) * 24, 40))
        aligned = Image.new("RGBA", (32, 40), (0, 0, 0, 0))
        aligned.paste(fr, (4, 5))
        aligned.save(os.path.join(SPRITE_DIR, f"wynaut_orig_f{f}.png"))
        orig_strip.paste(aligned, (f * 32, 0))
        orig_frames_im.append(aligned)
        g = []
        for y in range(40):
            row = []
            for x in range(32):
                p = aligned.getpixel((x, y))
                row.append(cmap_orig.get(p, "K"))
            g.append("".join(row))
        orig_frames_grid.append(g)
    orig_strip.save(os.path.join(SPRITE_DIR, "wynaut_orig_idle_strip.png"))

    # Build all 6 Baker Wynaut frames using exact #360 vertical bounce shifts
    baker_grids = [
        WYNAUT_BAKER_F0,
        WYNAUT_BAKER_F1,
        shift_grid_up(WYNAUT_BAKER_F1, 1),
        shift_grid_up(WYNAUT_BAKER_F0, 4),
        shift_grid_up(WYNAUT_BAKER_F5, 1),
        WYNAUT_BAKER_F5,
    ]
    baker_strip = Image.new("RGBA", (32 * 6, 40), (0, 0, 0, 0))
    baker_ims = []
    wynaut_reports = {}
    for f, (g, og) in enumerate(zip(baker_grids, orig_frames_grid)):
        im = grid_to_image(g)
        im.save(os.path.join(SPRITE_DIR, f"wynaut_confeiteira_f{f}.png"))
        baker_strip.paste(im, (f * 32, 0))
        baker_ims.append(im)

        rep = audit_grid(f"wynaut_confeiteira_f{f}", g, base_ref=None)
        # Filter 2x2 K blocks already present in original #360 frame
        orig_2x2 = set((x, y) for y in range(39) for x in range(31)
                       if og[y][x] == og[y][x+1] == og[y+1][x] == og[y+1][x+1] == "K")
        new_2x2 = [(x, y) for y in range(39) for x in range(31)
                   if g[y][x] == g[y][x+1] == g[y+1][x] == g[y+1][x+1] == "K" and (x, y) not in orig_2x2]
        rep["issues"] = [iss for iss in rep["issues"] if not iss.startswith("2x2 K blocks")]
        if new_2x2:
            rep["issues"].append(f"New 2x2 K blocks: {new_2x2}")
        # Verify 100% exact body/ears/feet silhouette match
        orig_body = [(x, y) for y in range(18, 32) for x in range(32) if og[y][x] != "."]
        skin_body = [(x, y) for y in range(18, 32) for x in range(32) if g[y][x] != "."]
        rep["body_exact"] = (orig_body == skin_body)
        if not rep["body_exact"]:
            rep["issues"].append("Body/ears/feet silhouette differs from #360!")
        wynaut_reports[f"f{f}"] = rep

    baker_strip.save(os.path.join(SPRITE_DIR, "wynaut_confeiteira_idle_strip.png"))
    audit_data["wynaut_confeiteira"] = {
        "label": "Wynaut (#360) Vovo Noel Confeiteira",
        **wynaut_reports,
    }
    audit_data["wynaut_orig"] = {
        "label": "Wynaut Original (#360)",
        "f0": audit_grid("wynaut_orig_f0", orig_frames_grid[0], base_ref=None),
    }

    # Build Evolution Line inspection sheet
    pairs = [
        ("Wynaut Orig F0", orig_frames_im[0]),
        ("Wynaut Confeiteira F0", baker_ims[0]),
        ("Wynaut Confeiteira F1", baker_ims[1]),
        ("Wynaut Confeiteira F3", baker_ims[3]),
        ("Wynaut Confeiteira F5", baker_ims[5]),
        ("Wobbuffet Confeiteira", wob_baker_f0),
    ]
    scale = 6
    cell_w = 32 * scale + 20
    cell_h = 40 * scale + 36
    W = len(pairs) * cell_w + 20
    H = cell_h * 2 + 124
    sheet = Image.new("RGBA", (W, H), (24, 28, 38, 255))
    draw = ImageDraw.Draw(sheet)
    for i, (label, im) in enumerate(pairs):
        ox = 10 + i * cell_w + 10
        oy = 26
        for cy in range(40):
            for cx in range(32):
                bg = (46, 52, 66, 255) if (cx + cy) % 2 == 0 else (56, 63, 79, 255)
                draw.rectangle([ox + cx*scale, oy + cy*scale, ox + (cx+1)*scale - 1, oy + (cy+1)*scale - 1], fill=bg)
        sheet.alpha_composite(im.resize((32*scale, 40*scale), Image.NEAREST), (ox, oy))
        for cx in range(33):
            draw.line([(ox + cx*scale, oy), (ox + cx*scale, oy + 40*scale)], fill=(0, 0, 0, 38))
        for cy in range(41):
            draw.line([(ox, oy + cy*scale), (ox + 32*scale, oy + cy*scale)], fill=(0, 0, 0, 38))
        draw.text((ox, 8), label, fill=(245, 248, 255, 255))

        oy2 = cell_h + 26
        draw.rectangle([ox, oy2, ox + 32*scale, oy2 + 40*scale], fill=(104, 156, 98, 255))
        draw.ellipse([ox + 8*scale, oy2 + 28*scale, ox + 24*scale, oy2 + 32*scale], fill=(72, 112, 68, 255))
        sheet.alpha_composite(im.resize((32*scale, 40*scale), Image.NEAREST), (ox, oy2))
        draw.text((ox, oy2 - 16), f"{label} (clean)", fill=(220, 240, 220, 255))

    oy3 = cell_h * 2 + 24
    draw.text((20, oy3 - 18), "Evolution Line (1x & 2x): Wynaut Orig -> Wynaut Confeiteira -> Wobbuffet Confeiteira -> Wobbuffet Orig", fill=(240, 244, 255, 255))
    lineup = [orig_frames_im[0], baker_ims[0], wob_baker_f0, grid_to_image(BASE_WOBBUFFET_F0)]
    for bg_idx, bg_col in enumerate([(104, 156, 98, 255), (20, 28, 48, 255), (228, 236, 248, 255)]):
        bx = 20 + bg_idx * 410
        draw.rectangle([bx, oy3, bx + 390, oy3 + 94], fill=bg_col)
        for j, im in enumerate(lineup):
            sheet.alpha_composite(im, (bx + 8 + j * 30, oy3 + 26))
        for j, im in enumerate(lineup):
            sheet.alpha_composite(im.resize((64, 80), Image.NEAREST), (bx + 140 + j * 60, oy3 + 7))

    sheet.save(os.path.join(OUT_DIR, "evolution_line_inspection.png"))


def main():
    images_f0 = []
    images_f1 = []
    audit_data = {}
    base_f0 = BASE_WOBBUFFET_F0
    base_f1 = shift_grid_up(BASE_WOBBUFFET_F0, 1)

    for slug, label, g0, g1 in SKINS:
        if g1 is None:
            g1 = base_f1

        rep0 = audit_grid(f"{slug}_f0", g0, base_ref=base_f0)
        rep1 = audit_grid(f"{slug}_f1", g1, base_ref=base_f1)
        audit_data[slug] = {"label": label, "f0": rep0, "f1": rep1}

        im0 = grid_to_image(g0)
        im1 = grid_to_image(g1)
        im0.save(os.path.join(SPRITE_DIR, f"{slug}_f0.png"))
        im1.save(os.path.join(SPRITE_DIR, f"{slug}_f1.png"))

        strip = Image.new("RGBA", (32 * 9, 40), (0, 0, 0, 0))
        for f in range(9):
            strip.paste(im0 if f % 2 == 0 else im1, (f * 32, 0))
        strip.save(os.path.join(SPRITE_DIR, f"{slug}_idle_strip.png"))

        images_f0.append((slug, label, im0))
        images_f1.append((slug, label, im1))

    make_inspection_sheet(images_f0, images_f1)
    wob_baker_f0 = [im for sl, _, im in images_f0 if sl == "idea2_confeiteira"][0]
    export_wynaut_line(audit_data, wob_baker_f0)

    with open(os.path.join(OUT_DIR, "audit_report.json"), "w") as f:
        json.dump(audit_data, f, indent=2)

    print("=== PIXEL ART AUDIT REPORT (100% POSE-FAITHFUL) ===")
    all_pass = True
    for slug, data in audit_data.items():
        if slug == "wynaut_orig":
            continue
        print(f"\n[{data['label']}] ({slug})")
        fkeys = [k for k in data.keys() if k.startswith("f")]
        for key in fkeys:
            r = data[key]
            status = "PASS" if not r["issues"] else "WARN"
            if r["issues"]:
                all_pass = False
            extra = f"body_exact={r['body_exact']}" if "body_exact" in r else f"4feet_exact={r['feet_exact']}"
            print(f"  {r['name']}: {status} | colors={r['colors']} | {extra} | bbox={r['bbox']} | px={r['pixel_count']}")
            for iss in r["issues"]:
                print(f"    ! {iss}")
    print("\nOVERALL:", "ALL PASS!" if all_pass else "HAS WARNINGS")


if __name__ == "__main__":
    main()
