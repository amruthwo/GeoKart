"""Builds one car: blender -b -P tools/make_cars.py -- game/cars/fwon.glb

Each car exaggerates what people recognize about the real one: its stance, its face and its
tail lights. There are no names or badges from real makers.

Blender axes: +Y is the nose, +Z is up. The glTF exporter turns +Y into Godot's -Z (forward).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic=0.0, rough=0.5, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    if glow:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


PAINT = material("Paint", (0.80, 0.05, 0.04), 0.2, 0.28)
TRIM = material("Trim", (0.03, 0.03, 0.04), 0.0, 0.7)
GLASS = material("Glass", (0.04, 0.09, 0.14), 0.4, 0.08)
CHROME = material("Chrome", (0.82, 0.85, 0.9), 0.35, 0.2)
LAMP = material("HeadLamp", (1.0, 0.93, 0.75), glow=2.0)
TAIL = material("TailLamp", (1.0, 0.03, 0.02), glow=1.5)
GLOSS = material("Gloss", (0.012, 0.013, 0.018), 0.3, 0.15)
AMBER = material("Amber", (1.0, 0.35, 0.02), glow=0.8)
SILVER = material("Silver", (0.55, 0.57, 0.6), 0.3, 0.4)
RUBBER = material("Rubber", (0.015, 0.015, 0.018), 0.0, 0.9)


def finish(obj, mat, bevel):
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = "ANGLE"
    for p in obj.data.polygons:
        p.use_smooth = True
    n = obj.modifiers.new("Normals", "WEIGHTED_NORMAL")
    n.keep_sharp = True
    return obj


def prism(name, mat, profile, half_width, top_inset=0.0, bevel=0.05, x=0.0):
    """Extrudes a side profile [(y, z)] across the car, optionally narrowing toward the top."""
    zs = [z for _, z in profile]
    low, span = min(zs), max(zs) - min(zs)
    bm = bmesh.new()
    sides = []
    for s in (-1, 1):
        sides.append([bm.verts.new((x + s * (half_width - top_inset * (z - low) / span), y, z)) for y, z in profile])
    bm.faces.new(sides[0])
    bm.faces.new(reversed(sides[1]))
    for i in range(len(profile)):
        j = (i + 1) % len(profile)
        bm.faces.new((sides[0][j], sides[0][i], sides[1][i], sides[1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, mat, bevel)


def box(name, mat, size, at, bevel=0.03):
    (w, l, h), (x, y, z) = size, at
    p = [(y - l / 2, z - h / 2), (y + l / 2, z - h / 2), (y + l / 2, z + h / 2), (y - l / 2, z + h / 2)]
    return prism(name, mat, p, w / 2, bevel=bevel, x=x)


def wheel_cylinder(name, mat, radius, width, at, bevel):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=radius, depth=width, location=at, rotation=(0, math.pi / 2, 0))
    obj = bpy.context.object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(obj, mat, bevel)


KIND = sys.argv[-1].split("/")[-1].split(".")[0]
FRONT, REAR = 1.10, -1.08   # axles
SHELL = []                  # what lights, windows and trim are wrapped onto


def curve(points, rounds=2):
    """A profile [(y, z)] as a function, with its corners cut round."""
    p = [tuple(map(float, q)) for q in points]
    for _ in range(rounds):
        out = [p[0]]
        for a, b in zip(p, p[1:]):
            out += [(a[0] * 0.8 + b[0] * 0.2, a[1] * 0.8 + b[1] * 0.2), (a[0] * 0.2 + b[0] * 0.8, a[1] * 0.2 + b[1] * 0.8)]
        p = out + [p[-1]]
    ys = [q[0] for q in p]

    def at(y):
        if y <= ys[0]:
            return p[0][1]
        for a, b in zip(p, p[1:]):
            if y <= b[0]:
                return a[1] + (b[1] - a[1]) * (y - a[0]) / max(b[0] - a[0], 1e-6)
        return p[-1][1]
    at.stops = ys
    return at


def surface(name, bm, mat, flat=0.6):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.001)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < flat
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return finish(obj, mat, 0)


def loft(name, mat, stations, half_ring):
    """Skins cross-sections. half_ring(y) gives [(x, z)] from the bottom edge up to the middle."""
    bm = bmesh.new()
    rings = []
    for y in stations:
        half = half_ring(y)
        whole = half + [(-x, z) for x, z in reversed(half[:-1])]
        rings.append([bm.verts.new((x, y, z)) for x, z in whole])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    obj = surface(name, bm, mat)
    SHELL.append(obj)
    return obj


def steps(low, high, extra):
    ys = {round(low + (high - low) * k / 16, 4) for k in range(17)} | {round(e, 4) for e in extra if low <= e <= high}
    out = []
    for y in sorted(ys):
        if not out or y - out[-1] > 0.012:
            out.append(y)
    out[-1] = high
    return out


def hull(tail, nose, bottom, top, wide=0.90, radius=0.47, square=2.2, bed=None, corner=0.17, drop=0.10, hips=0.03):
    """The lower body, with wheel arches. square: 2 is a round arch, 5 nearly a box."""
    top = curve(top)

    def bulge(y):
        # 0 along the car, 1 at its very ends.
        t = max((y - (nose - 0.34)) / 0.34, ((tail + 0.30) - y) / 0.30, 0.0)
        return 1 - math.sqrt(max(1 - min(t, 1.0) ** 2, 0.0))

    def arch(y):
        for c in (FRONT, REAR):
            d = abs(y - c) / radius
            if d < 1:
                return 0.40 + radius * (1 - d ** square) ** (1 / square)
        return -1.0

    def ring(y):
        b = bulge(y)
        w = wide * (1 - corner * b)
        w += hips * max(1 - abs(y - REAR) / 0.6, 1 - abs(y - FRONT) / 0.6, 0.0)
        low, high = bottom + 0.05 * b, top(y) - drop * b
        tall = high - low
        up = arch(y)
        p = [(0.90, low), (0.985, low + 0.07), (1.0, low + 0.45 * tall), (0.99, low + 0.70 * tall), (0.955, high - 0.055), (0.89, high - 0.008), (0.82, high)]
        out = [(x * w, max(z, up)) for x, z in p]
        inner = bed[2] if bed and bed[0] < y < bed[1] else high
        crown = 0.0 if inner < high else 0.025
        return out + [(0.79 * w, inner), (0.4 * w, inner + crown), (0.0, inner + crown * 1.2)]

    extra = list(top.stops)
    for c in (FRONT, REAR):
        extra += [c + radius * math.sin(a * math.pi / 14) for a in range(-7, 8)] + [c - radius - 0.012, c + radius + 0.012]
    extra += [nose - e for e in (0.0, 0.015, 0.05, 0.11, 0.2, 0.34)] + [tail + e for e in (0.0, 0.015, 0.05, 0.11, 0.2, 0.3)]
    if bed:
        extra += [bed[0] - 0.013, bed[0] + 0.013, bed[1] - 0.013, bed[1] + 0.013]
    return loft("Hull", PAINT, steps(tail, nose, extra), ring)


def cabin(top, base, low=0.80, high=0.64):
    """The part with the windows. Its sides lean in from half width `low` to `high` at the roof."""
    peak = max(z for _, z in top)
    top = curve(top)

    def ring(y):
        t = max(top(y), base + 0.002)

        def w(z):
            return low - (low - high) * (z - base) / (peak - base)
        out = [(w(base), base)]
        for f in (0.35, 0.7):
            z = base + (t - base) * f
            out.append((w(z), z))
        r = min(0.09, (t - base) * 0.3)
        return out + [(w(t - r), t - r), (w(t) - r * 0.35, t - r * 0.25), (w(t) - r * 1.1, t), (0.35, t + 0.012), (0.0, t + 0.016)]
    return loft("Cabin", PAINT, steps(top.stops[0], top.stops[-1], top.stops), ring)


_trees = []


def hit(origin, way):
    if not _trees:
        for o in SHELL:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            _trees.append(BVHTree.FromBMesh(bm))
            bm.free()
    best = None
    for tree in _trees:
        at, normal, _, far = tree.ray_cast(origin, way)
        if at is not None and (best is None or far < best[2]):
            best = (at, normal, far)
    return best


VIEWS = {
    "front": (lambda u, v: Vector((u, 6, v)), Vector((0, -1, 0))),
    "rear": (lambda u, v: Vector((u, -6, v)), Vector((0, 1, 0))),
    "right": (lambda u, v: Vector((6, u, v)), Vector((-1, 0, 0))),
    "left": (lambda u, v: Vector((-6, u, v)), Vector((1, 0, 0))),
    "top": (lambda u, v: Vector((u, v, 6)), Vector((0, 0, -1))),
}


def wrap(mat, view, flat, lift=0.018, grid=0.11):
    """Presses a flat shape, already in a bmesh as (u, v, 0), onto the car from one side."""
    for axis in (0, 1):
        for k in range(-20, 21):
            normal = Vector((1, 0, 0)) if axis == 0 else Vector((0, 1, 0))
            bmesh.ops.bisect_plane(flat, geom=flat.verts[:] + flat.edges[:] + flat.faces[:], plane_co=normal * k * grid, plane_no=normal, dist=0.002)
    start, way = VIEWS[view]
    normals = {}
    lost = []
    for v in flat.verts:
        found = hit(start(v.co.x, v.co.y), way)
        if found is None:
            lost.append(v)
            continue
        at, normal, _ = found
        if normal.dot(way) > 0:
            normal = -normal
        # Lean back toward the viewer so patches on edges stay proud of the body.
        normal = (normal - way * 0.6).normalized()
        v.co = at + normal * lift
        normals[v] = normal
    bmesh.ops.delete(flat, geom=lost, context="VERTS")
    # Drop what would smear along surfaces seen edge-on.
    smeared = [f for f in flat.faces if mat is not GLASS and max(v.co.dot(way) for v in f.verts) - min(v.co.dot(way) for v in f.verts) > 0.24]
    bmesh.ops.delete(flat, geom=smeared, context="FACES")
    rim = [e for e in flat.edges if len(e.link_faces) == 1]
    grown = bmesh.ops.extrude_edge_only(flat, edges=rim)["geom"]
    for v in [g for g in grown if isinstance(g, bmesh.types.BMVert)]:
        v.co += way * (lift + 0.03)
    return surface("Wrap", flat, mat, 0.9)


def shape(mat, view, points, both=False, lift=0.018):
    out = []
    for side in ((1, -1) if both else (1,)):
        bm = bmesh.new()
        flat = [Vector((u * side, v, 0)) for u, v in points]
        corners = [bm.verts.new(p) for p in flat]
        for tri in tessellate_polygon([flat]):
            bm.faces.new([corners[k] for k in tri])
        out.append(wrap(mat, view, bm, lift))
    return out


def sides(mat, points, lift=0.018):
    """A shape on both flanks, given as (y, z)."""
    return shape(mat, "right", points, lift=lift) + shape(mat, "left", points, lift=lift)


def rect(x0, z0, x1, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def disc(mat, view, x, z, r, both=True, lift=0.03):
    return shape(mat, view, [(x + r * math.cos(k * math.tau / 14), z + r * math.sin(k * math.tau / 14)) for k in range(14)], both, lift)


def cladding(mat, radius=0.47, square=2.2, thick=0.09):
    """Bands around the wheel arches."""
    out = []
    for view in ("right", "left"):
        for c in (FRONT, REAR):
            bm = bmesh.new()
            rows = []
            for k in range(17):
                a = -0.12 + (math.pi + 0.24) * k / 16
                co, si = math.cos(a), math.sin(a)
                r = 1 / (abs(co) ** square + abs(si) ** square) ** (1 / square)
                rows.append([bm.verts.new((c + co * r * (radius + e), 0.40 + si * r * (radius + e), 0)) for e in (0.006, thick)])
            for p, q in zip(rows, rows[1:]):
                bm.faces.new((p[0], p[1], q[1], q[0]))
            out.append(wrap(mat, view, bm, 0.03, 0.5))
    return out


def letters(words, at, size, mat, turn):
    bpy.ops.object.text_add(location=at, rotation=turn)
    t = bpy.context.object
    t.data.body = words
    t.data.size = size
    t.data.align_x = "CENTER"
    t.data.align_y = "CENTER"
    t.data.resolution_u = 2
    t.data.extrude = 0.004
    t.data.font = bpy.data.fonts.load(str(__import__("pathlib").Path(__file__).resolve().parent.parent / "game/fonts/Bangers-Regular.ttf"))
    bpy.ops.object.convert(target="MESH")
    return finish(bpy.context.object, mat, 0)


def plate(words, z, y=-1.90):
    return [box("Plate", SILVER, (0.52, 0.03, 0.19), (0, y, z), 0.0), letters(words, (0, y - 0.02, z), 0.155, TRIM, (math.pi / 2, 0, 0))]


def bumpers(mat, front=0.46, rear=0.48, tall=0.18, wide=1.62, nose=1.80, tail=-1.83):
    return [box("BumperF", mat, (wide, 0.22, tall), (0, nose, front), 0.06), box("BumperR", mat, (wide, 0.20, tall), (0, tail, rear), 0.06)]


def mirrors(z, y=0.62, x=0.92, mat=PAINT):
    return [box("Mirror", mat, (0.20, 0.13, 0.16), (s * x, y, z), 0.04) for s in (-1, 1)]


R, STYLE = 0.40, "five"   # wheel radius and rim
body = []
if KIND == "fwon":        # full-size truck: slab sides, a wall of grille, lamps that clamp around it
    R, STYLE = 0.46, "six"
    hull(-1.85, 1.84, 0.46, [(-1.85, 1.20), (0.5, 1.22), (1.5, 1.25), (1.84, 1.20)], 0.93, 0.53, 2.6, (-1.74, -0.60, 0.84), 0.08, 0.06)
    cabin([(-0.62, 1.86), (0.30, 1.90), (0.98, 1.20)], 1.16, 0.86, 0.72)
    body += shape(CHROME, "front", rect(-0.60, 0.62, 0.60, 1.14)) + shape(TRIM, "front", rect(-0.53, 0.67, 0.53, 1.09), lift=0.03)
    for z in (0.79, 0.95):
        body += shape(CHROME, "front", rect(-0.56, z - 0.03, 0.56, z + 0.03), lift=0.05)
    body += shape(TRIM, "front", rect(0.62, 0.68, 0.87, 1.12), True)
    body += shape(LAMP, "front", [(0.62, 0.66), (0.88, 0.66), (0.88, 1.14), (0.62, 1.14), (0.62, 1.06), (0.80, 1.06), (0.80, 0.74), (0.62, 0.74)], True, 0.035)
    body += shape(LAMP, "front", rect(0.64, 0.84, 0.75, 0.98), True, 0.035)
    body += shape(GLASS, "front", [(-0.68, 1.29), (0.68, 1.29), (0.60, 1.81), (-0.60, 1.81)]) + shape(GLASS, "rear", rect(-0.56, 1.36, 0.56, 1.74))
    # The front window dips toward the mirror.
    body += sides(GLASS, [(-0.52, 1.36), (0.20, 1.36), (0.34, 1.27), (0.80, 1.27), (0.36, 1.76), (-0.50, 1.76)]) + sides(PAINT, rect(0.02, 1.26, 0.10, 1.78), 0.03)
    body += shape(TRIM, "rear", rect(0.64, 0.68, 0.92, 1.17), True) + shape(TAIL, "rear", rect(0.68, 0.72, 0.90, 1.13), True, 0.035) + shape(LAMP, "rear", rect(0.72, 0.84, 0.86, 0.92), True, 0.05) + shape(PAINT, "rear", rect(-0.58, 0.74, 0.58, 1.08), lift=0.03)
    body += letters("FIDDY", (0, -1.89, 0.96), 0.24, TRIM, (math.pi / 2, 0, 0)),
    body += bumpers(CHROME, 0.50, 0.52, 0.22, 1.78) + cladding(TRIM, 0.53, 2.6, 0.06) + mirrors(1.38, 0.72, 0.99, CHROME) + plate("F1FTY", 0.53, -1.95)
    body += [box("Bulge", PAINT, (0.7, 0.8, 0.07), (0, 1.36, 1.26), 0.03)]
elif KIND == "rodeo":     # the other truck: split lamps, square arches, a bar right across the face
    R, STYLE = 0.46, "block"
    hull(-1.85, 1.86, 0.48, [(-1.85, 1.24), (0.5, 1.25), (1.4, 1.30), (1.86, 1.28)], 0.93, 0.54, 5.0, (-1.74, -0.60, 0.86), 0.06, 0.05)
    cabin([(-0.62, 1.84), (0.26, 1.88), (0.94, 1.24)], 1.18, 0.86, 0.73)
    body += shape(TRIM, "front", rect(-0.66, 0.58, 0.66, 1.16))
    body += shape(CHROME, "front", rect(-0.88, 0.92, 0.88, 1.04), lift=0.05) + shape(CHROME, "front", rect(-0.66, 0.72, 0.66, 0.77), lift=0.035)
    body += shape(LAMP, "front", [(0.46, 1.09), (0.89, 1.07), (0.89, 1.16), (0.46, 1.16)], True, 0.04)
    body += shape(TRIM, "front", rect(0.68, 0.60, 0.89, 0.88), True) + shape(LAMP, "front", rect(0.71, 0.64, 0.87, 0.73), True, 0.04) + shape(LAMP, "front", rect(0.71, 0.76, 0.87, 0.85), True, 0.04)
    body += shape(GLASS, "front", [(-0.68, 1.35), (0.68, 1.35), (0.61, 1.80), (-0.61, 1.80)]) + shape(GLASS, "rear", rect(-0.56, 1.38, 0.56, 1.72))
    body += sides(GLASS, [(-0.52, 1.36), (0.74, 1.34), (0.32, 1.75), (-0.50, 1.75)]) + sides(PAINT, rect(0.02, 1.32, 0.10, 1.77), 0.03)
    body += shape(TAIL, "rear", [(0.70, 0.70), (0.90, 0.70), (0.90, 1.17), (0.64, 1.17), (0.64, 1.04), (0.70, 1.0)], True) + shape(LAMP, "rear", rect(0.74, 0.86, 0.88, 0.94), True, 0.035)
    body += letters("RODEO", (0, -1.885, 0.98), 0.26, TRIM, (math.pi / 2, 0, 0)),
    body += bumpers(CHROME, 0.50, 0.54, 0.22, 1.78, 1.82) + cladding(PAINT, 0.54, 5.0, 0.11) + mirrors(1.42, 0.70, 0.99, TRIM) + plate("YEEHAW", 0.55, -1.95)
    body += [box("Roll", TRIM, (1.5, 0.10, 0.10), (0, -0.80, 1.62), 0.03)] + [box("RollLeg", TRIM, (0.10, 0.10, 0.5), (s * 0.70, -0.80, 1.38), 0.03) for s in (-1, 1)] + [box("Spot", LAMP, (0.20, 0.10, 0.14), (x, -0.76, 1.74), 0.03) for x in (-0.45, -0.15, 0.15, 0.45)]
elif KIND == "searvee":   # family SUV: tall tail lights climbing the back pillars
    R, STYLE = 0.42, "five"
    hull(-1.78, 1.82, 0.42, [(-1.78, 1.10), (0.6, 1.14), (1.3, 1.10), (1.82, 0.99)], 0.90, 0.48, 2.3)
    cabin([(-1.72, 1.20), (-1.52, 1.68), (-0.3, 1.80), (0.28, 1.74), (1.02, 1.10)], 1.06, 0.83, 0.66)
    body += shape(TRIM, "front", [(-0.60, 0.92), (-0.50, 0.60), (0.50, 0.60), (0.60, 0.92)]) + shape(CHROME, "front", rect(-0.62, 0.89, 0.62, 0.94), lift=0.035)
    for z in (0.68, 0.76, 0.84):
        body += shape(SILVER, "front", rect(-0.48, z - 0.012, 0.48, z + 0.012), lift=0.03)
    body += shape(LAMP, "front", [(0.60, 0.84), (0.84, 0.88), (0.86, 0.99), (0.56, 0.94)], True, 0.03)
    body += shape(GLASS, "front", [(-0.66, 1.19), (0.66, 1.19), (0.55, 1.68), (-0.55, 1.68)]) + shape(GLASS, "rear", [(-0.52, 1.22), (0.52, 1.22), (0.46, 1.60), (-0.46, 1.60)])
    body += sides(GLASS, [(-1.40, 1.24), (0.84, 1.20), (0.34, 1.65), (-0.3, 1.70), (-1.26, 1.62)]) + sides(PAINT, rect(-0.16, 1.18, -0.08, 1.72), 0.03) + sides(PAINT, [(-0.98, 1.18), (-0.88, 1.18), (-0.94, 1.70), (-1.04, 1.70)], 0.03)
    body += shape(TAIL, "rear", [(0.40, 0.98), (0.88, 0.98), (0.80, 1.20), (0.66, 1.66), (0.54, 1.66), (0.60, 1.10), (0.40, 1.08)], True, 0.03)
    body += cladding(TRIM, 0.48, 2.3, 0.07) + bumpers(TRIM) + mirrors(1.26, 0.72) + plate("SEE ARR", 0.80, -1.83)
    body += [box("Rail", CHROME, (0.06, 1.5, 0.06), (s * 0.54, -0.5, 1.765), 0.02) for s in (-1, 1)] + [box("Lip", PAINT, (1.16, 0.26, 0.06), (0, -1.58, 1.70), 0.025)]
elif KIND == "ravioli":   # rugged SUV: squared everything, black floating roof, stacked trapezoid face
    R, STYLE = 0.44, "six"
    hull(-1.76, 1.80, 0.46, [(-1.76, 1.12), (0.5, 1.14), (1.35, 1.12), (1.80, 1.04)], 0.90, 0.51, 5.5, None, 0.10, 0.06)
    cabin([(-1.72, 1.16), (-1.50, 1.66), (-0.4, 1.78), (0.30, 1.74), (0.92, 1.12)], 1.08, 0.83, 0.68)
    body += shape(TRIM, "front", [(-0.40, 1.00), (-0.54, 0.80), (0.54, 0.80), (0.40, 1.00)]) + shape(TRIM, "front", [(-0.54, 0.78), (-0.72, 0.52), (0.72, 0.52), (0.54, 0.78)]) + shape(SILVER, "front", rect(-0.56, 0.76, 0.56, 0.82), lift=0.035)
    body += shape(TRIM, "front", [(0.46, 0.80), (0.87, 0.78), (0.87, 1.03), (0.40, 1.00)], True) + shape(LAMP, "front", [(0.50, 0.92), (0.87, 0.90), (0.87, 1.02), (0.45, 0.99)], True, 0.035) + shape(AMBER, "front", rect(0.76, 0.80, 0.86, 0.87), True, 0.035)
    body += shape(GLASS, "front", [(-0.66, 1.20), (0.66, 1.20), (0.57, 1.68), (-0.57, 1.68)]) + shape(GLASS, "rear", [(-0.62, 1.20), (0.62, 1.20), (0.54, 1.58), (-0.54, 1.58)])
    body += sides(GLASS, [(-1.02, 1.21), (0.76, 1.19), (0.34, 1.64), (-0.4, 1.68), (-0.96, 1.64)]) + sides(TRIM, rect(-0.14, 1.17, -0.06, 1.70), 0.03)
    body += sides(GLASS, [(-1.48, 1.32), (-1.14, 1.21), (-1.08, 1.62), (-1.38, 1.58)])
    body += shape(GLOSS, "top", [(-0.62, -1.46), (0.62, -1.46), (0.64, 0.26), (-0.64, 0.26)], lift=0.03)
    body += shape(TRIM, "rear", [(-0.88, 0.88), (0.88, 0.88), (0.88, 1.10), (-0.88, 1.10)]) + shape(TAIL, "rear", [(0.36, 1.00), (0.52, 0.90), (0.88, 0.90), (0.88, 1.08), (0.36, 1.08)], True, 0.035)
    body += cladding(TRIM, 0.51, 5.5, 0.13) + bumpers(TRIM, 0.48, 0.52, 0.24, 1.7) + mirrors(1.27, 0.68, 0.93, GLOSS) + plate("STUFFED", 0.73, -1.80) + sides(TRIM, rect(-0.52, 0.48, 0.52, 0.66))
    body += [box("Rail", TRIM, (0.08, 1.6, 0.08), (s * 0.56, -0.55, 1.755), 0.02) for s in (-1, 1)] + [box("Skid", SILVER, (0.8, 0.10, 0.16), (0, 1.88, 0.42), 0.03)]
elif KIND == "cruller":   # honest little sedan: swept J lamps above a big wide mouth
    R, STYLE = 0.39, "ten"
    hull(-1.80, 1.82, 0.33, [(-1.80, 1.00), (-1.1, 1.05), (0.6, 1.02), (1.3, 0.95), (1.82, 0.76)], 0.88, 0.45, 2.1, None, 0.24, 0.10)
    cabin([(-1.32, 1.02), (-0.72, 1.45), (-0.1, 1.50), (0.22, 1.45), (1.02, 0.98)], 0.96, 0.80, 0.58)
    body += shape(TRIM, "front", [(-0.72, 0.42), (0.72, 0.42), (0.56, 0.66), (-0.56, 0.66)]) + shape(TRIM, "front", rect(-0.5, 0.71, 0.5, 0.745))
    for z in (0.48, 0.54, 0.60):
        body += shape(SILVER, "front", rect(-0.52, z - 0.01, 0.52, z + 0.01), lift=0.03)
    body += shape(LAMP, "front", [(0.46, 0.68), (0.60, 0.68), (0.80, 0.62), (0.86, 0.80), (0.74, 0.83), (0.44, 0.75)], True, 0.03)
    body += shape(GLASS, "front", [(-0.64, 1.07), (0.64, 1.07), (0.50, 1.43), (-0.50, 1.43)]) + shape(GLASS, "rear", [(-0.60, 1.10), (0.60, 1.10), (0.48, 1.42), (-0.48, 1.42)])
    body += sides(GLASS, [(-1.0, 1.10), (0.80, 1.07), (0.22, 1.38), (-0.1, 1.42), (-0.68, 1.38)]) + sides(PAINT, rect(-0.14, 1.06, -0.07, 1.45), 0.03)
    body += shape(TRIM, "rear", rect(-0.5, 0.81, 0.5, 0.86)) + shape(TAIL, "rear", [(0.36, 0.80), (0.86, 0.70), (0.88, 0.90), (0.36, 0.89)], True, 0.03)
    body += bumpers(PAINT, 0.40, 0.44, 0.16, 1.5) + mirrors(1.12, 0.74, 0.88) + plate("DONUT", 0.64, -1.83)
    # A doughnut on the roof, as if delivering.
    bpy.ops.mesh.primitive_torus_add(major_radius=0.24, minor_radius=0.11, major_segments=20, minor_segments=8, location=(0, -0.18, 1.62))
    body.append(finish(bpy.context.object, material("Dough", (0.62, 0.30, 0.09), 0.0, 0.7), 0))
    bpy.ops.mesh.primitive_torus_add(major_radius=0.24, minor_radius=0.095, major_segments=20, minor_segments=8, location=(0, -0.18, 1.655))
    body.append(finish(bpy.context.object, material("Icing", (0.95, 0.30, 0.50), 0.0, 0.3), 0))
elif KIND == "sivvy":     # low sporty hatch: slim eyes, C tail lights, a silly big wing
    R, STYLE = 0.41, "ten"
    hull(-1.78, 1.84, 0.31, [(-1.78, 1.02), (0.6, 0.99), (1.35, 0.90), (1.84, 0.74)], 0.90, 0.46, 2.1, None, 0.18, 0.08, 0.06)
    cabin([(-1.66, 1.02), (-0.82, 1.40), (-0.15, 1.46), (0.20, 1.41), (1.10, 0.94)], 0.93, 0.81, 0.58)
    body += shape(TRIM, "front", rect(-0.62, 0.66, 0.62, 0.73)) + shape(TRIM, "front", [(-0.62, 0.38), (0.62, 0.38), (0.56, 0.59), (-0.56, 0.59)]) + shape(TRIM, "front", [(0.70, 0.40), (0.86, 0.46), (0.86, 0.60), (0.74, 0.58)], True)
    body += shape(LAMP, "front", [(0.50, 0.67), (0.86, 0.67), (0.86, 0.79), (0.50, 0.75)], True, 0.035)
    body += shape(GLASS, "front", [(-0.66, 1.03), (0.66, 1.03), (0.51, 1.39), (-0.51, 1.39)]) + shape(GLASS, "rear", [(-0.60, 1.10), (0.60, 1.10), (0.48, 1.39), (-0.48, 1.39)])
    body += sides(GLASS, [(-1.24, 1.12), (0.84, 1.03), (0.22, 1.34), (-0.15, 1.38), (-0.78, 1.34)]) + sides(TRIM, rect(-0.16, 1.02, -0.09, 1.42), 0.03)
    body += shape(TAIL, "rear", [(0.46, 0.76), (0.88, 0.76), (0.88, 0.95), (0.46, 0.95), (0.46, 0.89), (0.78, 0.89), (0.78, 0.82), (0.46, 0.82)], True, 0.035)
    body += [box("Wing", PAINT, (1.72, 0.36, 0.06), (0, -1.66, 1.44), 0.025)] + [box("End", TRIM, (0.05, 0.42, 0.20), (s * 0.86, -1.66, 1.44), 0.02) for s in (-1, 1)] + [box("Post", TRIM, (0.07, 0.18, 0.42), (s * 0.5, -1.60, 1.22), 0.0) for s in (-1, 1)]
    body += [box("Splitter", TRIM, (1.60, 0.30, 0.05), (0, 1.78, 0.32), 0.02), box("Diffuser", TRIM, (1.2, 0.2, 0.18), (0, -1.76, 0.40), 0.02), box("Scoop", TRIM, (0.44, 0.26, 0.05), (0, 1.36, 0.93), 0.02)]
    body += [box("Pipe", CHROME, (0.13, 0.12, 0.13), (x, -1.88, 0.40), 0.045) for x in (-0.17, 0.0, 0.17)] + mirrors(1.08, 0.80, 0.90, TRIM) + plate("VROOM", 0.63, -1.81)
elif KIND == "why":       # electric egg: one smooth arch, a glass roof, and no mouth at all
    R, STYLE = 0.43, "aero"
    hull(-1.80, 1.80, 0.38, [(-1.80, 1.10), (0.5, 1.10), (1.2, 1.02), (1.80, 0.78)], 0.90, 0.48, 2.0, None, 0.30, 0.16)
    cabin([(-1.72, 1.14), (-1.1, 1.52), (-0.3, 1.70), (0.20, 1.64), (0.75, 1.36), (1.32, 0.98)], 0.98, 0.82, 0.58)
    body += shape(GLOSS, "front", [(-0.52, 0.42), (0.52, 0.42), (0.44, 0.52), (-0.44, 0.52)])
    body += shape(LAMP, "front", [(0.50, 0.72), (0.76, 0.66), (0.80, 0.86), (0.70, 0.92)], True, 0.03)
    body += shape(GLASS, "front", [(-0.66, 1.09), (0.66, 1.09), (0.52, 1.58), (-0.52, 1.58)]) + shape(GLASS, "top", [(-0.50, -1.30), (0.50, -1.30), (0.52, 0.34), (-0.52, 0.34)], lift=0.02) + shape(GLASS, "rear", [(-0.56, 1.20), (0.56, 1.20), (0.50, 1.50), (-0.50, 1.50)])
    body += sides(GLASS, [(-1.30, 1.20), (0.98, 1.10), (0.62, 1.32), (0.18, 1.55), (-0.3, 1.60), (-1.0, 1.46)]) + sides(GLOSS, rect(-0.14, 1.12, -0.07, 1.62), 0.03)
    body += shape(TAIL, "rear", [(0.44, 1.02), (0.84, 1.02), (0.86, 0.80), (0.56, 0.84), (0.56, 0.90), (0.76, 0.89), (0.76, 0.95), (0.44, 0.96)], True, 0.035)
    body += [box("Lip", GLOSS, (1.2, 0.18, 0.05), (0, -1.72, 1.17), 0.02), box("Skirt", TRIM, (1.5, 0.2, 0.16), (0, -1.74, 0.46), 0.03)] + mirrors(1.18, 0.86, 0.91, GLOSS) + plate("Y THO", 0.71, -1.82)
elif KIND == "camrye":    # the sharp-suited sedan: hooked lamps over a face-wide slatted mouth, black roof
    R, STYLE = 0.41, "five"
    hull(-1.84, 1.86, 0.34, [(-1.84, 1.04), (-1.1, 1.07), (0.6, 1.04), (1.35, 0.98), (1.86, 0.82)], 0.91, 0.47, 2.2, None, 0.18, 0.08, 0.05)
    cabin([(-1.46, 1.04), (-0.78, 1.46), (-0.12, 1.52), (0.20, 1.47), (1.06, 1.00)], 0.98, 0.82, 0.60)
    body += shape(TRIM, "front", [(-0.66, 0.38), (0.66, 0.38), (0.74, 0.60), (0.48, 0.70), (-0.48, 0.70), (-0.74, 0.60)])
    for z in (0.45, 0.52, 0.59):
        body += shape(CHROME, "front", rect(-0.62, z - 0.012, 0.62, z + 0.012), lift=0.032)
    body += shape(LAMP, "front", [(0.42, 0.79), (0.88, 0.84), (0.88, 0.56), (0.79, 0.58), (0.79, 0.75), (0.42, 0.73)], True, 0.035)
    body += shape(GLASS, "front", [(-0.66, 1.09), (0.66, 1.09), (0.52, 1.45), (-0.52, 1.45)]) + shape(GLASS, "rear", [(-0.62, 1.12), (0.62, 1.12), (0.50, 1.44), (-0.50, 1.44)])
    body += sides(GLASS, [(-1.12, 1.13), (0.84, 1.09), (0.20, 1.40), (-0.12, 1.44), (-0.72, 1.40)]) + sides(GLOSS, rect(-0.14, 1.08, -0.07, 1.48), 0.03)
    body += shape(GLOSS, "top", [(-0.55, -0.80), (0.55, -0.80), (0.56, 0.20), (-0.56, 0.20)], lift=0.02)
    body += shape(TRIM, "rear", rect(-0.42, 0.90, 0.42, 0.95)) + shape(TAIL, "rear", [(0.40, 0.96), (0.90, 0.96), (0.90, 0.72), (0.80, 0.72), (0.80, 0.87), (0.40, 0.88)], True, 0.035) + shape(TAIL, "rear", rect(0.52, 0.76, 0.74, 0.82), True, 0.035)
    body += [box("Lip", GLOSS, (1.5, 0.16, 0.05), (0, -1.74, 1.09), 0.02), box("Diffuser", TRIM, (1.4, 0.2, 0.18), (0, -1.80, 0.42), 0.03)] + [box("Pipe", CHROME, (0.24, 0.10, 0.10), (s * 0.52, -1.90, 0.42), 0.03) for s in (-1, 1)] + mirrors(1.14, 0.76, 0.91, GLOSS) + plate("ON RYE", 0.65, -1.87)
elif KIND == "forager":   # the outdoorsy box: huge windows, chunky rack, and a kayak
    R, STYLE = 0.43, "six"
    hull(-1.80, 1.78, 0.45, [(-1.80, 1.10), (0.6, 1.12), (1.35, 1.10), (1.78, 1.01)], 0.89, 0.49, 2.4, None, 0.12, 0.07)
    cabin([(-1.78, 1.14), (-1.64, 1.76), (0.32, 1.80), (0.98, 1.10)], 1.05, 0.83, 0.71)
    body += shape(TRIM, "front", [(-0.52, 0.80), (-0.42, 0.60), (0.42, 0.60), (0.52, 0.80), (0.44, 0.97), (-0.44, 0.97)]) + shape(CHROME, "front", [(-0.50, 0.77), (0.50, 0.77), (0.50, 0.83), (-0.50, 0.83)], lift=0.035)
    body += shape(TRIM, "front", rect(0.54, 0.76, 0.86, 0.99), True) + shape(LAMP, "front", [(0.55, 0.76), (0.86, 0.76), (0.86, 0.82), (0.63, 0.82), (0.63, 0.92), (0.86, 0.92), (0.86, 0.98), (0.55, 0.98)], True, 0.035)
    body += shape(AMBER, "front", rect(0.62, 0.52, 0.80, 0.62), True, 0.03)
    body += shape(GLASS, "front", [(-0.68, 1.17), (0.68, 1.17), (0.60, 1.72), (-0.60, 1.72)]) + shape(GLASS, "rear", [(-0.66, 1.18), (0.66, 1.18), (0.60, 1.68), (-0.60, 1.68)])
    body += sides(GLASS, [(-1.62, 1.17), (0.84, 1.16), (0.30, 1.70), (-1.52, 1.69)])
    for y in (-0.08, -0.90):
        body += sides(PAINT, rect(y - 0.04, 1.14, y + 0.04, 1.74), 0.03)
    body += shape(TAIL, "rear", [(0.44, 1.10), (0.87, 1.10), (0.87, 0.80), (0.44, 0.80), (0.44, 0.88), (0.76, 0.88), (0.76, 1.02), (0.44, 1.02)], True, 0.035)
    body += cladding(TRIM, 0.49, 2.4, 0.10) + bumpers(TRIM, 0.48, 0.50, 0.24, 1.66, 1.76, -1.80) + sides(TRIM, rect(-0.56, 0.46, 0.58, 0.66)) + mirrors(1.27, 0.72, 0.92, TRIM) + plate("CAMP", 0.70, -1.84)
    body += [box("Rail", TRIM, (0.10, 1.9, 0.10), (s * 0.60, -0.65, 1.80), 0.03) for s in (-1, 1)] + [box("Bar", CHROME, (1.36, 0.08, 0.06), (0, y, 1.86), 0.0) for y in (0.0, -1.25)]
    boat = material("Kayak", (1.0, 0.36, 0.03), 0.0, 0.4)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, location=(0.16, -0.62, 1.98))
    bpy.context.object.scale = (0.24, 1.55, 0.12)
    body.append(finish(bpy.context.object, boat, 0))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, location=(0.16, -0.70, 2.06))
    bpy.context.object.scale = (0.15, 0.40, 0.06)
    body.append(finish(bpy.context.object, TRIM, 0))
elif KIND == "sicks":     # electric hunchback: a light bar that swoops over the whole tail
    R, STYLE = 0.44, "aero"
    hull(-1.82, 1.84, 0.37, [(-1.82, 1.14), (-1.0, 1.13), (0.5, 1.04), (1.3, 0.98), (1.84, 0.78)], 0.92, 0.49, 2.2, None, 0.20, 0.12, 0.07)
    cabin([(-1.74, 1.16), (-1.05, 1.46), (-0.3, 1.58), (0.24, 1.52), (1.24, 0.98)], 0.98, 0.83, 0.59)
    body += shape(GLOSS, "front", [(-0.50, 0.71), (0.50, 0.71), (0.50, 0.75), (-0.50, 0.75)]) + shape(TRIM, "front", [(-0.80, 0.38), (0.80, 0.38), (0.62, 0.54), (-0.62, 0.54)])
    body += shape(GLOSS, "front", [(0.52, 0.66), (0.82, 0.60), (0.87, 0.84), (0.50, 0.79)], True) + shape(LAMP, "front", [(0.52, 0.74), (0.72, 0.76), (0.68, 0.62), (0.76, 0.61), (0.87, 0.84), (0.52, 0.79)], True, 0.035)
    body += shape(GLASS, "front", [(-0.66, 1.06), (0.66, 1.06), (0.52, 1.49), (-0.52, 1.49)]) + shape(GLASS, "rear", [(-0.58, 1.22), (0.58, 1.22), (0.50, 1.44), (-0.50, 1.44)])
    body += sides(GLASS, [(-1.24, 1.24), (0.92, 1.07), (0.24, 1.44), (-0.3, 1.49), (-0.96, 1.39)]) + sides(GLOSS, rect(-0.16, 1.08, -0.08, 1.52), 0.03)
    arc = [(-0.90, 0.80)] + [(x / 10, 1.05 - 0.22 * abs(x / 9) ** 3) for x in range(-9, 10)] + [(0.90, 0.80)]
    body += shape(TAIL, "rear", [(x, z - 0.075) for x, z in arc] + [(x, z) for x, z in reversed(arc)], lift=0.035)
    body += shape(GLOSS, "rear", [(-0.80, 0.42), (0.80, 0.42), (0.74, 0.74), (-0.74, 0.74)])
    body += sides(TAIL, [(-1.78, 0.90), (-1.50, 1.02), (-1.50, 1.07), (-1.78, 0.98)], 0.03) + cladding(GLOSS, 0.49, 2.2, 0.08) + sides(TRIM, [(-0.54, 0.38), (0.56, 0.38), (0.56, 0.48), (-0.54, 0.58)])
    body += [box("Lip", GLOSS, (1.24, 0.30, 0.05), (0, -1.12, 1.50), 0.02), box("Duck", PAINT, (1.56, 0.16, 0.06), (0, -1.76, 1.17), 0.025)] + mirrors(1.15, 0.82, 0.93, GLOSS) + plate("WATTS", 0.58, -1.84)
elif KIND == "thirsty":   # long-nosed crossover: shield grille with chrome wings, round tail lamps, thick sills
    R, STYLE = 0.42, "five"
    hull(-1.76, 1.86, 0.42, [(-1.76, 1.08), (0.2, 1.12), (1.2, 1.09), (1.86, 0.94)], 0.90, 0.49, 2.1, None, 0.22, 0.12, 0.05)
    cabin([(-1.66, 1.12), (-1.24, 1.54), (-0.5, 1.64), (0.02, 1.58), (0.78, 1.08)], 1.04, 0.82, 0.59)
    body += shape(TRIM, "front", [(-0.46, 0.92), (-0.50, 0.76), (-0.30, 0.54), (0.30, 0.54), (0.50, 0.76), (0.46, 0.92)])
    body += shape(CHROME, "front", [(-0.80, 0.80), (-0.54, 0.76), (-0.32, 0.51), (0.32, 0.51), (0.54, 0.76), (0.80, 0.80), (0.80, 0.83), (0.50, 0.81), (0.28, 0.57), (-0.28, 0.57), (-0.50, 0.81), (-0.80, 0.83)], lift=0.04)
    body += shape(LAMP, "front", [(0.52, 0.83), (0.84, 0.85), (0.84, 0.93), (0.52, 0.89)], True, 0.03)
    body += shape(GLASS, "front", [(-0.64, 1.16), (0.64, 1.16), (0.51, 1.55), (-0.51, 1.55)]) + shape(GLASS, "rear", [(-0.58, 1.20), (0.58, 1.20), (0.48, 1.50), (-0.48, 1.50)])
    body += sides(GLASS, [(-1.16, 1.22), (0.58, 1.16), (0.02, 1.51), (-0.5, 1.55), (-1.02, 1.47)]) + sides(GLOSS, rect(-0.34, 1.14, -0.27, 1.58), 0.03)
    body += shape(GLOSS, "rear", [(0.34, 0.84), (0.86, 0.82), (0.86, 1.00), (0.34, 0.96)], True) + disc(TAIL, "rear", 0.74, 0.91, 0.085) + disc(TAIL, "rear", 0.52, 0.90, 0.065)
    body += cladding(TRIM, 0.49, 2.1, 0.13) + bumpers(TRIM, 0.46, 0.50, 0.28, 1.56, 1.80, -1.76) + sides(TRIM, rect(-0.56, 0.43, 0.58, 0.68)) + mirrors(1.22, 0.50) + plate("PARCHED", 0.74, -1.80)
    body += [box("Lip", PAINT, (1.1, 0.28, 0.06), (0, -1.36, 1.55), 0.025)] + [box("Pipe", CHROME, (0.18, 0.12, 0.12), (s * 0.5, -1.88, 0.46), 0.04) for s in (-1, 1)]
else:
    raise SystemExit("no such car: " + KIND)
body = SHELL + body
# Dark innards behind the wheels.
body += [box("Belly", TRIM, (1.16, 3.3, 0.42), (0, 0, 0.60), 0.0)]


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.join()
    bpy.context.object.name = name
    return bpy.context.object


join(body, "Body")

# Shown instead of the body in the cockpit camera.
DASH = material("Dash", (0.045, 0.042, 0.05), 0.0, 0.8)
CLOTH = material("Cloth", (0.13, 0.12, 0.12), 0.0, 0.95)
DIAL = material("Dial", (0.15, 0.75, 1.0), glow=1.2)
LINER = material("Liner", (0.20, 0.19, 0.18), 0.0, 0.95)
SEAT = material("Seat", (0.10, 0.10, 0.12), 0.0, 0.9)
cockpit = [
    prism("Hood", PAINT, [(0.8, 0.9), (1.7, 0.9), (1.72, 1.06), (1.62, 1.12), (0.8, 1.17)], 0.86, 0.04, 0.05),
    prism("Dash", DASH, [(0.42, 0.85), (0.92, 0.85), (0.92, 1.14), (0.52, 1.19), (0.42, 1.10)], 0.80, 0.0, 0.04),
    prism("Binnacle", DASH, [(0.46, 1.15), (0.66, 1.15), (0.62, 1.27), (0.48, 1.25)], 0.17, 0.02, 0.02, x=-0.36),
    box("DialL", DIAL, (0.09, 0.01, 0.05), (-0.43, 0.455, 1.205), 0.0),
    box("DialR", DIAL, (0.09, 0.01, 0.05), (-0.29, 0.455, 1.205), 0.0),
    box("Strip", PAINT, (1.50, 0.02, 0.035), (0, 0.412, 1.085), 0.0),
    box("Screen", DIAL, (0.24, 0.02, 0.10), (0.05, 0.415, 0.99), 0.0),
    box("Console", DASH, (0.26, 1.10, 0.34), (0, -0.08, 0.68), 0.04),
    box("Under", DASH, (1.56, 0.06, 0.36), (0, 0.62, 0.70), 0.0),
    box("Floor", CLOTH, (1.62, 2.1, 0.05), (0, -0.20, 0.50), 0.0),
    box("Header", LINER, (1.46, 0.14, 0.07), (0, 0.37, 1.74), 0.02),
    box("Roof", LINER, (1.52, 1.72, 0.05), (0, -0.50, 1.785), 0.02),
    box("RearView", TRIM, (0.26, 0.03, 0.08), (0, 0.36, 1.655), 0.01),
]
for s in (-1, 1):
    # A door up to the windows, the posts around its window, and the mirror outside.
    cockpit += [
        box("Door", DASH, (0.08, 1.62, 0.68), (s * 0.80, -0.10, 0.83), 0.03),
        box("DoorCloth", LINER, (0.03, 0.90, 0.20), (s * 0.755, -0.10, 0.94), 0.01),
        box("ArmRest", SEAT, (0.09, 0.50, 0.06), (s * 0.73, -0.16, 0.99), 0.02),
        box("Sill", PAINT, (0.10, 1.62, 0.03), (s * 0.83, -0.10, 1.185), 0.01),
        box("Rail", LINER, (0.07, 1.72, 0.07), (s * 0.73, -0.50, 1.735), 0.02),
        box("Post", LINER, (0.06, 0.16, 0.62), (s * 0.755, -0.72, 1.46), 0.02),
        box("Mirror", PAINT, (0.20, 0.10, 0.15), (s * 1.00, 0.56, 1.26), 0.03),
        box("MirrorGlass", CHROME, (0.16, 0.01, 0.11), (s * 1.00, 0.506, 1.26), 0.0),
        box("Cushion", SEAT, (0.50, 0.50, 0.16), (s * 0.38, -0.34, 0.66), 0.05),
        box("Back", SEAT, (0.48, 0.14, 0.66), (s * 0.38, -0.64, 1.02), 0.05),
    ]
    pillar = prism("Pillar", LINER, [(0.84, 1.10), (0.93, 1.10), (0.43, 1.74), (0.34, 1.74)], 0.035, 0.0, 0.01, x=0)
    pillar.location.x = s * 0.74
    cockpit.append(pillar)
join(cockpit, "Cockpit")

bpy.ops.mesh.primitive_torus_add(major_radius=0.185, minor_radius=0.017, major_segments=32, minor_segments=8)
rim = bpy.context.object
finish(rim, RUBBER, 0)
steering = [rim, box("Spoke", TRIM, (0.35, 0.045, 0.02), (0, 0, 0), 0.005), box("SpokeLow", TRIM, (0.045, 0.17, 0.02), (0, -0.09, 0), 0.005), box("Boss", DASH, (0.11, 0.09, 0.035), (0, 0, 0.005), 0.01)]
join(steering, "SteeringWheel")
bpy.context.object.rotation_euler = (math.radians(68), 0, 0)
bpy.context.object.location = (-0.36, 0.36, 1.13)

for name, x, y in (("WheelFL", -0.86, FRONT), ("WheelFR", 0.86, FRONT), ("WheelRL", -0.86, REAR), ("WheelRR", 0.86, REAR)):
    out = math.copysign(1, x)
    parts = [wheel_cylinder("Tire", RUBBER, R, 0.36, (x, y, 0.40), 0.06), wheel_cylinder("Rim", SILVER if STYLE != "block" else CHROME, R * 0.66, 0.05, (x + out * 0.165, y, 0.40), 0.0)]
    count, wide = {"five": (5, 0.13), "six": (6, 0.10), "ten": (10, 0.045), "block": (4, 0.16), "aero": (5, 0.04)}[STYLE]
    parts.append(wheel_cylinder("Dark", TRIM if STYLE != "aero" else SILVER, R * 0.56, 0.05, (x + out * 0.172, y, 0.40), 0.0))
    for k in range(count):
        a = k * math.tau / count
        spoke = box("Spoke", CHROME if STYLE != "aero" else TRIM, (0.03, wide, R * 0.50), (0, 0, R * 0.32), 0.0)
        spoke.data.transform(__import__("mathutils").Matrix.Rotation(a, 4, "X"))
        spoke.location = (x + out * 0.195, y, 0.40)
        parts.append(spoke)
    parts.append(wheel_cylinder("Cap", CHROME, R * 0.17, 0.04, (x + out * 0.20, y, 0.40), 0.0))
    wheel = join(parts, name)
    bpy.context.scene.cursor.location = (x, y, 0.40)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

out_path = sys.argv[sys.argv.index("--") + 1]
bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_apply=True)
print("triangles", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons))
