# Schneidet die 5 Medic-Items aus dem Raster (heller Grund) aus. Aufruf: python3 medic_bild.py <Raster> <Zielordner> [Übersicht.png]
import sys
from PIL import Image
import numpy as np
from scipy import ndimage as nd
BOX = {'forceps': (25, 215, 335, 480), 'suture_kit': (345, 200, 685, 485), 'splint': (695, 205, 1005, 485), 'burn_gel': (25, 560, 335, 815), 'painkillers': (350, 560, 675, 830)}
im = Image.open(sys.argv[1]).convert('RGB')
sheet = Image.new('RGB', (5 * 330, 330), (38, 42, 49))
for i, (n, box) in enumerate(BOX.items()):
    rgb = np.asarray(im.crop(box)).astype(float).repeat(2, 0).repeat(2, 1)
    rgb = nd.gaussian_filter(rgb, (.6, .6, 0))
    bg = np.median(np.r_[rgb[:10].reshape(-1, 3), rgb[-10:].reshape(-1, 3), rgb[:, :10].reshape(-1, 3), rgb[:, -10:].reshape(-1, 3)], 0)
    print(n, bg)
    out = np.abs(rgb - bg).max(2) <= (14 if n not in ('burn_gel', 'painkillers') else 9)
    l, c = nd.label(out); border = np.unique(np.r_[l[0], l[-1], l[:, 0], l[:, -1]])
    ground = np.isin(l, border[border > 0])
    if n in ('forceps', 'suture_kit'): # Grund in den Griffen
        s = nd.sum(out, l, range(1, c + 1)); ground |= np.isin(l, [k + 1 for k in range(c) if s[k] > 900])
    m = ~ground; l, c = nd.label(m); s = nd.sum(m, l, range(1, c + 1)); m = np.isin(l, [k + 1 for k in range(c) if s[k] > .05 * s.max()])
    if n in ('burn_gel', 'painkillers'): # Weiß auf Hellgrau: Löcher und Buchten wieder füllen
        pad = np.pad(m, 80); disk = np.hypot(*np.ogrid[-45:46, -45:46]) <= 45
        m = nd.binary_fill_holes(nd.binary_erosion(nd.binary_dilation(pad, disk), disk))[80:-80, 80:-80]
    a = np.clip(nd.gaussian_filter(m.astype(float), 1.1) * 1.9 - .85, 0, 1)
    e = np.maximum(a, .05)[..., None]; col = np.clip((rgb - bg * (1 - e)) / e, 0, 255)
    o = Image.fromarray(np.dstack([col, a * 255]).astype('uint8'), 'RGBA'); o = o.crop(o.getchannel('A').point(lambda v: 255 * (v > 20)).getbbox())
    o.thumbnail((320, 320), Image.LANCZOS); o.save(f'{sys.argv[2]}/{n}.webp', quality=90)
    sheet.paste(o, (i * 330 + 5, 5), o)
if len(sys.argv) > 3: sheet.save(sys.argv[3])
