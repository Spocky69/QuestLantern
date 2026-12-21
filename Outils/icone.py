"""Icône du jeu de Quest Lantern : une lanterne allumée, avec un « ? » de quête.

Dessin simple et contrasté, lisible en petit dans la liste des addons.

    python -I Outils/icone.py

Écrit Source/Icon.tga : 64 x 64, 32 bits, sans compression.
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "Source", "Icon.tga")
S = 512  # dessin en grand, réduit ensuite


def P(x, y):
    return (x * S / 64, y * S / 64)


def box(x0, y0, x1, y1):
    return [P(x0, y0), P(x1, y1)]


DARK = (38, 22, 8, 255)
GOLD = (226, 170, 52, 255)
GOLD_LIGHT = (250, 214, 110, 255)
GLASS = (255, 226, 120, 255)
GLASS_CORE = (255, 248, 210, 255)
LINE = int(S / 64 * 2.6)

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# Halo de la flamme, flou, sous le dessin.
halo = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(halo).ellipse(box(8, 14, 56, 60), fill=(255, 196, 70, 150))
img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(S / 14)))

d = ImageDraw.Draw(img)

# Anse.
d.arc(box(22, 2, 42, 20), 180, 360, fill=DARK, width=LINE * 3)
d.arc(box(22, 2, 42, 20), 180, 360, fill=GOLD, width=LINE)

# Chapeau.
d.polygon([P(18, 19), P(46, 19), P(41, 12), P(23, 12)], fill=GOLD, outline=DARK, width=LINE)
d.rectangle(box(15, 18, 49, 23), fill=GOLD_LIGHT, outline=DARK, width=LINE)

# Verre allumé, montants dorés.
d.rounded_rectangle(box(17, 22, 47, 51), radius=S / 64 * 3, fill=GLASS, outline=DARK, width=LINE)
d.ellipse(box(22, 28, 42, 48), fill=GLASS_CORE)
d.rectangle(box(17, 22, 21, 51), fill=GOLD, outline=DARK, width=LINE)
d.rectangle(box(43, 22, 47, 51), fill=GOLD, outline=DARK, width=LINE)

# Pied.
d.rectangle(box(14, 50, 50, 56), fill=GOLD_LIGHT, outline=DARK, width=LINE)
d.polygon([P(20, 56), P(44, 56), P(41, 61), P(23, 61)], fill=GOLD, outline=DARK, width=LINE)

# « ? » de quête au centre du verre.
font = None
for name in ("georgiab.ttf", "timesbd.ttf", "arialbd.ttf"):
    try:
        font = ImageFont.truetype(name, int(S / 64 * 22))
        break
    except OSError:
        continue
if font is None:
    font = ImageFont.load_default()
d.text(P(32, 37.5), "?", font=font, anchor="mm", fill=(150, 72, 0, 255),
       stroke_width=int(S / 64 * 1.2), stroke_fill=DARK)

img.resize((64, 64), Image.LANCZOS).save(OUT)
print("Écrit", OUT)
