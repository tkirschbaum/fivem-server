# Schneidet die 5 Labor-Items aus dem zweiten Raster (3x2, weiße Linien, grauer Grund mit Schatten) aus.
# Aufruf: python3 gang_bilder_2.py <Raster> <Zielordner> [Übersicht.png]; braucht opencv-python-headless
import sys
import cv2
import numpy as np
from PIL import Image
# Durchsichtiges und Weißes hebt sich kaum vom Grund ab: Umriss von Hand. Sonst Kasten, die Farbe trennt.
OUTLINE = {
    'weed_bag': [(124, 136), (150, 143), (200, 153), (260, 168), (300, 180), (296, 196), (290, 218), (284, 232), (277, 247), (272, 262), (262, 280), (254, 292), (252, 310), (247, 325), (241, 340), (236, 360), (230, 385), (225, 405), (221, 422), (205, 414), (180, 403), (158, 393), (130, 387), (95, 377), (75, 371), (39, 367), (55, 340), (69, 305), (80, 285), (96, 268), (97, 255), (92, 238), (100, 210), (109, 180), (114, 160)],
    'meth_bag': [(808, 137), (830, 143), (875, 154), (935, 170), (984, 184), (976, 214), (968, 232), (960, 250), (950, 275), (940, 292), (935, 310), (930, 325), (920, 350), (913, 385), (905, 423), (890, 417), (855, 400), (820, 392), (780, 383), (740, 373), (724, 367), (735, 345), (749, 315), (763, 285), (777, 265), (778, 235), (787, 205), (796, 178), (801, 158)],
    'coke_brick': [(198, 650), (215, 653), (232, 663), (268, 685), (290, 700), (301, 712), (302, 728), (299, 755), (295, 764), (270, 785), (249, 801), (230, 812), (200, 835), (150, 867), (142, 870), (134, 868), (100, 840), (60, 810), (47, 795), (41, 770), (40, 740), (46, 728), (60, 718), (105, 698), (140, 678), (180, 655)],
}
BOX = {'coca_leaves': (370, 180, 655, 385), 'chemicals': (398, 605, 625, 915)}
S, P = 3, 12
img = cv2.imread(sys.argv[1])
sheet = Image.new('RGB', (5 * 340, 2 * 340), (38, 42, 49))
sheet.paste((235, 235, 235), (0, 340, 5 * 340, 680))
for i, name in enumerate(['weed_bag', 'coca_leaves', 'meth_bag', 'coke_brick', 'chemicals']):
    pts = OUTLINE.get(name)
    x0, y0, x1, y1 = BOX.get(name) or (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))
    cut = cv2.resize(img[y0 - P:y1 + P, x0 - P:x1 + P], None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)
    h, w = cut.shape[:2]
    if pts:
        m = cv2.fillPoly(np.zeros((h, w), np.uint8), [np.array([((x - x0 + P) * S, (y - y0 + P) * S) for x, y in pts], np.int32)], 1)
    else:
        lab = cv2.cvtColor(cut, cv2.COLOR_BGR2LAB).astype(float)
        m = ((np.hypot(lab[..., 1] - 128, lab[..., 2] - 128) > 11) | (lab[..., 0] < 75)).astype(np.uint8)
        m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
        m = cv2.morphologyEx(m, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
        n, lbl, st, _ = cv2.connectedComponentsWithStats(m)
        m = (lbl == 1 + st[1:, 4].argmax()).astype(np.uint8)
        if name == 'chemicals': # heller Deckel oben
            cap = [(430, 636), (434, 632), (446, 629), (458, 628), (470, 629), (482, 632), (486, 637), (486, 655), (430, 655)]
            m |= cv2.fillPoly(np.zeros((h, w), np.uint8), [np.array([((x - x0 + P) * S, (y - y0 + P) * S) for x, y in cap], np.int32)], 1)
        # Löcher füllen, nur das im Griff des Kanisters bleibt offen
        n, lbl, st, _ = cv2.connectedComponentsWithStats(1 - m)
        for k in range(1, n):
            if lbl[0, 0] != k and not (name == 'chemicals' and st[k, 4] > 2000): m[lbl == k] = 1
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
