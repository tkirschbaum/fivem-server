# Bild der Krankenhausrechnung, wie strafzettel_bild.py. Aufruf: python3 rechnung_bild.py <Ziel.webp>
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
rng = np.random.default_rng(4)
W, H = 620, 1040
sheet = Image.new('RGB', (W, H), (246, 248, 250)); d = ImageDraw.Draw(sheet)
def font(size, bold=False): return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono%s.ttf' % ('-Bold' if bold else ''), size)
ink = (48, 56, 74); y = 150
d.rectangle((W / 2 - 14, 40, W / 2 + 14, 124), fill=(196, 40, 44)); d.rectangle((W / 2 - 42, 68, W / 2 + 42, 96), fill=(196, 40, 44))
def line(text, size=30, bold=False, center=False, gap=14):
    global y; f = font(size, bold); x = (W - d.textlength(text, font=f)) / 2 if center else 50
    d.text((x, y), text, font=f, fill=ink); y += size + gap
line('KRANKENHAUS', 56, True, True); line('LOS SANTOS', 34, True, True, 30)
d.line((50, y, W - 50, y), fill=ink, width=4); y += 34
line('RECHNUNG', 54, True, True, 34)
for a, b in (('Nr.', '000417'), ('Datum', '01.01.27'), ('Posten', 'Behandlung'), ('Frist', '7 Tage')):
    f = font(32); d.text((50, y), a, font=f, fill=ink); d.text((W - 50 - d.textlength(b, font=f), y), b, font=f, fill=ink); y += 54
y += 8; d.line((50, y, W - 50, y), fill=ink, width=3); y += 26
f = font(52, True); d.text((50, y), 'SUMME', font=f, fill=ink); d.text((W - 50 - d.textlength('$800', font=f), y), '$800', font=f, fill=ink); y += 100
x = 80
while x < W - 90:
    w = int(rng.integers(2, 9)); d.rectangle((x, y, x + w, y + 76), fill=ink); x += w + int(rng.integers(3, 9))
a = np.asarray(sheet).astype(float)
fibre = np.asarray(Image.fromarray((rng.random((H, W)) * 255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.2))).astype(float) - 127
a += fibre[..., None] * .16
yy, xx = np.mgrid[0:H, 0:W]
light = 1.0 - .17 * np.cos(yy / H * 2.2 * np.pi) ** 2 * (.5 + xx / W * .5) - .10 * (xx / W) ** 2      # Wölbung und Licht von links
light -= .10 * np.exp(-((yy - H * .47) / 7.0) ** 2); light += .06 * np.exp(-((yy - H * .485) / 9.0) ** 2)  # Falz
a = np.clip(a * light[..., None], 0, 255)
# Abrisskante unten und Wölbung der Seiten
S = 1300; out = np.zeros((S, S, 4)); edge = 7 * np.abs(((np.arange(W) / 14) % 2) - 1)
for row in range(H):
    shift = int(26 * np.sin(row / H * np.pi * 1.15)); mask = row < H - 4 - edge
    out[130 + row, 340 + shift:340 + shift + W][mask, :3] = a[row][mask]; out[130 + row, 340 + shift:340 + shift + W][mask, 3] = 255
img = Image.fromarray(out.astype('uint8'), 'RGBA').rotate(7, Image.BICUBIC, center=(650, 650))
shadow = Image.new('RGBA', img.size, (0, 0, 0, 0)); shadow.putalpha(img.getchannel('A').point(lambda v: int(v * .45)).filter(ImageFilter.GaussianBlur(14)))
base = Image.new('RGBA', img.size, (0, 0, 0, 0)); base.alpha_composite(shadow, (14, 20)); base.alpha_composite(img)
base = base.crop(base.getbbox()); base.thumbnail((312, 312), Image.LANCZOS)
final = Image.new('RGBA', (320, 320), (0, 0, 0, 0)); final.alpha_composite(base, ((320 - base.width) // 2, (320 - base.height) // 2)); final.save(sys.argv[1], quality=90)
