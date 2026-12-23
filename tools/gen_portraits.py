#!/usr/bin/env python3
"""Generate stylized comic-book tactical RPG portraits (256x256 PNG) for all 17 units."""

import math
import os
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/home/antigravity/marvel_autobattler/assets/portraits"
S = 512  # Render at 2x (512x512) and LANCZOS-downsample to 256x256
OUT_SIZE = 256
INK = (14, 16, 24, 255)


def make_comic_bg(c_center, c_edge, accent, seed=0):
    """Create a vibrant comic-book radial gradient + halftone + speed lines background."""
    img = Image.new("RGBA", (S, S), c_edge + (255,))
    draw = ImageDraw.Draw(img)

    # Radial gradient via concentric ellipses
    steps = 36
    cx, cy = S // 2, int(S * 0.48)
    max_r = int(S * 0.78)
    for i in range(steps, -1, -1):
        t = i / steps
        r = int(max_r * t)
        col = tuple(int(c_center[k] * (1 - t) + c_edge[k] * t) for k in range(3)) + (255,)
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col)

    # Comic speed lines radiating from center
    line_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(line_layer)
    num_rays = 28
    for i in range(num_rays):
        ang = (2 * math.pi * i / num_rays) + (seed * 0.17)
        a1 = ang - 0.032
        a2 = ang + 0.032
        r_in = int(S * 0.28)
        r_out = int(S * 0.85)
        pts = [
            (cx + math.cos(a1) * r_in, cy + math.sin(a1) * r_in),
            (cx + math.cos(a1) * r_out, cy + math.sin(a1) * r_out),
            (cx + math.cos(a2) * r_out, cy + math.sin(a2) * r_out),
            (cx + math.cos(a2) * r_in, cy + math.sin(a2) * r_in),
        ]
        alpha = 42 if i % 2 == 0 else 22
        ld.polygon(pts, fill=accent + (alpha,))
    img = Image.alpha_composite(img, line_layer)

    # Comic halftone dots around edges
    dots = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dots)
    step = 18
    for y in range(9, S, step):
        for x in range(9, S, step):
            dist = math.hypot(x - cx, y - cy) / (S * 0.65)
            if dist > 0.42:
                rad = min(5.5, (dist - 0.42) * 8.5)
                if rad > 1.0:
                    dd.ellipse([x - rad, y - rad, x + rad, y + rad], fill=(10, 12, 20, 68))
    img = Image.alpha_composite(img, dots)
    return img


def add_glow_circle(img, cx, cy, r, color, alpha=140, blur=24):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(img, layer)


def add_glow_poly(img, pts, color, alpha=180, blur=14):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.polygon(pts, fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(img, layer)


def add_glow_line(img, pts, color, width=10, alpha=200, blur=10):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line(pts, fill=color + (alpha,), width=width, joint="curve")
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    return Image.alpha_composite(img, layer)


def finish_portrait(img, border_accent):
    """Apply subtle rim frame and downsample cleanly to 256x256."""
    d = ImageDraw.Draw(img)
    # Crisp comic inner frame
    d.rectangle([4, 4, S - 5, S - 5], outline=INK, width=10)
    d.rectangle([12, 12, S - 13, S - 13], outline=border_accent + (180,), width=4)
    return img.resize((OUT_SIZE, OUT_SIZE), Image.Resampling.LANCZOS)


def draw_shoulders(d, fill, collar_col=None, width_scale=1.0):
    w = int(215 * width_scale)
    d.polygon(
        [(256 - w, 512), (256 - int(w * 0.82), 388), (256 - 62, 355),
         (256 + 62, 355), (256 + int(w * 0.82), 388), (256 + w, 512)],
        fill=fill, outline=INK, width=8
    )
    if collar_col:
        d.polygon([(195, 360), (256, 425), (317, 360), (295, 348), (256, 395), (217, 348)],
                  fill=collar_col, outline=INK, width=6)


def draw_iron_man():
    img = make_comic_bg((175, 25, 32), (48, 8, 18), (255, 195, 50), seed=1)
    img = add_glow_circle(img, 256, 445, 70, (70, 235, 255), alpha=160, blur=26)
    d = ImageDraw.Draw(img)
    # Armor shoulders
    draw_shoulders(d, (185, 22, 32), (235, 180, 42), 1.05)
    # Gold shoulder highlights
    d.polygon([(85, 420), (155, 378), (170, 415), (105, 465)], fill=(235, 180, 42), outline=INK, width=6)
    d.polygon([(427, 420), (357, 378), (342, 415), (407, 465)], fill=(235, 180, 42), outline=INK, width=6)
    # Arc reactor
    d.ellipse([226, 428, 286, 488], fill=(180, 250, 255), outline=INK, width=6)
    d.ellipse([236, 438, 276, 478], fill=(240, 255, 255), outline=(60, 200, 255), width=4)
    # Neck
    d.rectangle([222, 330, 290, 388], fill=(130, 18, 26), outline=INK, width=6)
    # Crimson helmet base
    d.polygon([(156, 155), (190, 92), (322, 92), (356, 155), (346, 290), (292, 362), (220, 362), (166, 290)],
              fill=(198, 24, 34), outline=INK, width=9)
    # Gold faceplate
    d.polygon([(176, 150), (218, 128), (235, 158), (277, 158), (294, 128), (336, 150),
               (326, 275), (288, 344), (224, 344), (186, 275)],
              fill=(242, 190, 48), outline=INK, width=7)
    # Cheek & chin shading
    d.polygon([(186, 275), (224, 344), (224, 315), (198, 268)], fill=(200, 142, 22))
    d.polygon([(326, 275), (288, 344), (288, 315), (314, 268)], fill=(200, 142, 22))
    # Mouth slit
    d.line([(218, 306), (294, 306)], fill=INK, width=7)
    d.line([(204, 292), (218, 306)], fill=INK, width=6)
    d.line([(308, 292), (294, 306)], fill=INK, width=6)
    # Glowing cyan eyes
    eye_l = [(188, 212), (242, 224), (234, 240), (194, 232)]
    eye_r = [(324, 212), (270, 224), (278, 240), (318, 232)]
    img = add_glow_poly(img, eye_l, (80, 245, 255), alpha=230, blur=12)
    img = add_glow_poly(img, eye_r, (80, 245, 255), alpha=230, blur=12)
    d = ImageDraw.Draw(img)
    d.polygon(eye_l, fill=(225, 255, 255), outline=INK, width=5)
    d.polygon(eye_r, fill=(225, 255, 255), outline=INK, width=5)
    return finish_portrait(img, (245, 190, 50))


def draw_captain_america():
    img = make_comic_bg((28, 86, 195), (14, 26, 68), (220, 45, 55), seed=2)
    d = ImageDraw.Draw(img)
    # Iconic Vibranium Shield behind right shoulder
    scx, scy = 395, 360
    for rad, col in [(145, (205, 30, 40)), (112, (240, 244, 252)), (80, (205, 30, 40)), (48, (25, 72, 175))]:
        d.ellipse([scx - rad, scy - rad, scx + rad, scy + rad], fill=col, outline=INK, width=6)
    # White star on shield
    star_pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        rr = 36 if i % 2 == 0 else 15
        star_pts.append((scx + math.cos(ang) * rr, scy + math.sin(ang) * rr))
    d.polygon(star_pts, fill=(245, 248, 255), outline=INK, width=3)

    # Shoulders & tactical suit
    draw_shoulders(d, (26, 78, 178), (230, 236, 246), 1.0)
    # Brown tactical straps
    d.polygon([(140, 385), (172, 370), (200, 512), (165, 512)], fill=(120, 68, 36), outline=INK, width=6)
    d.polygon([(372, 385), (340, 370), (312, 512), (347, 512)], fill=(120, 68, 36), outline=INK, width=6)
    # Neck
    d.rectangle([222, 332, 290, 386], fill=(225, 174, 140), outline=INK, width=6)
    # Face lower jaw
    d.polygon([(176, 230), (336, 230), (326, 315), (284, 362), (228, 362), (186, 315)],
              fill=(238, 188, 154), outline=INK, width=7)
    # Blue helmet cowl
    d.polygon([(158, 180), (182, 102), (330, 102), (354, 180), (344, 290), (316, 290),
               (316, 245), (286, 255), (256, 240), (226, 255), (196, 245), (196, 290), (168, 290)],
              fill=(28, 86, 198), outline=INK, width=8)
    # Chin strap
    d.line([(186, 290), (228, 355), (284, 355), (326, 290)], fill=(110, 62, 34), width=10)
    # White wings on sides of helmet
    d.polygon([(164, 185), (118, 148), (132, 185), (116, 205), (162, 222)], fill=(242, 246, 255), outline=INK, width=5)
    d.polygon([(348, 185), (394, 148), (380, 185), (396, 205), (350, 222)], fill=(242, 246, 255), outline=INK, width=5)
    # White 'A' on forehead
    d.polygon([(256, 122), (232, 182), (246, 182), (256, 152), (266, 182), (280, 182)], fill=(248, 250, 255), outline=INK, width=4)
    d.rectangle([244, 162, 268, 172], fill=(248, 250, 255))
    # Determined eyes
    d.polygon([(194, 218), (240, 224), (236, 238), (198, 234)], fill=(250, 252, 255), outline=INK, width=4)
    d.polygon([(318, 218), (272, 224), (276, 238), (314, 234)], fill=(250, 252, 255), outline=INK, width=4)
    d.ellipse([212, 221, 226, 235], fill=(40, 110, 220))
    d.ellipse([286, 221, 300, 235], fill=(40, 110, 220))
    # Firm mouth
    d.line([(230, 316), (282, 316)], fill=INK, width=6)
    return finish_portrait(img, (75, 165, 255))


def draw_thor():
    img = make_comic_bg((26, 105, 205), (12, 24, 58), (130, 225, 255), seed=3)
    # Crackling lightning bolts in background
    bolts = [
        [(60, 40), (115, 130), (88, 155), (150, 255)],
        [(455, 50), (400, 145), (428, 170), (365, 265)],
    ]
    for b in bolts:
        img = add_glow_line(img, b, (110, 235, 255), width=14, alpha=220, blur=12)
    d = ImageDraw.Draw(img)
    for b in bolts:
        d.line(b, fill=(240, 252, 255), width=6)
    # Crimson cape & dark Asgardian armor
    d.polygon([(40, 512), (90, 345), (422, 345), (472, 512)], fill=(192, 26, 36), outline=INK, width=8)
    draw_shoulders(d, (46, 52, 66), (195, 205, 218), 0.92)
    # Silver chest discs
    d.ellipse([168, 412, 216, 460], fill=(208, 216, 228), outline=INK, width=6)
    d.ellipse([296, 412, 344, 460], fill=(208, 216, 228), outline=INK, width=6)
    # Flowing golden hair behind head
    d.polygon([(140, 185), (118, 345), (176, 375), (336, 375), (394, 345), (372, 185)],
              fill=(238, 192, 62), outline=INK, width=8)
    # Neck & heroic face
    d.rectangle([222, 330, 290, 386], fill=(234, 184, 148), outline=INK, width=6)
    d.polygon([(176, 175), (336, 175), (328, 305), (286, 358), (226, 358), (184, 305)],
              fill=(242, 194, 158), outline=INK, width=7)
    # Golden beard stubble / beard
    d.polygon([(188, 292), (226, 358), (286, 358), (324, 292), (305, 312), (256, 326), (207, 312)],
              fill=(212, 162, 46), outline=INK, width=5)
    # Silver winged helmet
    d.polygon([(164, 195), (186, 108), (326, 108), (348, 195), (316, 182), (256, 208), (196, 182)],
              fill=(196, 208, 224), outline=INK, width=8)
    # Large silver wings
    d.polygon([(172, 172), (82, 82), (108, 165), (96, 205), (168, 208)], fill=(230, 238, 248), outline=INK, width=7)
    d.polygon([(340, 172), (430, 82), (404, 165), (416, 205), (344, 208)], fill=(230, 238, 248), outline=INK, width=7)
    # Glowing lightning eyes
    eye_l = [(196, 224), (240, 232), (236, 244), (200, 238)]
    eye_r = [(316, 224), (272, 232), (276, 244), (312, 238)]
    img = add_glow_poly(img, eye_l, (85, 225, 255), alpha=240, blur=12)
    img = add_glow_poly(img, eye_r, (85, 225, 255), alpha=240, blur=12)
    d = ImageDraw.Draw(img)
    d.polygon(eye_l, fill=(235, 252, 255), outline=INK, width=4)
    d.polygon(eye_r, fill=(235, 252, 255), outline=INK, width=4)
    d.line([(230, 314), (282, 314)], fill=INK, width=6)
    return finish_portrait(img, (110, 225, 255))


def draw_hulk():
    img = make_comic_bg((54, 145, 48), (28, 18, 48), (140, 255, 90), seed=4)
    d = ImageDraw.Draw(img)
    # Massive hunched green shoulders/traps
    d.polygon([(20, 512), (48, 330), (155, 275), (357, 275), (464, 330), (492, 512)],
              fill=(72, 168, 62), outline=INK, width=10)
    # Muscular shading lines
    d.arc([85, 360, 250, 480], 180, 330, fill=(44, 118, 38), width=10)
    d.arc([262, 360, 427, 480], 210, 360, fill=(44, 118, 38), width=10)
    # Massive square head
    d.polygon([(148, 148), (186, 108), (326, 108), (364, 148), (360, 312), (312, 378), (200, 378), (152, 312)],
              fill=(86, 188, 72), outline=INK, width=9)
    # Wild messy dark hair
    d.polygon([(144, 178), (138, 115), (182, 86), (222, 104), (256, 78), (294, 102),
               (336, 86), (374, 120), (368, 178), (332, 152), (288, 166), (256, 148), (220, 166), (176, 150)],
              fill=(24, 34, 26), outline=INK, width=8)
    # Heavy furrowed brow
    d.polygon([(176, 200), (256, 224), (336, 200), (332, 222), (256, 242), (180, 222)], fill=(48, 124, 42), outline=INK, width=6)
    # Fierce gamma glowing eyes
    d.polygon([(188, 226), (240, 240), (234, 252), (192, 244)], fill=(215, 255, 130), outline=INK, width=5)
    d.polygon([(324, 226), (272, 240), (278, 252), (320, 244)], fill=(215, 255, 130), outline=INK, width=5)
    # Roaring mouth with clenched teeth
    d.polygon([(192, 294), (320, 294), (312, 354), (200, 354)], fill=(95, 18, 28), outline=INK, width=7)
    d.rectangle([204, 300, 308, 322], fill=(246, 246, 238), outline=INK, width=4)
    d.rectangle([208, 330, 304, 348], fill=(240, 240, 230), outline=INK, width=4)
    for tx in range(224, 295, 18):
        d.line([(tx, 300), (tx, 322)], fill=INK, width=3)
        d.line([(tx, 330), (tx, 348)], fill=INK, width=3)
    return finish_portrait(img, (115, 235, 95))


def draw_spider_man():
    img = make_comic_bg((212, 30, 44), (20, 38, 98), (75, 165, 255), seed=5)
    d = ImageDraw.Draw(img)
    # Blue & red athletic shoulders
    draw_shoulders(d, (26, 74, 178), None, 0.95)
    d.polygon([(165, 368), (256, 352), (347, 368), (325, 512), (187, 512)], fill=(214, 28, 42), outline=INK, width=7)
    # Neck
    d.rectangle([224, 332, 288, 386], fill=(214, 28, 42), outline=INK, width=6)
    # Iconic oval crimson head
    d.ellipse([162, 102, 350, 362], fill=(224, 30, 44), outline=INK, width=9)
    # Radial web lines from nose bridge (256, 238)
    wcx, wcy = 256, 238
    for ang_deg in range(0, 360, 30):
        ang = math.radians(ang_deg)
        ex = wcx + math.cos(ang) * 110
        ey = wcy + math.sin(ang) * 135
        d.line([(wcx, wcy), (ex, ey)], fill=INK, width=4)
    # Concentric web arcs
    for r_x, r_y in [(42, 54), (78, 98)]:
        d.ellipse([wcx - r_x, wcy - r_y, wcx + r_x, wcy + r_y], outline=INK, width=4)
    # Re-outline head cleanly
    d.ellipse([162, 102, 350, 362], outline=INK, width=10)
    # Large expressive white eye lenses with thick black frames
    l_outer = [(174, 198), (208, 182), (246, 228), (238, 258), (190, 254)]
    r_outer = [(338, 198), (304, 182), (266, 228), (274, 258), (322, 254)]
    d.polygon(l_outer, fill=INK, outline=INK, width=8)
    d.polygon(r_outer, fill=INK, outline=INK, width=8)
    l_inner = [(186, 204), (210, 194), (236, 230), (230, 248), (196, 244)]
    r_inner = [(326, 204), (302, 194), (276, 230), (282, 248), (316, 244)]
    d.polygon(l_inner, fill=(248, 250, 255))
    d.polygon(r_inner, fill=(248, 250, 255))
    return finish_portrait(img, (240, 60, 72))


def draw_doctor_strange():
    img = make_comic_bg((42, 30, 118), (14, 10, 42), (255, 165, 45), seed=6)
    # Glowing Eldritch mandala rune circle behind head
    img = add_glow_circle(img, 256, 220, 155, (255, 148, 30), alpha=120, blur=18)
    d = ImageDraw.Draw(img)
    d.ellipse([106, 70, 406, 370], outline=(255, 195, 70), width=6)
    d.ellipse([128, 92, 384, 348], outline=(255, 155, 40), width=4)
    # Square inside circle (mystic geometry)
    d.polygon([(256, 78), (398, 220), (256, 362), (114, 220)], outline=(255, 185, 65), width=4)
    # High crimson Cloak of Levitation collar
    d.polygon([(82, 512), (105, 240), (178, 295), (256, 355), (334, 295), (407, 240), (430, 512)],
              fill=(190, 24, 38), outline=INK, width=8)
    # Gold collar trim
    d.line([(105, 240), (178, 295), (256, 355), (334, 295), (407, 240)], fill=(242, 195, 60), width=10)
    # Blue tunic
    d.polygon([(165, 375), (256, 355), (347, 375), (335, 512), (177, 512)], fill=(30, 68, 142), outline=INK, width=7)
    # Eye of Agamotto
    d.ellipse([232, 396, 280, 444], fill=(242, 192, 52), outline=INK, width=5)
    d.ellipse([244, 408, 268, 432], fill=(80, 255, 145), outline=INK, width=3)
    # Neck & face
    d.rectangle([226, 326, 286, 378], fill=(232, 182, 148), outline=INK, width=6)
    d.polygon([(182, 162), (330, 162), (322, 295), (280, 350), (232, 350), (190, 295)],
              fill=(240, 192, 156), outline=INK, width=7)
    # Dark hair with iconic silver temples
    d.polygon([(170, 220), (174, 128), (225, 98), (287, 98), (338, 128), (342, 220),
               (324, 174), (256, 156), (188, 174)], fill=(28, 30, 40), outline=INK, width=7)
    d.polygon([(172, 182), (196, 178), (190, 225), (174, 222)], fill=(215, 222, 232))
    d.polygon([(340, 182), (316, 178), (322, 225), (338, 222)], fill=(215, 222, 232))
    # Sharp goatee & mustache
    d.polygon([(226, 298), (256, 290), (286, 298), (282, 310), (256, 304), (230, 310)], fill=(28, 30, 40))
    d.polygon([(232, 324), (280, 324), (266, 354), (246, 354)], fill=(28, 30, 40))
    # Mystic eyes
    d.polygon([(198, 222), (240, 228), (236, 240), (202, 236)], fill=(255, 250, 235), outline=INK, width=4)
    d.polygon([(314, 222), (272, 228), (276, 240), (310, 236)], fill=(255, 250, 235), outline=INK, width=4)
    d.ellipse([214, 225, 226, 237], fill=(255, 165, 45))
    d.ellipse([286, 225, 298, 237], fill=(255, 165, 45))
    return finish_portrait(img, (255, 175, 50))


def draw_scarlet_witch():
    img = make_comic_bg((168, 18, 62), (42, 6, 26), (255, 70, 130), seed=7)
    # Swirling chaos magic orbs
    img = add_glow_circle(img, 108, 340, 68, (255, 45, 95), alpha=180, blur=24)
    img = add_glow_circle(img, 404, 340, 68, (255, 45, 95), alpha=180, blur=24)
    d = ImageDraw.Draw(img)
    # Flowing auburn hair behind
    d.polygon([(122, 185), (96, 395), (175, 425), (337, 425), (416, 395), (390, 185), (340, 102), (172, 102)],
              fill=(128, 42, 34), outline=INK, width=8)
    # Crimson mystic attire
    draw_shoulders(d, (162, 18, 44), (225, 42, 74), 0.90)
    # Neck & face
    d.rectangle([232, 326, 280, 378], fill=(244, 200, 172), outline=INK, width=6)
    d.polygon([(186, 170), (326, 170), (316, 296), (274, 346), (238, 346), (196, 296)],
              fill=(248, 206, 180), outline=INK, width=7)
    # Iconic crimson W-shaped Scarlet Tiara
    d.polygon([(176, 194), (168, 118), (224, 164), (256, 112), (288, 164), (344, 118),
               (336, 194), (298, 186), (256, 206), (214, 186)],
              fill=(218, 22, 48), outline=INK, width=7)
    # Glowing scarlet eyes
    eye_l = [(200, 228), (240, 234), (236, 246), (204, 242)]
    eye_r = [(312, 228), (272, 234), (276, 246), (308, 242)]
    img = add_glow_poly(img, eye_l, (255, 35, 85), alpha=240, blur=10)
    img = add_glow_poly(img, eye_r, (255, 35, 85), alpha=240, blur=10)
    d = ImageDraw.Draw(img)
    d.polygon(eye_l, fill=(255, 195, 210), outline=INK, width=4)
    d.polygon(eye_r, fill=(255, 195, 210), outline=INK, width=4)
    d.line([(236, 306), (276, 306)], fill=(175, 35, 58), width=6)
    # Chaos hex rings
    d.ellipse([74, 306, 142, 374], outline=(255, 130, 165), width=5)
    d.ellipse([370, 306, 438, 374], outline=(255, 130, 165), width=5)
    return finish_portrait(img, (255, 70, 125))


def draw_wolverine():
    img = make_comic_bg((224, 166, 24), (58, 34, 10), (255, 228, 95), seed=8)
    d = ImageDraw.Draw(img)
    # Yellow & blue X-Men shoulders
    draw_shoulders(d, (242, 192, 32), (24, 78, 168), 1.04)
    # Neck
    d.rectangle([222, 330, 290, 386], fill=(228, 174, 136), outline=INK, width=6)
    # Yellow cowl head
    d.polygon([(170, 148), (204, 110), (308, 110), (342, 148), (336, 305), (290, 362), (222, 362), (176, 305)],
              fill=(246, 198, 36), outline=INK, width=8)
    # Exposed lower face
    d.polygon([(190, 255), (322, 255), (314, 315), (284, 358), (228, 358), (198, 315)],
              fill=(232, 178, 140), outline=INK, width=6)
    # Iconic sweeping black pointed cowl fins
    d.polygon([(178, 258), (112, 82), (220, 165), (248, 226), (202, 260)], fill=(20, 22, 30), outline=INK, width=7)
    d.polygon([(334, 258), (400, 82), (292, 165), (264, 226), (310, 260)], fill=(20, 22, 30), outline=INK, width=7)
    # Fierce white eyes inside black fins
    d.polygon([(188, 212), (238, 228), (232, 242), (194, 232)], fill=(250, 252, 255), outline=INK, width=4)
    d.polygon([(324, 212), (274, 228), (280, 242), (318, 232)], fill=(250, 252, 255), outline=INK, width=4)
    # Snarling mouth
    d.polygon([(214, 300), (298, 300), (292, 336), (220, 336)], fill=(115, 22, 30), outline=INK, width=6)
    d.rectangle([222, 305, 290, 326], fill=(248, 248, 242), outline=INK, width=4)
    # Three gleaming silver adamantium claws slashing across lower right
    for i in range(3):
        ox = i * 28
        claw = [(338 + ox, 512), (382 + ox, 340), (416 + ox, 275), (398 + ox, 355), (362 + ox, 512)]
        d.polygon(claw, fill=(224, 234, 248), outline=INK, width=6)
    return finish_portrait(img, (250, 205, 45))


def draw_black_panther():
    img = make_comic_bg((74, 32, 132), (14, 10, 26), (185, 110, 255), seed=9)
    img = add_glow_circle(img, 256, 256, 160, (165, 75, 255), alpha=105, blur=26)
    d = ImageDraw.Draw(img)
    # Sleek black vibranium shoulders
    draw_shoulders(d, (28, 30, 42), None, 0.98)
    # Silver claw necklace
    for i in range(-3, 4):
        cx = 256 + i * 26
        cy = 385 + abs(i) * 4
        d.polygon([(cx - 8, cy), (cx + 8, cy), (cx, cy + 32)], fill=(216, 224, 238), outline=INK, width=4)
    # Pointed panther ears
    d.polygon([(176, 172), (166, 94), (226, 138)], fill=(30, 32, 44), outline=INK, width=7)
    d.polygon([(336, 172), (346, 94), (286, 138)], fill=(30, 32, 44), outline=INK, width=7)
    # Sleek panther mask head
    d.polygon([(168, 168), (210, 122), (302, 122), (344, 168), (334, 295), (288, 358), (224, 358), (178, 295)],
              fill=(32, 34, 48), outline=INK, width=9)
    # Silver tribal accent lines
    d.line([(256, 128), (256, 222)], fill=(195, 206, 224), width=5)
    d.line([(186, 265), (226, 286), (256, 276), (286, 286), (326, 265)], fill=(185, 198, 218), width=5)
    # Kinetic purple glow lines
    img = add_glow_line(img, [(195, 165), (256, 196), (317, 165)], (190, 90, 255), width=8, alpha=210, blur=8)
    d = ImageDraw.Draw(img)
    d.line([(195, 165), (256, 196), (317, 165)], fill=(225, 165, 255), width=4)
    # Glowing white/violet panther eyes
    d.polygon([(192, 214), (242, 228), (236, 240), (196, 232)], fill=(242, 235, 255), outline=INK, width=4)
    d.polygon([(320, 214), (270, 228), (276, 240), (316, 232)], fill=(242, 235, 255), outline=INK, width=4)
    return finish_portrait(img, (185, 110, 255))


def draw_storm():
    img = make_comic_bg((52, 92, 168), (16, 20, 44), (210, 238, 255), seed=10)
    # Lightning forks
    for b in [[(75, 65), (125, 145), (98, 175), (145, 265)], [(437, 65), (387, 145), (414, 175), (367, 265)]]:
        img = add_glow_line(img, b, (175, 235, 255), width=12, alpha=220, blur=10)
    d = ImageDraw.Draw(img)
    # Dramatic flowing pure-white hair
    d.polygon([(112, 180), (88, 370), (168, 412), (344, 412), (424, 370), (400, 180), (348, 86), (164, 86)],
              fill=(242, 246, 254), outline=INK, width=8)
    # Black & gold cape/suit
    draw_shoulders(d, (26, 28, 38), (242, 196, 56), 0.92)
    # Neck & rich brown skin face
    d.rectangle([230, 326, 282, 378], fill=(128, 78, 52), outline=INK, width=6)
    d.polygon([(186, 168), (326, 168), (316, 296), (276, 348), (236, 348), (196, 296)],
              fill=(138, 86, 58), outline=INK, width=7)
    # Gold tiara with ruby/lightning gem
    d.polygon([(192, 174), (256, 148), (320, 174), (256, 186)], fill=(242, 196, 54), outline=INK, width=5)
    d.ellipse([246, 158, 266, 178], fill=(220, 45, 65), outline=INK, width=3)
    # Glowing pure-white storm eyes
    eye_l = [(200, 224), (242, 232), (238, 244), (204, 238)]
    eye_r = [(312, 224), (270, 232), (274, 244), (308, 238)]
    img = add_glow_poly(img, eye_l, (200, 242, 255), alpha=240, blur=10)
    img = add_glow_poly(img, eye_r, (200, 242, 255), alpha=240, blur=10)
    d = ImageDraw.Draw(img)
    d.polygon(eye_l, fill=(255, 255, 255), outline=INK, width=4)
    d.polygon(eye_r, fill=(255, 255, 255), outline=INK, width=4)
    d.line([(236, 306), (276, 306)], fill=(92, 42, 34), width=6)
    return finish_portrait(img, (215, 240, 255))


def draw_thanos():
    img = make_comic_bg((118, 42, 158), (26, 10, 46), (255, 205, 55), seed=11)
    # Infinity Stone cosmic sparks around periphery
    stone_cols = [(185, 65, 255), (55, 165, 255), (255, 55, 65), (255, 165, 35), (65, 235, 95), (255, 235, 55)]
    stone_pos = [(78, 120), (434, 120), (64, 265), (448, 265), (96, 395), (416, 395)]
    for (sx, sy), col in zip(stone_pos, stone_cols):
        img = add_glow_circle(img, sx, sy, 26, col, alpha=210, blur=14)
    d = ImageDraw.Draw(img)
    for (sx, sy), col in zip(stone_pos, stone_cols):
        d.ellipse([sx - 10, sy - 10, sx + 10, sy + 10], fill=col, outline=(255, 255, 255), width=3)
    # Massive gold & navy cosmic warlord shoulders
    draw_shoulders(d, (28, 38, 88), (235, 186, 46), 1.12)
    d.polygon([(62, 415), (145, 355), (175, 425), (95, 485)], fill=(235, 186, 46), outline=INK, width=7)
    d.polygon([(450, 415), (367, 355), (337, 425), (417, 485)], fill=(235, 186, 46), outline=INK, width=7)
    # Broad purple Titan head
    d.polygon([(156, 162), (356, 162), (348, 315), (304, 376), (208, 376), (164, 315)],
              fill=(146, 92, 168), outline=INK, width=9)
    # Iconic ridged chin lines
    for cx in [226, 241, 256, 271, 286]:
        d.line([(cx, 328), (cx, 370)], fill=(96, 52, 118), width=5)
    # Ornate golden war helmet
    d.polygon([(148, 204), (166, 98), (346, 98), (364, 204), (330, 184), (256, 214), (182, 184)],
              fill=(240, 190, 48), outline=INK, width=8)
    d.rectangle([244, 98, 268, 212], fill=(252, 218, 92), outline=INK, width=5)
    # Glowing amber/gold eyes
    d.polygon([(192, 224), (242, 236), (236, 248), (196, 240)], fill=(255, 220, 75), outline=INK, width=4)
    d.polygon([(320, 224), (270, 236), (276, 248), (316, 240)], fill=(255, 220, 75), outline=INK, width=4)
    # Grim confident smirk
    d.line([(216, 306), (296, 300)], fill=INK, width=7)
    return finish_portrait(img, (245, 195, 55))


def draw_loki():
    img = make_comic_bg((22, 138, 68), (8, 32, 22), (110, 255, 150), seed=12)
    img = add_glow_circle(img, 256, 250, 140, (60, 245, 120), alpha=95, blur=24)
    d = ImageDraw.Draw(img)
    # Emerald & gold Asgardian armor
    draw_shoulders(d, (20, 108, 52), (235, 188, 48), 0.94)
    # Dark hair behind
    d.polygon([(156, 190), (144, 340), (192, 360), (320, 360), (368, 340), (356, 190)],
              fill=(22, 26, 30), outline=INK, width=7)
    # Neck & sharp pale face
    d.rectangle([230, 326, 282, 378], fill=(238, 212, 192), outline=INK, width=6)
    d.polygon([(186, 178), (326, 178), (314, 298), (272, 352), (240, 352), (198, 298)],
              fill=(244, 218, 198), outline=INK, width=7)
    # Golden horned crown helmet
    d.polygon([(176, 210), (186, 146), (326, 146), (336, 210), (308, 196), (256, 216), (204, 196)],
              fill=(238, 190, 48), outline=INK, width=7)
    # Tall sweeping curved golden horns
    d.polygon([(194, 160), (132, 86), (112, 38), (156, 74), (218, 152)], fill=(246, 202, 60), outline=INK, width=7)
    d.polygon([(318, 160), (380, 86), (400, 38), (356, 74), (294, 152)], fill=(246, 202, 60), outline=INK, width=7)
    # Glowing emerald eyes
    d.polygon([(200, 232), (242, 240), (236, 250), (204, 244)], fill=(125, 255, 155), outline=INK, width=4)
    d.polygon([(312, 232), (270, 240), (276, 250), (308, 244)], fill=(125, 255, 155), outline=INK, width=4)
    # Mischievous smirk
    d.line([(230, 310), (264, 314), (288, 300)], fill=INK, width=6)
    return finish_portrait(img, (85, 235, 125))


def draw_magneto():
    img = make_comic_bg((158, 22, 68), (42, 10, 48), (235, 95, 220), seed=13)
    # Swirling magnetic force rings
    img = add_glow_circle(img, 256, 240, 165, (235, 80, 215), alpha=100, blur=20)
    d = ImageDraw.Draw(img)
    d.ellipse([78, 80, 434, 410], outline=(245, 130, 235), width=5)
    # Purple cape & crimson armor
    d.polygon([(48, 512), (96, 350), (416, 350), (464, 512)], fill=(118, 34, 128), outline=INK, width=8)
    draw_shoulders(d, (176, 24, 52), (146, 44, 156), 0.94)
    # Neck & face
    d.rectangle([226, 326, 286, 378], fill=(230, 186, 158), outline=INK, width=6)
    d.polygon([(186, 205), (326, 205), (316, 310), (280, 358), (232, 358), (196, 310)],
              fill=(238, 194, 166), outline=INK, width=7)
    # Iconic crimson & violet Magneto helmet with cheek guards
    d.polygon([(156, 196), (178, 104), (334, 104), (356, 196), (344, 328), (308, 336),
               (312, 245), (278, 216), (256, 236), (234, 216), (200, 245), (204, 336), (168, 328)],
              fill=(186, 24, 52), outline=INK, width=9)
    # Violet helmet trim
    d.polygon([(178, 192), (234, 216), (256, 236), (278, 216), (334, 192), (330, 170), (256, 208), (182, 170)],
              fill=(136, 42, 152), outline=INK, width=5)
    # Intense glowing white eyes
    d.polygon([(202, 232), (242, 242), (236, 254), (206, 246)], fill=(255, 245, 255), outline=INK, width=4)
    d.polygon([(310, 232), (270, 242), (276, 254), (306, 246)], fill=(255, 245, 255), outline=INK, width=4)
    d.line([(230, 316), (282, 316)], fill=INK, width=6)
    return finish_portrait(img, (235, 95, 215))


def draw_doctor_doom():
    img = make_comic_bg((26, 118, 66), (10, 26, 20), (110, 255, 130), seed=14)
    img = add_glow_circle(img, 256, 240, 155, (70, 235, 110), alpha=105, blur=24)
    d = ImageDraw.Draw(img)
    # Dark emerald hooded cloak & metallic armor
    d.polygon([(52, 512), (98, 340), (414, 340), (460, 512)], fill=(22, 98, 52), outline=INK, width=9)
    draw_shoulders(d, (132, 144, 156), (22, 98, 52), 0.92)
    # Gold cloak clasps
    d.ellipse([156, 382, 198, 424], fill=(235, 188, 48), outline=INK, width=6)
    d.ellipse([314, 382, 356, 424], fill=(235, 188, 48), outline=INK, width=6)
    # Deep emerald hood framing the iron mask
    d.polygon([(126, 355), (128, 168), (186, 84), (326, 84), (384, 168), (386, 355),
               (336, 376), (176, 376)], fill=(22, 108, 56), outline=INK, width=9)
    # Dark inner shadow of hood
    d.polygon([(156, 340), (156, 178), (202, 118), (310, 118), (356, 178), (356, 340)], fill=(12, 22, 18))
    # Grim riveted silver iron mask
    d.polygon([(176, 175), (212, 138), (300, 138), (336, 175), (328, 298), (288, 356), (224, 356), (184, 298)],
              fill=(186, 196, 208), outline=INK, width=8)
    # Metallic nose bridge & brow ridge
    d.line([(256, 145), (256, 275)], fill=(116, 126, 138), width=6)
    # Mouth grille vents
    d.rectangle([214, 292, 298, 334], fill=(42, 48, 56), outline=INK, width=5)
    for vx in range(228, 290, 14):
        d.line([(vx, 292), (vx, 334)], fill=(186, 196, 208), width=4)
    # Rivets along mask edges
    for rx, ry in [(194, 184), (318, 184), (196, 274), (316, 274)]:
        d.ellipse([rx - 5, ry - 5, rx + 5, ry + 5], fill=(95, 105, 118), outline=INK, width=2)
    # Fierce glowing eyes behind narrow slits
    d.polygon([(194, 214), (244, 224), (238, 238), (198, 232)], fill=(16, 20, 24), outline=INK, width=4)
    d.polygon([(318, 214), (268, 224), (274, 238), (314, 232)], fill=(16, 20, 24), outline=INK, width=4)
    d.ellipse([212, 220, 228, 232], fill=(135, 255, 145))
    d.ellipse([284, 220, 300, 232], fill=(135, 255, 145))
    return finish_portrait(img, (95, 235, 125))


def draw_ultron():
    img = make_comic_bg((156, 24, 34), (24, 14, 22), (255, 75, 75), seed=15)
    img = add_glow_circle(img, 256, 245, 150, (255, 45, 55), alpha=120, blur=24)
    d = ImageDraw.Draw(img)
    # Chrome titanium robotic shoulders
    draw_shoulders(d, (148, 158, 174), (72, 78, 90), 1.05)
    # Glowing red chest core
    d.polygon([(226, 415), (286, 415), (272, 468), (240, 468)], fill=(255, 65, 65), outline=INK, width=5)
    # Robotic neck cables
    d.rectangle([226, 330, 286, 388], fill=(64, 70, 82), outline=INK, width=6)
    # Side antenna fins
    d.polygon([(156, 225), (104, 178), (118, 248), (160, 265)], fill=(176, 186, 202), outline=INK, width=7)
    d.polygon([(356, 225), (408, 178), (394, 248), (352, 265)], fill=(176, 186, 202), outline=INK, width=7)
    # Angular chrome skull
    d.polygon([(164, 152), (206, 98), (306, 98), (348, 152), (340, 286), (296, 358), (216, 358), (172, 286)],
              fill=(194, 204, 220), outline=INK, width=9)
    # Dark chrome faceplate recess
    d.polygon([(188, 188), (324, 188), (314, 326), (282, 348), (230, 348), (198, 326)],
              fill=(132, 142, 158), outline=INK, width=6)
    # Glowing jagged crimson eyes & energy mouth
    eye_l = [(186, 208), (244, 228), (236, 246), (194, 232)]
    eye_r = [(326, 208), (268, 228), (276, 246), (318, 232)]
    mouth = [(202, 284), (230, 298), (256, 286), (282, 298), (310, 284),
             (298, 328), (256, 318), (214, 328)]
    for poly in [eye_l, eye_r, mouth]:
        img = add_glow_poly(img, poly, (255, 35, 45), alpha=230, blur=12)
    d = ImageDraw.Draw(img)
    d.polygon(eye_l, fill=(255, 195, 195), outline=INK, width=5)
    d.polygon(eye_r, fill=(255, 195, 195), outline=INK, width=5)
    d.polygon(mouth, fill=(255, 95, 95), outline=INK, width=5)
    return finish_portrait(img, (255, 75, 80))


def draw_venom():
    img = make_comic_bg((42, 46, 78), (10, 10, 18), (145, 165, 225), seed=16)
    d = ImageDraw.Draw(img)
    # Writhing black symbiote tendrils behind
    for pts in [[(65, 110), (140, 210), (120, 310)], [(447, 110), (372, 210), (392, 310)]]:
        d.line(pts, fill=(18, 20, 30), width=22, joint="curve")
    # Massive glossy black symbiote shoulders
    draw_shoulders(d, (20, 22, 32), None, 1.10)
    # White spider chest emblem peek
    d.polygon([(216, 425), (256, 400), (296, 425), (276, 488), (236, 488)], fill=(242, 246, 255), outline=INK, width=4)
    # Monstrous black symbiote head
    d.ellipse([146, 104, 366, 376], fill=(22, 24, 36), outline=INK, width=10)
    # Specular glossy blue-grey highlight on crown
    d.arc([172, 122, 340, 250], 200, 340, fill=(76, 92, 132), width=10)
    # Huge jagged white wrapping eyes
    d.polygon([(164, 218), (184, 154), (242, 216), (226, 246), (178, 244)], fill=(248, 250, 255), outline=INK, width=6)
    d.polygon([(348, 218), (328, 154), (270, 216), (286, 246), (334, 244)], fill=(248, 250, 255), outline=INK, width=6)
    # Wide toothy crimson grin with jagged fangs
    d.polygon([(166, 266), (218, 294), (256, 286), (294, 294), (346, 266),
               (326, 350), (256, 368), (186, 350)], fill=(176, 24, 48), outline=INK, width=7)
    # Upper jagged fangs
    upper_fangs = [(178, 274), (194, 316), (210, 288), (226, 326), (242, 290),
                   (256, 330), (270, 290), (286, 326), (302, 288), (318, 316), (334, 274)]
    d.polygon(upper_fangs, fill=(248, 248, 240), outline=INK, width=4)
    # Lower jagged fangs
    lower_fangs = [(194, 346), (210, 316), (226, 352), (242, 320), (256, 358),
                   (270, 320), (286, 352), (302, 316), (318, 346)]
    d.polygon(lower_fangs, fill=(248, 248, 240), outline=INK, width=4)
    return finish_portrait(img, (175, 190, 235))


def draw_minion_drone():
    img = make_comic_bg((42, 68, 96), (14, 18, 30), (255, 85, 85), seed=17)
    img = add_glow_circle(img, 256, 248, 130, (255, 55, 65), alpha=125, blur=24)
    d = ImageDraw.Draw(img)
    # Holographic cyan targeting ring
    d.ellipse([96, 88, 416, 408], outline=(70, 220, 255), width=4)
    # Armored side thruster wings
    d.polygon([(72, 210), (156, 178), (156, 318), (72, 286)], fill=(96, 108, 126), outline=INK, width=8)
    d.polygon([(440, 210), (356, 178), (356, 318), (440, 286)], fill=(96, 108, 126), outline=INK, width=8)
    # Thruster glow vents
    d.rectangle([88, 228, 118, 268], fill=(75, 225, 255), outline=INK, width=4)
    d.rectangle([394, 228, 424, 268], fill=(75, 225, 255), outline=INK, width=4)
    # Central spherical armored chassis
    d.ellipse([142, 134, 370, 362], fill=(142, 156, 176), outline=INK, width=9)
    d.arc([158, 150, 354, 346], 200, 340, fill=(215, 226, 240), width=10)
    # Dark optic visor housing
    d.ellipse([186, 178, 326, 318], fill=(26, 30, 42), outline=INK, width=8)
    # Glowing crimson scanner optic lens
    img = add_glow_circle(img, 256, 248, 52, (255, 40, 50), alpha=230, blur=14)
    d = ImageDraw.Draw(img)
    d.ellipse([212, 204, 300, 292], fill=(245, 38, 52), outline=INK, width=5)
    d.ellipse([232, 224, 280, 272], fill=(255, 195, 195))
    d.ellipse([240, 232, 254, 246], fill=(255, 255, 255))
    return finish_portrait(img, (255, 85, 95))


GENERATORS = {
    "iron_man": draw_iron_man,
    "captain_america": draw_captain_america,
    "thor": draw_thor,
    "hulk": draw_hulk,
    "spider_man": draw_spider_man,
    "doctor_strange": draw_doctor_strange,
    "scarlet_witch": draw_scarlet_witch,
    "wolverine": draw_wolverine,
    "black_panther": draw_black_panther,
    "storm": draw_storm,
    "thanos": draw_thanos,
    "loki": draw_loki,
    "magneto": draw_magneto,
    "doctor_doom": draw_doctor_doom,
    "ultron": draw_ultron,
    "venom": draw_venom,
    "minion_drone": draw_minion_drone,
}


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for unit_id, fn in GENERATORS.items():
        out_path = os.path.join(OUT_DIR, f"{unit_id}.png")
        img = fn()
        img.save(out_path, "PNG", optimize=True)
        print(f"Generated {out_path} ({img.size[0]}x{img.size[1]})")
    print(f"Total portraits generated: {len(GENERATORS)}")


if __name__ == "__main__":
    main()
