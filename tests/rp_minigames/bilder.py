# Schneidet die Teile der Minispiele und die Labor-Items aus drei Gemini-Rastern mit flachem grauem Grund.
# Aufruf: python3 bilder.py <Items> <Weed-Teile> <Labor-Teile> <Ordner mit den Skripten> [Übersicht.png]; braucht opencv-python-headless
import sys
import cv2
import numpy as np
from PIL import Image
ROOT = sys.argv[4]
# name: Kasten, Löcher offen?
SHEETS = [
    (sys.argv[1], f'{ROOT}/rp_inventory/web/items', 320, {
        'scissors': ((40, 78, 300, 280), 1), 'tape': ((418, 70, 610, 274), 1), 'drying_tray': ((700, 80, 1006, 268), 0),
        'gas_mask': ((54, 393, 290, 637), 0), 'mallet': ((370, 416, 654, 615), 0), 'coca_paste': ((730, 417, 978, 611), 0),
        'coke_powder': ((55, 767, 287, 946), 0), 'meth_tray': ((358, 761, 668, 950), 0), 'meth_crystal': ((730, 782, 976, 942), 0)}),
    (sys.argv[2], f'{ROOT}/rp_minigames/web/img', 900, {
        'sack_closed': ((62, 106, 315, 448), 0), 'sack_open': ((384, 104, 640, 448), 0), 'pot_top': ((712, 150, 962, 400), 0),
        'seedling': ((78, 606, 304, 918), 1), 'plant': ((361, 530, 671, 958), 1), 'zip_open': ((725, 600, 950, 912), 0)}),
    (sys.argv[3], f'{ROOT}/rp_minigames/web/img', 900, {
        'branch': ((60, 135, 298, 434), 1), 'bowl_top': ((361, 134, 664, 434), 0), 'tray_top': ((742, 135, 962, 434), 0),
        'press': ((50, 582, 316, 905), 1), 'kettle': ((356, 592, 670, 900), 1), 'scale': ((740, 670, 965, 848), 0)}),
]
S = 3
# Was Schatten wirft oder durchsichtig ist, bekommt seinen Umriss von Hand: [Umriss, Loch, Loch]; E = Ellipse dazu
E = {'coca_paste': (853, 493, 117, 70), 'coke_powder': (171, 830, 110, 57)}
HAND = {
    'scissors': [[(263, 85), (245, 94), (230, 105), (218, 117), (205, 130), (193, 141), (187, 145), (183, 152), (173, 155), (173, 143), (168, 142), (150, 146), (132, 149), (115, 149), (95, 152), (75, 161), (60, 172), (51, 184), (48, 196), (51, 207), (59, 214), (70, 216), (82, 212), (100, 203), (118, 195), (125, 193), (133, 191), (137, 184), (142, 177), (152, 170), (162, 166), (173, 162), (184, 160), (186, 164), (183, 172), (176, 182), (167, 190), (160, 197), (152, 199), (145, 203), (142, 209), (132, 217), (120, 228), (114, 235), (109, 246), (110, 257), (117, 266), (127, 272), (138, 273), (152, 269), (168, 260), (182, 245), (192, 228), (198, 210), (201, 195), (205, 182), (208, 172), (206, 168), (203, 166), (208, 161), (225, 152), (245, 143), (262, 133), (278, 120), (293, 107), (289, 107), (270, 114), (252, 121), (237, 127), (248, 110), (258, 97), (264, 87)],
        [(121, 161), (127, 165), (125, 172), (112, 180), (98, 188), (88, 196), (78, 202), (66, 202), (60, 196), (62, 187), (70, 177), (82, 169), (98, 163), (110, 161)],
        [(172, 206), (180, 207), (185, 213), (184, 222), (176, 235), (165, 247), (152, 256), (138, 260), (126, 258), (121, 250), (125, 240), (137, 229), (150, 219), (160, 211)]],
    'tape': [[(500, 76), (520, 80), (545, 88), (562, 91), (577, 99), (590, 115), (598, 136), (600, 155), (596, 180), (586, 207), (570, 232), (552, 251), (535, 262), (520, 266), (505, 264), (490, 258), (470, 247), (450, 234), (436, 218), (428, 200), (425, 180), (428, 155), (436, 128), (450, 104), (467, 87), (483, 78)],
        [(531, 129), (533, 140), (531, 158), (524, 178), (514, 195), (500, 212), (499, 200), (500, 180), (505, 160), (513, 145), (522, 134)]],
    'drying_tray': [[(885, 86), (895, 86), (903, 90), (992, 148), (998, 156), (998, 163), (990, 170), (984, 178), (975, 184), (890, 222), (818, 259), (806, 261), (796, 257), (780, 245), (722, 188), (715, 177), (708, 166), (708, 158), (714, 152), (730, 147), (870, 91)]],
    'mallet': [[(448, 425), (457, 423), (468, 425), (478, 432), (487, 443), (493, 457), (493, 466), (488, 474), (482, 480), (487, 486), (500, 498), (520, 507), (550, 522), (580, 538), (610, 556), (630, 571), (641, 574), (646, 582), (645, 593), (637, 603), (627, 608), (617, 607), (600, 598), (575, 578), (545, 559), (520, 544), (500, 528), (483, 517), (462, 508), (449, 503), (440, 506), (425, 516), (413, 525), (404, 524), (392, 516), (382, 503), (377, 489), (377, 478), (383, 470), (400, 455), (425, 436)]],
    'coca_paste': [[(760, 535), (768, 556), (780, 577), (797, 594), (820, 603), (852, 606), (883, 603), (906, 594), (925, 577), (938, 556), (948, 532)]],
    'coke_powder': [[(65, 848), (78, 876), (95, 905), (115, 927), (140, 938), (172, 942), (205, 938), (230, 927), (250, 905), (266, 875), (278, 846)]],
    'meth_tray': [[(538, 768), (552, 767), (562, 770), (650, 827), (659, 836), (661, 845), (656, 852), (648, 862), (636, 870), (560, 903), (482, 943), (468, 945), (455, 941), (440, 928), (380, 872), (372, 862), (365, 850), (366, 841), (374, 836), (395, 829), (520, 774)]],
    'zip_open': [[(732, 608), (941, 608), (942, 640), (939, 680), (938, 760), (940, 830), (942, 905), (840, 903), (733, 905), (736, 840), (738, 760), (735, 680), (733, 640)]],
}
cells = []
for path, out, size, parts in SHEETS:
    img = cv2.imread(path)
    for name, ((x0, y0, x1, y1), holes) in parts.items():
        cut = cv2.resize(img[y0:y1, x0:x1], None, fx=S, fy=S, interpolation=cv2.INTER_CUBIC)
        h, w = cut.shape[:2]
        # Grund an jedem Punkt aus dem Rand schätzen, dann GrabCut
        edge = np.zeros((h, w), np.float32); edge[:6] = edge[-6:] = 1; edge[:, :6] = edge[:, -6:] = 1
        bg = np.stack([np.median(cut[edge > 0][:, c]) for c in range(3)])
        diff = np.abs(cut.astype(np.float32) - bg).max(2)
        sat = cut.max(2).astype(int) - cut.min(2)
        sure = (diff > 75) | (sat > 45)
        mask = np.full((h, w), cv2.GC_PR_BGD, np.uint8)
        mask[diff > 14] = cv2.GC_PR_FGD
        mask[sure] = cv2.GC_FGD
        mask[edge > 0] = cv2.GC_BGD
        cv2.setRNGSeed(1)
        small = cv2.resize(cut, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA)
        sm = mask[::2, ::2][:small.shape[0], :small.shape[1]].copy()
        cv2.grabCut(small, sm, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
        m = np.isin(sm, (cv2.GC_FGD, cv2.GC_PR_FGD)).astype(np.float32)
        m = (cv2.GaussianBlur(cv2.resize(m, (w, h), interpolation=cv2.INTER_LINEAR), (0, 0), 2) > .5).astype(np.uint8)
        if name == 'gas_mask': m = cv2.morphologyEx((cut.max(2) < np.where(np.arange(h) < 195 * S, 118, 84)[:, None]).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
        if name == 'meth_crystal':
            tint = cv2.GaussianBlur(cut.astype(np.float32), (0, 0), 2)
            m = cv2.morphologyEx(((tint[..., 0] - tint[..., 2] > 12) | (tint.min(2) > 222)).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
        if name in ('plant', 'seedling', 'branch'): m[(sat < 16) & (cut.min(2) > 150)] = 0
        if name in HAND:
            m = np.zeros((h, w), np.uint8)
            for k, pts in enumerate(HAND[name]): cv2.fillPoly(m, [np.array([((x - x0) * S, (y - y0) * S) for x, y in pts], np.int32)], int(k == 0))
            if name in E:
                cx, cy, rx, ry = E[name]; cv2.ellipse(m, ((cx - x0) * S, (cy - y0) * S), (rx * S, ry * S), 0, 0, 360, 1, -1)
            m = (cv2.GaussianBlur(m.astype(np.float32), (0, 0), 3.5) > .5).astype(np.uint8)
            holes = 1
        cells.append((name, cut, m, holes, out, size))
def finish(name, cut, m, holes, out, size):
    h, w = m.shape
    n, lbl, st, _ = cv2.connectedComponentsWithStats(m)
    big = st[1:, 4].max()
    for k in range(1, n):
        if st[k, 4] < (big * .9 if name != 'meth_crystal' else 300): m[lbl == k] = 0
    n, lbl, st, _ = cv2.connectedComponentsWithStats(1 - m)
    for k in range(1, n):
        if lbl[0, 0] != k and not (holes and st[k, 4] > 350): m[lbl == k] = 1
    alpha = np.clip((cv2.GaussianBlur(m.astype(np.float32), (0, 0), 2.2) - .5) * 2.5, 0, 1)
    core = cv2.erode(m, np.ones((7, 7), np.uint8)).astype(np.float32)
    k = cv2.GaussianBlur(core, (0, 0), 4)
    near = cv2.GaussianBlur(cut.astype(np.float32) * core[..., None], (0, 0), 4) / np.maximum(k, 1e-4)[..., None]
    col = np.where((core > 0)[..., None] | (k < .02)[..., None], cut, near)
    if name == 'zip_open': # Folie: nur Glanz und Verschluss decken
        lum, sat = cut.max(2).astype(np.float32), cut.max(2).astype(np.float32) - cut.min(2)
        alpha *= np.clip(.14 + np.abs(lum - 212) / 40 + sat / 60, 0, 1)
        col = np.where((sat > 30)[..., None], cut, np.clip(cut * 1.04, 0, 255))
    res = Image.fromarray(np.dstack([col[..., ::-1], alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    res = res.crop(res.getchannel('A').point(lambda v: 255 * (v > 20)).getbbox())
    res.thumbnail((size, size), Image.LANCZOS)
    res.save(f'{out}/{name}.webp', quality=88)
    return res
done = [(c[0], finish(*c)) for c in cells]
# Die Presse in zwei Teilen, damit sich der Stempel bewegen kann: Gestell ohne Stempel und Stempel mit Spindel
full = np.array(Image.open(f'{ROOT}/rp_minigames/web/img/press.webp').convert('RGBA'))
kx, ky = full.shape[1] / 236, full.shape[0] / 308
px = lambda pts: np.array([((x - 58) * kx, (y - 590) * ky) for x, y in pts], np.int32)
part = np.zeros(full.shape[:2], np.uint8)
cv2.fillPoly(part, [px([(123, 757), (148, 745), (161, 745), (161, 712), (189, 712), (189, 745), (200, 745), (227, 755), (227, 765), (180, 779), (123, 767)])], 1)
plate = full.copy(); plate[..., 3] = plate[..., 3] * cv2.GaussianBlur(part.astype(np.float32), (0, 0), 1)
x0, x1, y0, y1 = (int(v) for v in ((120 - 58) * kx, (230 - 58) * kx, (710 - 590) * ky, (781 - 590) * ky))
Image.fromarray(plate[y0:y1, x0:x1]).save(f'{ROOT}/rp_minigames/web/img/press_plate.webp', quality=88)
hole = cv2.dilate(part, np.ones((7, 7), np.uint8)) > 0
up = np.roll(full, int(62 * ky), axis=0); down = np.roll(full, -int(30 * ky), axis=0) # die Ständer sehen darüber und darunter gleich aus
xs = np.arange(full.shape[1])[None, :].repeat(full.shape[0], 0) / kx + 58
frame = full.copy(); side = hole & ((xs < 132) | (xs > 219)); mid = hole & ~side
frame[side] = down[side]; frame[mid] = 0
Image.fromarray(frame).save(f'{ROOT}/rp_minigames/web/img/press.webp', quality=88)
if len(sys.argv) > 5:
    sheet = Image.new('RGB', (7 * 270, 3 * 270), (60, 40, 90))
    for i, (name, im) in enumerate(done):
        t = im.copy(); t.thumbnail((260, 260)); sheet.paste(t, (i % 7 * 270 + 5, i // 7 * 270 + 5), t)
    sheet.save(sys.argv[5])
