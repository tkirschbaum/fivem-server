# Schneidet die 9 Gang-Items aus dem 3x3-Raster (grauer Grund mit Schatten) aus.
# Aufruf: python3 gang_bilder.py <Raster> <Zielordner> [Übersicht.png]; braucht opencv-python-headless
import sys
import cv2
import numpy as np
from PIL import Image
# Kasten im Raster (1024 Pixel), enthält das ganze Ding
BOX = {
    'gang_tablet': (34, 64, 312, 282), 'hack_device': (425, 62, 592, 278), 'lockpick': (714, 70, 993, 280),
    'dirty_money': (44, 412, 302, 611), 'counterfeit_paper': (380, 412, 644, 622), 'counterfeit_ink': (762, 418, 948, 606),
    'counterfeit_money': (38, 758, 304, 954), 'card_blanks': (397, 772, 626, 943), 'fake_passport': (733, 753, 971, 962),
}
# Dunkle Dinge: Helligkeit trennt sie vom Grund, Linien von Hand (Pixel im Raster) trennen sie vom Schatten
T, H, I = (lambda *p: [(30 + x / 2.069, 60 + y / 2.069) for x, y in p]), (lambda *p: [(420 + x / 3.333, 60 + y / 3.333) for x, y in p]), (lambda *p: [(755 + x / 3.077, 415 + y / 3.077) for x, y in p])
DARK = {
    'gang_tablet': [T((0, 90), (340, 0), (490, 0), (580, 200), (577, 250), (572, 287), (515, 311), (235, 417), (230, 434), (180, 450), (150, 440), (118, 400), (0, 230))],
    'hack_device': [H((20, 480), (290, 120), (440, 0), (520, 0), (500, 80), (420, 180), (570, 220), (562, 345), (515, 385), (500, 405), (415, 525), (322, 688), (300, 708), (270, 718), (230, 710), (85, 640), (36, 590))],
    'counterfeit_ink': [I((20, 100), (290, 100), (290, 260), (317, 300), (316, 495), (296, 540), (250, 567), (180, 583), (110, 575), (60, 548), (36, 495)),
        I((318, 0), (560, 0), (582, 200), (577, 400), (560, 434), (520, 460), (450, 474), (380, 464), (335, 435), (318, 400))],
}
CABLE, PLUG = H((512, 385), (535, 430), (546, 480), (541, 530), (505, 600), (465, 650)), H((430, 690), (436, 660), (470, 590), (505, 590), (505, 615), (462, 675), (440, 698))
S, P = 3, 14 # Vergrößerung, Rand um den Kasten
img = cv2.imread(sys.argv[1])
sheet = Image.new('RGB', (3 * 340, 6 * 340), (38, 42, 49))
sheet.paste((235, 235, 235), (0, 3 * 340, 3 * 340, 6 * 340))
for i, (name, (x0, y0, x1, y1)) in enumerate(BOX.items()):
    cut = cv2.resize(img[y0 - P:y1 + P, x0 - P:x1 + P], None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)
    h, w = cut.shape[:2]
    lab = cv2.cvtColor(cut, cv2.COLOR_BGR2LAB).astype(float)
    light, chroma = lab[..., 0], np.hypot(lab[..., 1] - 128, lab[..., 2] - 128)
    ground = np.median(np.r_[light[:20].ravel(), light[:, :20].ravel()])
    mask = np.full((h, w), cv2.GC_PR_BGD, np.uint8)
    sure = (chroma > 9) | (light < 85) | (light > ground + 14)
    mask[sure] = cv2.GC_PR_FGD
    mask[cv2.erode(sure.astype(np.uint8), np.ones((9, 9))) > 0] = cv2.GC_FGD
    b = (P - 4) * S
    mask[:b] = mask[-b:] = cv2.GC_BGD
    mask[:, :b] = mask[:, -b:] = cv2.GC_BGD
    cv2.grabCut(cut, mask, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    m = ((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD)).astype(np.uint8)
    at = lambda pts: np.array([((x - x0 + P) * S, (y - y0 + P) * S) for x, y in pts], np.int32)
    poly = lambda pts: cv2.fillPoly(np.zeros((h, w), np.uint8), [at(pts)], 1)
    close = lambda m, r: cv2.morphologyEx(m, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (r, r)))
    if name in DARK:
        m = np.zeros((h, w), np.uint8)
        for p in DARK[name]: m |= close(((light < 145) & (poly(p) > 0)).astype(np.uint8), 25) & poly(p)
        if name == 'hack_device':
            c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
            cv2.drawContours(m, c, -1, 1, -1)
            band = cv2.polylines(np.zeros((h, w), np.uint8), [at(CABLE)], False, 1, 24)
            m |= band & (light < 85).astype(np.uint8) | poly(PLUG) & (light < 100).astype(np.uint8)
    if name == 'counterfeit_ink': # Glanz auf dem Deckel
        m |= poly(I((77, 172), (90, 153), (115, 142), (160, 150), (180, 185), (180, 216), (110, 212), (77, 190)))
    if name == 'card_blanks':
        m = close((light > (ground + np.median(light[h // 2 - 30:h // 2 + 30, w // 2 - 30:w // 2 + 30])) / 2).astype(np.uint8), 21)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    n, lbl, st, _ = cv2.connectedComponentsWithStats(m)
    m = np.isin(lbl, [k for k in range(1, n) if st[k, 4] > .01 * st[1:, 4].max()]).astype(np.uint8)
    if name != 'hack_device': # dort liegt Grund in der Kabelschlaufe
        c, _ = cv2.findContours(m, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        cv2.drawContours(m, c, -1, 1, -1)
    # Kante glätten, einen Hauch nach innen, Randfarbe von innen holen, damit kein grauer Saum bleibt
    soft = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.5)
    alpha = np.clip((soft - .5) * 2.5, 0, 1)
    core = cv2.erode(m, np.ones((7, 7), np.uint8)).astype(np.float32)
    k = cv2.GaussianBlur(core, (0, 0), 4)
    near = cv2.GaussianBlur(cut.astype(np.float32) * core[..., None], (0, 0), 4) / np.maximum(k, 1e-4)[..., None]
    col = np.where((core > 0)[..., None] | (k < .02)[..., None], cut, near)
    out = Image.fromarray(np.dstack([col[..., ::-1], alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    out = out.crop(out.getchannel('A').point(lambda v: 255 * (v > 20)).getbbox())
    out.thumbnail((320, 320), Image.LANCZOS)
    out.save(f'{sys.argv[2]}/{name}.webp', quality=90)
    for r in (0, 3): sheet.paste(out, (i % 3 * 340 + 10, (i // 3 + r) * 340 + 10), out)
if len(sys.argv) > 3: sheet.save(sys.argv[3])
