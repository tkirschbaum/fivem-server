# Erzeugt die drei Modelle des Autobahnschilds (Mast, Traverse, Tafel) als CodeWalker-XML mit Texturen.
import sys, math, random, io, struct
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from szio.gta5.drawables import *
from szio.gta5.bounds import *
from szio.gta5.archetypes import *
from szio.gta5.textures import EmbeddedTexture
from szio.gta5.cwxml.provider import CWProviderG8
from szio.types import Vector, Matrix, DataSource
OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True)
METAL, BLACK, CONCRETE = 'rp_sign_metal', 'rp_sign_black', 'rp_sign_concrete'

def noise(size, cells, rng):
    im = Image.fromarray((rng.random((cells, cells)) * 255).astype('uint8'))
    im = Image.fromarray(np.tile(np.array(im), (3, 3))).resize((size * 3, size * 3), Image.BICUBIC)
    return np.array(im.crop((size, size, size * 2, size * 2))).astype(float) / 255 - .5
def texture(name, rgb, soft, grain):
    rng, n = np.random.default_rng(7), 256
    v = soft * (noise(n, 6, rng) + .6 * noise(n, 20, rng)) + grain * (rng.random((n, n)) - .5)
    img = Image.fromarray(np.clip(np.array(rgb) + v[..., None], 0, 255).astype('uint8'), 'RGB')
    mips, size = [], n
    while size >= 4:
        b = io.BytesIO(); img.resize((size, size), Image.BOX).convert('RGBA').save(b, 'DDS', pixel_format='DXT1'); mips.append(b.getvalue()[128:]); size //= 2
    head = struct.pack('<4s7I44x', b'DDS ', 124, 0x000A1007, n, n, len(mips[0]), 0, len(mips)) + struct.pack('<2I4s5I', 32, 4, b'DXT1', 0, 0, 0, 0, 0) + struct.pack('<4I4x', 0x401008, 0, 0, 0)
    (OUT / (name + '.dds')).write_bytes(head + b''.join(mips))

class Mesh:
    def __init__(s): s.parts = {}
    def face(s, mat, pts, normals=None, uv=None):
        v, idx = s.parts.setdefault(mat, ([], [])); p = [np.array(q, float) for q in pts]
        n = np.cross(p[1] - p[0], p[2] - p[0]); n /= np.linalg.norm(n); base = len(v)
        u = (p[1] - p[0]) / np.linalg.norm(p[1] - p[0]); w = np.cross(n, u)
        for i, q in enumerate(p): v.append((q, normals[i] if normals else n, uv[i] if uv else (float(q @ u) / 2, float(q @ w) / 2)))
        for i in range(1, len(p) - 1): idx += [base, base + i, base + i + 1]
    def bar(s, mat, a, b, w, h, up=(0, 0, 1)): # Kasten von a nach b
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a)
        x = np.cross(d, np.array(up, float)); x /= np.linalg.norm(x); y = np.cross(x, d); x, y = x * w / 2, y * h / 2
        A, B = [a - x - y, a + x - y, a + x + y, a - x + y], [b - x - y, b + x - y, b + x + y, b - x + y]
        s.face(mat, A[::-1] if np.cross(A[1]-A[0], A[2]-A[0]) @ d > 0 else A); s.face(mat, B if np.cross(B[1]-B[0], B[2]-B[0]) @ d > 0 else B[::-1])
        for i in range(4):
            j = (i + 1) % 4; q = [A[i], A[j], B[j], B[i]]
            if np.cross(q[1] - q[0], q[2] - q[0]) @ (q[0] + q[1] + q[2] + q[3] - 2 * (a + b)) < 0: q = q[::-1]
            s.face(mat, q)
    def box(s, mat, lo, hi):
        cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
        s.bar(mat, (cx, cy, lo[2]), (cx, cy, hi[2]), hi[0] - lo[0], hi[1] - lo[1], (0, 1, 0))
    def tube(s, mat, x, y, z1, z2, r, n=16):
        ring = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n + 1)]
        for i in range(n):
            (c, d), (e, f) = ring[i], ring[i + 1]; u1, u2 = i / n, (i + 1) / n
            s.face(mat, [(x + r * c, y + r * d, z1), (x + r * e, y + r * f, z1), (x + r * e, y + r * f, z2), (x + r * c, y + r * d, z2)], [(c, d, 0), (e, f, 0), (e, f, 0), (c, d, 0)], [(u1, z1 / 2), (u2, z1 / 2), (u2, z2 / 2), (u1, z2 / 2)])
        s.face(mat, [(x + r * c, y + r * d, z2) for c, d in ring[:-1]])

mapflags = CollisionFlags.MAP_TYPE_WEAPON | CollisionFlags.MAP_TYPE_MOVER | CollisionFlags.MAP_TYPE_HORSE | CollisionFlags.MAP_TYPE_COVER | CollisionFlags.MAP_TYPE_VEHICLE
include = CollisionFlags(0)
for n in 'VEHICLE_NON_BVH_TYPE VEHICLE_BVH_TYPE BOX_VEHICLE_TYPE PED_TYPE RAGDOLL_TYPE HORSE_TYPE HORSE_RAGDOLL_TYPE OBJECT_TYPE PLANT_TYPE PROJECTILE_TYPE EXPLOSION_TYPE FORKLIFT_FORKS_TYPE WEAPON_TEST CAMERA_TEST AI_TEST SCRIPT_TEST WHEEL_TEST GLASS_TYPE'.split(): include |= CollisionFlags[n]

def fill(b, lo, hi):
    lo, hi = np.array(lo, float), np.array(hi, float); c, e = (lo + hi) / 2, hi - lo
    b.bb_min, b.bb_max, b.centroid, b.cg = Vector(lo), Vector(hi), Vector(c), Vector(c)
    b.radius_around_centroid = float(np.linalg.norm(e) / 2); b.volume = float(e.prod())
    b.inertia = Vector([(e[1]**2 + e[2]**2) / 12, (e[0]**2 + e[2]**2) / 12, (e[0]**2 + e[1]**2) / 12]); return e
def solid(material, lo, hi):
    lo, hi = np.array(lo, float), np.array(hi, float); c = (lo + hi) / 2; b = AssetBoundBox(); e = fill(b, lo - c, hi - c); b.composite_transform = Matrix([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [*map(float, c), 1]]); b.margin = float(min(.04, e.min() / 8))
    b.material = CollisionMaterial(material, 0, 0, 0, 0, CollisionMaterialFlags(0))
    b.composite_collision_type_flags, b.composite_collision_include_flags = mapflags, include
    return b

archetypes = []
def save(name, mesh, solids):
    P = np.array([v[0] for part in mesh.parts.values() for v in part[0]]); lo, hi = P.min(0), P.max(0)
    comp = AssetBoundComposite(); comp.children = [solid(*s) for s in solids]
    fill(comp, np.min([s[1] for s in solids], 0), np.max([s[2] for s in solids], 0)); comp.volume = sum(c.volume for c in comp.children)
    dtype = np.dtype([STANDARD_VERTEX_ATTR_DTYPES[a] if len(STANDARD_VERTEX_ATTR_DTYPES[a]) == 3 else a for a in ('Position', 'Normal', 'Colour0', 'TexCoord0')])
    shaders, geoms, textures = [], [], {}
    for i, (mat, (verts, idx)) in enumerate(mesh.parts.items()):
        buf = np.zeros(len(verts), dtype); buf['Position'] = [v[0] for v in verts]; buf['Normal'] = [v[1] for v in verts]; buf['Colour0'] = 255; buf['TexCoord0'] = [v[2] for v in verts]
        geoms.append(Geometry(VertexDataType.DEFAULT, buf, np.array(idx, np.uint32), np.array([], np.uint32), i))
        shaders.append(ShaderInst('default', 'default.sps', RenderBucket.OPAQUE, [ShaderParameter('DiffuseSampler', mat), ShaderParameter('matMaterialColorScale', Vector((1, 0, 0, 1))), ShaderParameter('HardAlphaBlend', Vector((1, 0, 0, 0))), ShaderParameter('useTessellation', Vector((0, 0, 0, 0))), ShaderParameter('wetnessMultiplier', Vector((1, 0, 0, 0))), ShaderParameter('globalAnimUV1', Vector((0, 1, 0, 0))), ShaderParameter('globalAnimUV0', Vector((1, 0, 0, 0)))]))
        textures[mat] = EmbeddedTexture(mat, 256, 256, None)
    d = AssetDrawable(name=name, bounds=comp, shader_group=ShaderGroup(shaders, textures), models={LodLevel.HIGH: [Model(0, geoms, RenderMask.ALL, False, 0, 0)]}, lod_thresholds={l: 9998.0 for l in LodLevel})
    CWProviderG8().save_asset(d, OUT, name)
    c = (lo + hi) / 2
    archetypes.append(Archetype(name=name, type=ArchetypeType.BASE, flags=32, lod_dist=400.0, special_attribute=0, hd_texture_dist=60.0, texture_dictionary='', clip_dictionary='', drawable_dictionary='', physics_dictionary=name, bb_min=Vector(lo), bb_max=Vector(hi), bs_center=Vector(c), bs_radius=float(np.linalg.norm(hi - lo) / 2), asset_name=name, asset_type=ArchetypeAssetType.DRAWABLE, extensions=[]))
    np.savez(OUT / (name + '.npz'), **{m: np.array([p[0][i][0] for i in p[1]]) for m, p in mesh.parts.items()})
    print(name, lo.round(2), hi.round(2), {m: len(p[1]) // 3 for m, p in mesh.parts.items()})

texture(METAL, (128, 131, 133), 26, 10); texture(BLACK, (26, 27, 29), 6, 4); texture(CONCRETE, (134, 130, 122), 40, 22)
# Mast: Ursprung auf Fahrbahnhöhe, reicht 3 m in den Boden
m = Mesh(); m.box(CONCRETE, (-.45, -.45, -3), (.45, .45, .9)); m.box(METAL, (-.4, -.4, .9), (.4, .4, .95)); m.tube(METAL, 0, 0, .95, 8.75, .27)
for z in (7.15, 8.45): m.tube(METAL, 0, 0, z, z + .12, .4)
for a in range(4): # Rippen am Fuß
    c, s = round(math.cos(a * math.pi / 2)), round(math.sin(a * math.pi / 2)); m.bar(METAL, (c * .3, s * .3, .95), (c * .3, s * .3, 1.3), .12 if c else .03, .03 if c else .12, (0, 1, 0))
save('rp_sign_post', m, [(1, (-.45, -.45, -3), (.45, .45, .95)), (METALC := 60, (-.24, -.24, .95), (.24, .24, 8.75))])
# Traverse: 14 m ab dem Mast, zwei davon überlappen hinter der Tafel
m = Mesh(); L = 14.0
for y in (-.4, .4):
    for z in (-.55, .55): m.bar(METAL, (0, y, z), (L, y, z), .12, .12)
n = 10; step = L / n
for i in range(n + 1):
    x = min(max(i * step, .03), L - .03)
    for y in (-.4, .4): m.bar(METAL, (x, y, -.5), (x, y, .5), .07, .07, (0, 1, 0))
    for z in (-.55, .55): m.bar(METAL, (x, -.35, z), (x, .35, z), .07, .07)
    if i < n:
        up = 1 if i % 2 else -1
        for y in (-.4, .4): m.bar(METAL, (i * step, y, -.5 * up), ((i + 1) * step, y, .5 * up), .06, .06)
save('rp_sign_beam', m, [(METALC, (0, -.46, -.61), (L, .46, .61))])
# Tafel: Ursprung unten in der Mitte der Vorderseite, der Bildschirm ist 10 x 3,125 m
m = Mesh(); W, H = 5.0, 3.125
m.box(BLACK, (-W - .15, 0, -.15), (W + .15, .35, H + .15))
m.box(BLACK, (-W - .15, -.14, -.15), (W + .15, 0, -.02)); m.box(BLACK, (-W - .15, -.45, H + .03), (W + .15, 0, H + .15))
for x in (-W - .15, W + .02): m.box(BLACK, (x, -.2, -.02), (x + .13, 0, H + .03))
for x in (-4.2, -1.4, 1.4, 4.2): m.bar(METAL, (x, .4, 0), (x, .4, H), .12, .1, (0, 1, 0))
save('rp_sign_board', m, [(METALC, (-W - .15, -.1, -.15), (W + .15, .45, H + .15))])
t = AssetMapTypes(); t.name = 'rp_signs'; t.archetypes = archetypes; CWProviderG8().save_asset(t, OUT, 'rp_signs')
