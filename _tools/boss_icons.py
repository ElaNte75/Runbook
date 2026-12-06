"""Round boss marks for the dungeon map - design candidates (local tool, not shipped).
Drawn at 4x and scaled down; colours taken from Blizzard's parchment maps (ochre, sepia, old gold).
Usage: python _tools/boss_icons.py <out_dir>"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024          # drawing size (scaled to 256 at the end)
C = S / 2

def grid():
    y, x = np.mgrid[0:S, 0:S].astype(float)
    return x - C, y - C

X, Y = grid()
R = np.hypot(X, Y)

def lerp(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.array(a, float) * (1 - t) + np.array(b, float) * t

def disc(r0, r1=None):
    # soft-edged disc (r1: ring between r0 and r1)
    inner = np.clip(r0 - R + 1, 0, 1) if r1 is None else np.clip(r1 - R + 1, 0, 1) * np.clip(R - r0 + 1, 0, 1)
    return inner

def metal(base, light, dark, r_in, r_out, angle=-0.8):
    # bevelled ring: light from top-left, darker bottom-right, plus a fine highlight band
    a = np.arctan2(Y, X)
    t = 0.5 + 0.5 * np.cos(a - (np.pi + angle))  # 1 = facing the light
    mid = (r_in + r_out) / 2
    bevel = 1 - np.abs(R - mid) / ((r_out - r_in) / 2)  # 1 in the middle of the ring
    col = lerp(dark, light, t * 0.85 + bevel * 0.25)
    col = lerp(col, base, 0.35)
    shine = np.clip((bevel - 0.75) * 4, 0, 1) * t
    return lerp(col, (255, 244, 200), shine * 0.55)

def compose(layers):
    img = np.zeros((S, S, 4))
    for col, alpha in layers:
        a = alpha[..., None]
        img[..., :3] = img[..., :3] * (1 - a) + col * a
        img[..., 3] = img[..., 3] * (1 - alpha) + alpha
    return img

def skull_mask(scale=1.0, dy=0.0):
    # a skull drawn as shapes, white on black
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m)
    k = scale * S / 1024; oy = C + dy * k
    def box(x0, y0, x1, y1): return (C + x0 * k, oy + y0 * k, C + x1 * k, oy + y1 * k)
    d.ellipse(box(-190, -230, 190, 120), fill=255)                 # cranium
    d.rounded_rectangle(box(-120, 40, 120, 210), 50 * k, fill=255)  # jaw
    d.ellipse(box(-210, -40, -140, 60), fill=255)                  # cheek bones
    d.ellipse(box(140, -40, 210, 60), fill=255)
    holes = Image.new("L", (S, S), 0); h = ImageDraw.Draw(holes)
    h.ellipse(box(-140, -70, -40, 40), fill=255)                   # eyes
    h.ellipse(box(40, -70, 140, 40), fill=255)
    h.polygon([(C, oy + 55 * k), (C - 35 * k, oy + 120 * k), (C + 35 * k, oy + 120 * k)], fill=255)  # nose
    for i in range(-2, 3):                                         # teeth gaps
        x = C + i * 42 * k
        h.rectangle((x - 5 * k, oy + 150 * k, x + 5 * k, oy + 210 * k), fill=255)
    h.rectangle((C - 120 * k, oy + 145 * k, C + 120 * k, oy + 155 * k), fill=255)
    a = np.array(m).astype(float) / 255; b = np.array(holes.filter(ImageFilter.GaussianBlur(3 * k))).astype(float) / 255
    return np.clip(np.array(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2 * k))) / 255 - b, 0, 1), b * a

def swords_mask():
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m)
    for sgn in (-1, 1):
        x0, y0, x1, y1 = C - sgn * 250, C + 250, C + sgn * 215, C - 215   # pommel end -> tip
        dx, dy = x1 - x0, y1 - y0; L = (dx * dx + dy * dy) ** 0.5; ux, uy = dx / L, dy / L; px, py = -uy, ux
        g = 0.26  # guard along the sword
        gx, gy = x0 + dx * g, y0 + dy * g
        w0 = 30  # blade half width at the guard, tapering to the tip
        d.polygon([(gx + px * w0, gy + py * w0), (x1 - ux * 60 + px * 18, y1 - uy * 60 + py * 18), (x1, y1),
                   (x1 - ux * 60 - px * 18, y1 - uy * 60 - py * 18), (gx - px * w0, gy - py * w0)], fill=255)
        d.line((gx + px * 95, gy + py * 95, gx - px * 95, gy - py * 95), fill=255, width=34)   # cross guard
        d.line((x0 + ux * 30, y0 + uy * 30, gx, gy), fill=255, width=30)                          # grip
        d.ellipse((x0 - 34, y0 - 34, x0 + 34, y0 + 34), fill=255)                                 # pommel
    return np.array(m.filter(ImageFilter.GaussianBlur(2))).astype(float) / 255

def fuller_mask():
    # the groove down each blade (a light line), drawn over the swords
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m)
    for sgn in (-1, 1):
        x0, y0, x1, y1 = C - sgn * 250, C + 250, C + sgn * 215, C - 215
        dx, dy = x1 - x0, y1 - y0
        d.line((x0 + dx * 0.32, y0 + dy * 0.32, x0 + dx * 0.86, y0 + dy * 0.86), fill=255, width=9)
    return np.array(m.filter(ImageFilter.GaussianBlur(2))).astype(float) / 255

def skull2_mask(scale=1.0, dx=0.0, dy=0.0):
    # a drawn skull (shaped silhouette, angled eye sockets, heart-shaped nose, teeth): (bone, holes)
    k = scale; ox, oy = C + dx, C + dy
    half = [(0, -230), (80, -222), (140, -195), (180, -150), (200, -90), (198, -30), (186, 18), (165, 52),
            (152, 88), (122, 110), (116, 150), (98, 178), (62, 196), (0, 202)]
    pts = [(ox + x * k, oy + y * k) for x, y in half] + [(ox - x * k, oy + y * k) for x, y in reversed(half)]
    m = Image.new("L", (S, S), 0); ImageDraw.Draw(m).polygon(pts, fill=255)
    h = Image.new("L", (S, S), 0); d = ImageDraw.Draw(h)
    for sg in (1, -1):
        eye = [(35, -42), (95, -62), (140, -52), (155, -12), (130, 38), (70, 46), (34, 14)]
        d.polygon([(ox + sg * x * k, oy + y * k) for x, y in eye], fill=255)
    nose = [(0, 62), (-30, 100), (-16, 116), (0, 104), (16, 116), (30, 100)]
    d.polygon([(ox + x * k, oy + y * k) for x, y in nose], fill=255)
    for i in range(-2, 3):
        x = ox + i * 30 * k
        d.rectangle((x - 4 * k, oy + 140 * k, x + 4 * k, oy + 192 * k), fill=255)
    d.rectangle((ox - 100 * k, oy + 150 * k, ox + 100 * k, oy + 157 * k), fill=255)
    bone = np.array(m.filter(ImageFilter.GaussianBlur(2))).astype(float) / 255
    holes = np.array(h.filter(ImageFilter.GaussianBlur(3 * k))).astype(float) / 255
    return bone, holes * bone

def shield_mask():
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m)
    # heater shield: flat top, round sides to a point
    pts = []
    for t in np.linspace(0, 1, 40):  # right side: straight, then curving in to the point
        pts.append((C + 175 * (1 - t ** 2.2), C - 40 + 290 * t))
    pts = [(C - 175, C - 215), (C + 175, C - 215)] + pts + [(2 * C - x, y) for x, y in reversed(pts)]
    d.polygon(pts, fill=255)
    return np.array(m.filter(ImageFilter.GaussianBlur(2))).astype(float) / 255

def crown_mask():
    m = Image.new("L", (S, S), 0); d = ImageDraw.Draw(m)
    y0, y1 = C - 330, C - 200
    d.polygon([(C - 120, y1), (C - 130, y0 + 20), (C - 65, y0 + 75), (C, y0 - 10), (C + 65, y0 + 75), (C + 130, y0 + 20), (C + 120, y1)], fill=255)
    for x, y in ((C - 130, y0 + 20), (C, y0 - 10), (C + 130, y0 + 20)):
        d.ellipse((x - 20, y - 20, x + 20, y + 20), fill=255)
    return np.array(m.filter(ImageFilter.GaussianBlur(2))).astype(float) / 255

def outline(mask, r):
    # mask widened by r px (to cut a thin gap of the background round a shape)
    return np.array(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1))).astype(float) / 255

def shade(mask, top, bottom, edge):
    # a raised shape: gradient top->bottom, darker rim, soft drop shadow below it
    col = lerp(top, bottom, (Y + C) / S)
    inner = np.array(Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9))).astype(float) / 255
    col = lerp(edge, col, inner)
    hi = np.clip(1 - np.hypot(X + 70, Y + 150) / 260, 0, 1) ** 1.5 * 0.45  # light on the crown, top left
    return lerp(col, (255, 252, 240), hi * inner)

def drop_shadow(mask, off=10, blur=12, strength=0.6):
    m = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
    a = np.roll(np.roll(np.array(m).astype(float) / 255, off, 0), off // 2, 1)
    return a * strength

def vignette(inner_col, outer_col, r):
    return lerp(inner_col, outer_col, (R / r) ** 1.6)

def grain(col, amount=10, seed=1):
    rng = np.random.default_rng(seed)
    n = Image.fromarray((rng.random((S // 8, S // 8)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
    n = (np.array(n).astype(float) / 255 - 0.5) * amount
    return np.clip(col + n[..., None], 0, 255)

def icon(variant):
    out_r, ring_in = 470, 395
    layers = [((0, 0, 0), np.clip((out_r + 22 - R) / 30, 0, 1) * 0.55)]  # outer soft shadow
    layers.append(((24, 12, 4), disc(out_r + 7)))  # dark rim round the ring
    if variant == 1:   # old gold ring, sepia-leather centre, bone skull (the classic look)
        face = grain(vignette((122, 74, 34), (52, 28, 12), ring_in), 14)
        ring = metal((196, 150, 62), (255, 226, 140), (92, 58, 18), ring_in, out_r)
        sk, holes = skull_mask(0.98, 12)
        skc = shade(sk, (246, 232, 196), (196, 170, 120), (110, 82, 48))
        layers += [(ring, disc(out_r)), (face, disc(ring_in)),
                   ((0, 0, 0), drop_shadow(sk) * disc(ring_in)), (skc, sk), ((40, 18, 6), holes * 0.9)]
    elif variant == 2:  # bronze ring, parchment centre, ink skull (as if painted on the map)
        face = grain(vignette((240, 218, 164), (184, 146, 84), ring_in), 16, 2)
        ring = metal((206, 160, 66), (255, 230, 145), (96, 60, 18), ring_in, out_r)
        sk, holes = skull_mask(0.98, 12)
        skc = shade(sk, (74, 34, 14), (34, 14, 4), (16, 6, 2))
        layers += [(ring, disc(out_r)), (face, disc(ring_in)), ((60, 30, 10), drop_shadow(sk, 6, 8, 0.45) * disc(ring_in)),
                   (skc, sk), ((226, 70, 30), holes * 0.95)]
    elif variant == 3:  # dark iron ring with gold line, ember-red centre (Ragefire / lava tones), bone skull
        face = grain(vignette((170, 54, 22), (60, 12, 6), ring_in), 14, 3)
        ring = metal((70, 62, 54), (160, 148, 130), (22, 18, 14), ring_in, out_r)
        gold = metal((210, 160, 60), (255, 230, 150), (110, 70, 20), ring_in - 4, ring_in + 18)
        sk, holes = skull_mask(0.98, 12)
        skc = shade(sk, (250, 236, 200), (206, 178, 126), (120, 80, 44))
        layers += [(ring, disc(out_r)), (gold, disc(ring_in - 4, ring_in + 18)), (face, disc(ring_in - 4)),
                   ((0, 0, 0), drop_shadow(sk) * disc(ring_in)), (skc, sk), ((50, 6, 2), holes * 0.92)]
    elif variant >= 5:  # gold ring, deep crimson centre, steel swords (colour: they must stand out on the parchment)
        face = grain(vignette((128, 36, 22), (44, 10, 6), ring_in), 14, 5)
        ring = metal((206, 160, 66), (255, 230, 145), (96, 60, 18), ring_in, out_r)
        layers += [(ring, disc(out_r)), (face, disc(ring_in))]
        sw = swords_mask()
        steel = shade(sw, (248, 248, 252), (150, 158, 172), (40, 42, 52))
        groove = ((96, 104, 122), fuller_mask() * 0.85)
        def bone_skull(scale, dy):
            bone, holes = skull2_mask(scale, 0, dy)
            return [((0, 0, 0), drop_shadow(bone, 8, 10, 0.5)), (shade(bone, (252, 240, 208), (206, 180, 128), (112, 80, 44)), bone),
                    ((44, 8, 4), holes * 0.95)]
        if variant == 6:  # behind the swords: a blue shield with a gold rim
            sh = shield_mask()
            layers += [((0, 0, 0), drop_shadow(sh, 8, 10, 0.5) * disc(ring_in)),
                       (shade(sh, (236, 190, 90), (170, 120, 40), (70, 44, 12)), sh),
                       (shade(sh, (66, 92, 160), (28, 40, 86), (14, 18, 40)), np.clip(sh - (1 - np.array(Image.fromarray((sh * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(25))) / 255), 0, 1)),
                       ((20, 22, 40), outline(sw, 7) * sh * 0.9)]
        layers += [((0, 0, 0), drop_shadow(sw, 6, 8, 0.5) * disc(ring_in)), (steel, sw), groove]
        if variant == 8:  # a skull over the crossed swords
            bone, _ = skull2_mask(0.66, 0, -25)
            layers += [((70, 18, 10), outline(bone, 10))] + bone_skull(0.66, -25)
        if variant == 9:  # a small skull above the crossing swords
            layers += bone_skull(0.5, -235)
        if variant == 7:  # above the swords: a gold crown (the master of this place)
            cr = crown_mask()
            layers += [((0, 0, 0), drop_shadow(cr, 6, 8, 0.5) * disc(ring_in)), (shade(cr, (255, 222, 100), (206, 146, 44), (80, 50, 10)), cr)]
    else:               # old gold ring, deep sepia centre, crossed swords (a fight here)
        face = grain(vignette((96, 62, 30), (40, 22, 10), ring_in), 14, 4)
        ring = metal((196, 150, 62), (255, 226, 140), (92, 58, 18), ring_in, out_r)
        sw = swords_mask()
        swc = shade(sw, (236, 228, 212), (160, 150, 136), (90, 70, 50))
        layers += [(ring, disc(out_r)), (face, disc(ring_in)),
                   ((0, 0, 0), drop_shadow(sw) * disc(ring_in)), (swc, sw)]
    # inner dark line between ring and face, and eight rivets on the ring
    layers.insert(2, ((30, 16, 6), disc(ring_in - 2, ring_in + 7) * 0.85))
    for k in range(8):
        ang = k * np.pi / 4 + np.pi / 8; cx, cy = np.cos(ang) * (ring_in + out_r) / 2, np.sin(ang) * (ring_in + out_r) / 2
        rr = np.hypot(X - cx, Y - cy)
        riv = np.clip(15 - rr, 0, 1)
        rc = lerp((255, 236, 170), (90, 60, 24), np.clip((X - cx + Y - cy) / 30 + 0.5, 0, 1))
        layers.append(((0, 0, 0), np.clip(19 - np.hypot(X - cx - 4, Y - cy - 4), 0, 1) * 0.45))
        layers.append((rc, riv))
    # glass sheen on the face: light top-left
    sheen = np.clip(1 - np.hypot(X + 120, Y + 160) / 380, 0, 1) ** 2 * 0.22 * disc(ring_in)
    layers.append(((255, 250, 230), sheen))
    img = compose(layers); img[..., 3] *= 255
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").resize((256, 256), Image.LANCZOS)

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for v in (1, 2, 3, 4, 5, 6, 7, 8, 9):
        icon(v).save(os.path.join(out, f"BossIcon{v}.png"))
    print("ok")
