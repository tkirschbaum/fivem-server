# Schneidet die 6 Anbau-Items aus dem Raster (3x2, flacher grauer Grund mit Schatten) aus.
# Aufruf: python3 weed_bilder.py <Raster> <Zielordner> [Übersicht.png]; braucht opencv-python-headless
import sys
import cv2
import numpy as np
from PIL import Image
# Durchsichtiges und Weißes hebt sich kaum vom Grund ab: Umriss von Hand. Sonst Kasten, die Farbe trennt.
OUTLINE = {'zip_bag': [(724, 640), (761, 632), (762, 623), (804, 621), (806, 610), (845, 612), (877, 603), (883, 621), (917, 620), (918, 642), (956, 652), (948, 681), (927, 770), (939, 812), (924, 815), (923, 829), (906, 830), (899, 850), (845, 834), (773, 850), (770, 831), (764, 830), (763, 811), (744, 804), (750, 790), (751, 755), (742, 718), (735, 682)]}
BOX = {'weed_seed': (60, 250, 305, 395), 'plant_pot': (400, 195, 625, 435), 'soil': (720, 190, 965, 440), 'watering_can': (45, 590, 345, 850), 'weed_bud': (375, 650, 650, 815)}
S, P = 3, 12
img = cv2.imread(sys.argv[1])
sheet = Image.new('RGB', (6 * 340, 2 * 340), (38, 42, 49))
sheet.paste((235, 235, 235), (0, 340, 6 * 340, 680))
for i, name in enumerate(['weed_seed', 'plant_pot', 'soil', 'watering_can', 'weed_bud', 'zip_bag']):
    pts = OUTLINE.get(name)
    x0, y0, x1, y1 = BOX.get(name) or (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
    cut = cv2.resize(img[y0 - P:y1 + P, x0 - P:x1 + P], None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)
    h, w = cut.shape[:2]
    if pts:
        m = cv2.fillPoly(np.zeros((h, w), np.uint8), [np.array([((x - x0 + P) * S, (y - y0 + P) * S) for x, y in pts], np.int32)], 1)
    else:
        lab = cv2.cvtColor(cut, cv2.COLOR_BGR2LAB).astype(float)
        m = ((np.hypot(lab[..., 1] - 128, lab[..., 2] - 128) > (5 if name in ('soil', 'watering_can') else 11)) | (lab[..., 0] < 75) | (lab[..., 0] > 218)).astype(np.uint8) # Glanz auf Grünem ist fast grau
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
        m = cv2.morphologyEx(m, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
        n, lbl, st, _ = cv2.connectedComponentsWithStats(m)
        m = (lbl == 1 + st[1:, 4].argmax()).astype(np.uint8)
        # Löcher füllen, nur die Griffe der Gießkanne bleiben offen
        n, lbl, st, _ = cv2.connectedComponentsWithStats(1 - m)
        for k in range(1, n):
            if lbl[0, 0] != k and not (name == 'watering_can' and st[k, 4] > 2000): m[lbl == k] = 1
    # Kante glätten, einen Hauch nach innen, Randfarbe von innen holen, damit kein grauer Saum bleibt
    alpha = np.clip((cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.5) - .5) * 2.5, 0, 1)
    core = cv2.erode(m, np.ones((7, 7), np.uint8)).astype(np.float32)
    k = cv2.GaussianBlur(core, (0, 0), 4)
    near = cv2.GaussianBlur(cut.astype(np.float32) * core[..., None], (0, 0), 4) / np.maximum(k, 1e-4)[..., None]
    col = cut if name.endswith('_bag') else np.where((core > 0)[..., None] | (k < .02)[..., None], cut, near)
    out = Image.fromarray(np.dstack([col[..., ::-1], alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    out = out.crop(out.getchannel('A').point(lambda v: 255 * (v > 20)).getbbox())
    out.thumbnail((320, 320), Image.LANCZOS)
    out.save(f'{sys.argv[2]}/{name}.webp', quality=90)
    for r in (0, 1): sheet.paste(out, (i * 340 + 10, r * 340 + 10), out)
if len(sys.argv) > 3: sheet.save(sys.argv[3])
