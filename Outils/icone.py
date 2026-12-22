"""Icône du jeu de Quest Lantern : une lanterne dorée, avec un « ! » de quête
à la place de la flamme. Même charte que Forever Auction : fond brun sombre à
halo chaud, cadre doré à huit pans, objet cerné de noir, tons tranchés.

    python Outils/icone.py

Écrit Source/Icon.tga (64 x 64, 32 bits, sans compression) et le logo de la page
CurseForge, curseforge/logo.png (400 x 400).
"""
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter
S = 1024
K = S / 64
def P(pts): return [(x * K, y * K) for x, y in pts]
INK = (18, 9, 5, 255)

def vgrad(top, bottom, y0=0, y1=64):
    g = Image.new("RGBA", (1, S))
    for y in range(S):
        t = min(1, max(0, (y / K - y0) / (y1 - y0)))
        g.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    return g.resize((S, S))
def mask(draw):
    m = Image.new("L", (S, S), 0); draw(ImageDraw.Draw(m)); return m
def poly(pts): return mask(lambda d: d.polygon(P(pts), fill=255))
def grow(m, px):
    # contour arrondi : flou puis seuil
    r = px * K
    return m.filter(ImageFilter.GaussianBlur(r)).point(lambda v: 255 if v > 14 else 0).filter(ImageFilter.GaussianBlur(2))
def paint(img, m, top, bottom, y0, y1):
    img.paste(vgrad(top, bottom, y0, y1), (0, 0), m)
def outline(img, m, px): img.paste(INK, (0, 0), grow(m, px))

def base():
    img = Image.new("RGBA", (S, S), (20, 11, 8, 255))
    halo = mask(lambda d: d.ellipse(P([(8, 10), (56, 60)]), fill=215)).filter(ImageFilter.GaussianBlur(9 * K))
    img.paste((122, 58, 24, 255), (0, 0), halo)
    def octo(i): 
        a, b, c = 2.6 + i, 61.4 - i, 9.5
        return [(a + c, a), (b - c, a), (b, a + c), (b, b - c), (b - c, b), (a + c, b), (a, b - c), (a, a + c)]
    ring = ImageChops.subtract(poly(octo(0)), poly(octo(2.1)))
    outline(img, ring, .35)
    paint(img, ring, (255, 214, 118), (178, 118, 44), 2, 62)
    return img

def bang(img, cx, y0, y1, w):
    h = y1 - y0; b = y0 + h * .66; r = h * .135
    m = ImageChops.lighter(
        mask(lambda d: (d.polygon(P([(cx - w, y0 + w * .7), (cx + w, y0 + w * .7), (cx + w * .42, b), (cx - w * .42, b)]), fill=255),
                        d.ellipse(P([(cx - w, y0 - w * .05), (cx + w, y0 + w * 1.5)]), fill=255))),
        mask(lambda d: d.ellipse(P([(cx - r, y1 - 2 * r), (cx + r, y1)]), fill=255)))
    outline(img, m, 1.25)
    paint(img, m, (255, 240, 60), (255, 168, 0), y0, y1)
    lit = ImageChops.multiply(m, ImageChops.offset(m, int(-w * .75 * K), 0))
    img.paste((255, 252, 190, 255), (0, 0), ImageChops.subtract(m, ImageChops.offset(m, int(.8 * K), int(.5 * K))).filter(ImageFilter.GaussianBlur(3)))

def lantern_icon():
    img = base()
    glow = mask(lambda d: d.ellipse(P([(10, 14), (54, 58)]), fill=230)).filter(ImageFilter.GaussianBlur(5 * K))
    img.paste((240, 130, 24, 255), (0, 0), glow.point(lambda v: int(v * .7)))
    hoop = mask(lambda d: d.arc(P([(23, 6), (41, 24)]), 180, 360, fill=255, width=int(2.4 * K)))
    cap = poly([(25, 12.5), (39, 12.5), (46, 19), (46, 22), (18, 22), (18, 19)])
    foot = poly([(17, 50), (47, 50), (47, 53), (42, 57), (22, 57), (17, 53)])
    posts = mask(lambda d: (d.rectangle(P([(18.5, 22), (22, 50)]), fill=255), d.rectangle(P([(42, 22), (45.5, 50)]), fill=255)))
    glass = poly([(20, 21), (44, 21), (44, 51), (20, 51)])
    metal = ImageChops.lighter(ImageChops.lighter(hoop, cap), ImageChops.lighter(foot, posts))
    outline(img, ImageChops.lighter(metal, glass), .95)
    img.paste((58, 24, 10, 255), (0, 0), glass)
    outline_m = ImageChops.multiply(grow(metal, .45), ImageChops.lighter(metal, glass)); img.paste(INK, (0, 0), outline_m)
    paint(img, metal, (255, 214, 118), (164, 102, 34), 6, 58)
    dd = ImageDraw.Draw(img)
    dd.line(P([(18, 19.6), (46, 19.6)]), fill=(255, 238, 170, 255), width=int(.7 * K))
    dd.line(P([(17.6, 51), (46.4, 51)]), fill=(255, 238, 170, 255), width=int(.7 * K))
    bang(img, 32, 22, 50.5, 5)
    return img
if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "Source", "Icon.tga")
    lantern_icon().resize((64, 64), Image.LANCZOS).save(out)
    print("Écrit", out)
    logo = os.path.join(root, "curseforge", "logo.png")
    lantern_icon().resize((400, 400), Image.LANCZOS).save(logo)
    print("Écrit", logo)
