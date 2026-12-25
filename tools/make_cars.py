"""Builds a car body: pickup, suv, sedan, wagon, ev, crossover or saloon.  blender -b -P tools/make_cars.py -- game/cars/pickup.glb

Blender axes: +Y is the nose, +Z is up. The glTF exporter turns +Y into Godot's -Z (forward).
"""
import math
import sys

import bmesh
import bpy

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
CHROME = material("Chrome", (0.75, 0.77, 0.8), 0.9, 0.2)
LAMP = material("HeadLamp", (1.0, 0.93, 0.75), glow=2.0)
TAIL = material("TailLamp", (1.0, 0.03, 0.02), glow=1.5)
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
SPEC = {
    # Side profiles run from tail (-Y) to nose (+Y).
    "pickup": dict(
        lower=[(-1.75, 0.42), (1.7, 0.42), (1.78, 0.62), (1.74, 1.02), (1.62, 1.12), (0.62, 1.18), (-1.75, 1.0)],
        cab=[(-0.55, 1.0), (0.85, 1.0), (0.36, 1.7), (-0.44, 1.72)],
        front=[(0.80, 1.12), (0.86, 1.14), (0.44, 1.66), (0.38, 1.64)],
        rear=[(-0.58, 1.2), (-0.52, 1.2), (-0.45, 1.6), (-0.51, 1.6)],
        side=[(-0.40, 1.2), (0.60, 1.2), (0.32, 1.60), (-0.36, 1.62)],
        lamp=0.84, tail=0.92, grille=(0.83, 0.36), mirror=1.24),
    "suv": dict(
        lower=[(-1.72, 0.42), (1.64, 0.42), (1.75, 0.6), (1.71, 0.96), (1.55, 1.08), (0.78, 1.17), (-1.75, 1.14)],
        cab=[(-1.68, 1.05), (0.88, 1.05), (0.30, 1.68), (-0.2, 1.74), (-1.36, 1.68)],
        front=[(0.83, 1.17), (0.90, 1.18), (0.38, 1.65), (0.31, 1.64)],
        rear=[(-1.73, 1.2), (-1.66, 1.2), (-1.42, 1.6), (-1.49, 1.6)],
        side=[(-1.46, 1.2), (0.62, 1.2), (0.26, 1.58), (-1.3, 1.6)],
        lamp=0.86, tail=1.0, grille=(0.78, 0.26), mirror=1.24),
    "sedan": dict(
        lower=[(-1.76, 0.34), (1.7, 0.34), (1.8, 0.5), (1.73, 0.78), (1.5, 0.89), (0.72, 0.99), (-1.2, 1.02), (-1.79, 0.95)],
        cab=[(-1.2, 0.93), (0.78, 0.93), (0.14, 1.40), (-0.62, 1.43)],
        front=[(0.74, 1.0), (0.81, 1.01), (0.23, 1.375), (0.16, 1.37)],
        rear=[(-1.21, 1.03), (-1.13, 1.03), (-0.64, 1.40), (-0.72, 1.40)],
        side=[(-0.94, 1.03), (0.56, 1.03), (0.11, 1.34), (-0.58, 1.36)],
        lamp=0.70, tail=0.80, grille=(0.62, 0.18), mirror=1.08),
    "wagon": dict(
        lower=[(-1.76, 0.44), (1.66, 0.44), (1.76, 0.6), (1.72, 0.98), (1.58, 1.1), (0.86, 1.18), (-1.78, 1.18)],
        cab=[(-1.72, 1.1), (0.98, 1.1), (0.46, 1.74), (0.2, 1.8), (-1.5, 1.8), (-1.62, 1.72)],
        front=[(0.93, 1.2), (1.0, 1.21), (0.54, 1.71), (0.47, 1.7)],
        rear=[(-1.76, 1.24), (-1.69, 1.24), (-1.58, 1.68), (-1.65, 1.68)],
        side=[(-1.56, 1.22), (0.76, 1.22), (0.38, 1.67), (-1.5, 1.7)],
        lamp=0.92, tail=1.02, grille=(0.84, 0.28), mirror=1.28),
    "ev": dict(
        lower=[(-1.78, 0.36), (1.68, 0.36), (1.82, 0.56), (1.76, 0.82), (1.5, 0.95), (0.86, 1.05), (-1.3, 1.1), (-1.82, 1.02)],
        cab=[(-1.6, 1.0), (0.98, 1.0), (0.26, 1.47), (-0.3, 1.52), (-0.95, 1.42)],
        front=[(0.93, 1.06), (1.0, 1.07), (0.36, 1.45), (0.29, 1.44)],
        rear=[(-1.55, 1.1), (-1.47, 1.1), (-0.96, 1.4), (-1.04, 1.4)],
        side=[(-1.2, 1.1), (0.74, 1.1), (0.22, 1.41), (-0.3, 1.45), (-0.86, 1.36)],
        lamp=0.8, tail=0.99, grille=(0.52, 0.14), mirror=1.14),
    "crossover": dict(
        lower=[(-1.72, 0.42), (1.66, 0.42), (1.8, 0.6), (1.75, 0.9), (1.5, 1.02), (0.62, 1.1), (-1.5, 1.14), (-1.76, 1.02)],
        cab=[(-1.6, 1.05), (0.76, 1.05), (0.14, 1.56), (-0.34, 1.62), (-1.14, 1.54)],
        front=[(0.71, 1.11), (0.78, 1.12), (0.23, 1.54), (0.16, 1.53)],
        rear=[(-1.58, 1.16), (-1.5, 1.16), (-1.18, 1.5), (-1.26, 1.5)],
        side=[(-1.28, 1.16), (0.52, 1.14), (0.1, 1.49), (-0.34, 1.54), (-1.06, 1.46)],
        lamp=0.88, tail=0.98, grille=(0.76, 0.34), mirror=1.18),
    "saloon": dict(
        lower=[(-1.78, 0.35), (1.7, 0.35), (1.81, 0.52), (1.75, 0.8), (1.52, 0.92), (0.72, 1.01), (-1.2, 1.05), (-1.8, 0.99)],
        cab=[(-1.36, 0.96), (0.82, 0.96), (0.16, 1.44), (-0.6, 1.47)],
        front=[(0.78, 1.02), (0.85, 1.03), (0.25, 1.415), (0.18, 1.41)],
        rear=[(-1.36, 1.06), (-1.28, 1.06), (-0.62, 1.44), (-0.7, 1.44)],
        side=[(-1.04, 1.05), (0.6, 1.05), (0.13, 1.38), (-0.56, 1.40)],
        lamp=0.76, tail=0.88, grille=(0.58, 0.26), mirror=1.1),
}[KIND]
gz, gh = SPEC["grille"]
body = [
    prism("Lower", PAINT, SPEC["lower"], 0.88, 0.05, 0.08),
    prism("Cab", PAINT, SPEC["cab"], 0.80, 0.14, 0.07),
    prism("Windshield", GLASS, SPEC["front"], 0.68, 0.10, 0.0),
    prism("RearGlass", GLASS, SPEC["rear"], 0.62, 0.08, 0.0),
    prism("SideGlass", GLASS, SPEC["side"], 0.785, 0.075, 0.0),
    box("Grille", CHROME, (1.24, 0.10, gh), (0, 1.77, gz), 0.03),
    box("GrilleSlot1", TRIM, (1.06, 0.06, gh * 0.25), (0, 1.81, gz + gh * 0.24), 0.0),
    box("GrilleSlot2", TRIM, (1.06, 0.06, gh * 0.25), (0, 1.81, gz - gh * 0.2), 0.0),
    box("BumperFront", CHROME if KIND == "pickup" else TRIM, (1.74, 0.24, 0.20), (0, 1.80, 0.46), 0.06),
    box("BumperRear", CHROME if KIND == "pickup" else TRIM, (1.70, 0.20, 0.18), (0, -1.82, 0.48), 0.05),
    box("Plate", LAMP, (0.42, 0.03, 0.16), (0, -1.80, 0.70), 0.0),
]
if KIND == "pickup":
    body += [
        box("BedLeft", PAINT, (0.12, 1.2, 0.26), (-0.77, -1.15, 1.09)),
        box("BedRight", PAINT, (0.12, 1.2, 0.26), (0.77, -1.15, 1.09)),
        box("Tailgate", PAINT, (1.62, 0.12, 0.28), (0, -1.70, 1.09)),
        box("BedFloor", TRIM, (1.44, 1.1, 0.04), (0, -1.12, 1.02), 0.0),
    ]
elif KIND == "wagon":
    body += [
        box("RailL", TRIM, (0.07, 1.9, 0.08), (-0.6, -0.65, 1.86), 0.02),
        box("RailR", TRIM, (0.07, 1.9, 0.08), (0.6, -0.65, 1.86), 0.02),
        box("BarF", CHROME, (1.24, 0.07, 0.05), (0, -0.1, 1.89), 0.0),
        box("BarR", CHROME, (1.24, 0.07, 0.05), (0, -1.15, 1.89), 0.0),
        box("Skid", TRIM, (1.82, 3.2, 0.16), (0, 0.0, 0.45), 0.03),
    ]
elif KIND == "ev":
    body += [
        box("LightBar", TAIL, (1.66, 0.06, 0.07), (0, -1.82, 1.0), 0.0),
        box("Skid", TRIM, (1.82, 3.2, 0.12), (0, 0.0, 0.38), 0.03),
        box("Lip", PAINT, (1.4, 0.24, 0.05), (0, -1.16, 1.45), 0.02),
        box("NoseBar", LAMP, (1.3, 0.05, 0.03), (0, 1.79, 0.8), 0.0),
    ]
elif KIND == "crossover":
    body += [
        box("Skid", TRIM, (1.84, 3.2, 0.24), (0, 0.0, 0.48), 0.05),
        box("GrilleWing", CHROME, (1.3, 0.06, 0.05), (0, 1.80, 0.60), 0.0),
        box("RoofSpoiler", PAINT, (1.2, 0.3, 0.06), (0, -1.24, 1.56), 0.02),
    ]
elif KIND == "saloon":
    body += [
        box("TrunkLip", PAINT, (1.5, 0.12, 0.05), (0, -1.70, 1.06), 0.02),
        box("Chin", CHROME, (1.4, 0.06, 0.04), (0, 1.81, 0.42), 0.0),
    ]
elif KIND == "suv":
    body += [
        box("RailL", CHROME, (0.06, 1.5, 0.07), (-0.56, -0.55, 1.78), 0.02),
        box("RailR", CHROME, (0.06, 1.5, 0.07), (0.56, -0.55, 1.78), 0.02),
        box("Skid", TRIM, (1.80, 3.1, 0.14), (0, 0.0, 0.42), 0.03),
        box("RoofSpoiler", PAINT, (1.2, 0.26, 0.06), (0, -1.48, 1.69), 0.02),
    ]
else:
    body += [
        box("Wing", PAINT, (1.62, 0.34, 0.06), (0, -1.62, 1.26), 0.02),
        box("PostL", TRIM, (0.07, 0.16, 0.26), (-0.58, -1.60, 1.12), 0.0),
        box("PostR", TRIM, (0.07, 0.16, 0.26), (0.58, -1.60, 1.12), 0.0),
        box("Stripe", TRIM, (0.34, 0.98, 0.03), (0, 1.12, 0.955), 0.0),
    ]
for s in (-1, 1):
    body += [
        box("Head", LAMP, (0.24, 0.10, 0.30 if KIND == "pickup" else 0.17), (s * 0.71, 1.74, SPEC["lamp"]), 0.03),
        box("Tail", TAIL, (0.13 if KIND == "pickup" else 0.34, 0.08, 0.34 if KIND == "pickup" else 0.16), (s * (0.78 if KIND == "pickup" else 0.66), -1.77, SPEC["tail"]), 0.02),
        box("Mirror", TRIM, (0.16, 0.12, 0.18), (s * 0.89, 0.62, SPEC["mirror"]), 0.03),
        wheel_cylinder("ArchF", TRIM, 0.47, 0.12, (s * 0.84, 1.10, 0.46), 0.03),
        wheel_cylinder("ArchR", TRIM, 0.47, 0.12, (s * 0.84, -1.08, 0.46), 0.03),
    ]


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
cockpit = [
    prism("Hood", PAINT, [(0.8, 0.9), (1.7, 0.9), (1.72, 1.06), (1.62, 1.12), (0.8, 1.17)], 0.86, 0.04, 0.05),
    prism("Dash", DASH, [(0.42, 0.85), (0.92, 0.85), (0.92, 1.14), (0.52, 1.19), (0.42, 1.10)], 0.80, 0.0, 0.04),
    prism("Binnacle", DASH, [(0.46, 1.15), (0.66, 1.15), (0.62, 1.27), (0.48, 1.25)], 0.17, 0.02, 0.02, x=-0.36),
    box("DialL", DIAL, (0.09, 0.01, 0.05), (-0.43, 0.455, 1.205), 0.0),
    box("DialR", DIAL, (0.09, 0.01, 0.05), (-0.29, 0.455, 1.205), 0.0),
    box("Screen", DIAL, (0.24, 0.02, 0.10), (0.05, 0.415, 1.02), 0.0),
    box("Header", CLOTH, (1.36, 0.16, 0.07), (0, 0.33, 1.72), 0.02),
    box("RearView", TRIM, (0.24, 0.03, 0.07), (0, 0.38, 1.625), 0.01),
    box("DoorL", DASH, (0.08, 1.2, 0.3), (-0.79, 0.1, 1.02)),
    box("DoorR", DASH, (0.08, 1.2, 0.3), (0.79, 0.1, 1.02)),
]
for s in (-1, 1):
    pillar = prism("Pillar", CLOTH, [(0.86, 1.10), (0.93, 1.10), (0.42, 1.72), (0.35, 1.72)], 0.035, 0.0, 0.01, x=0)
    pillar.location.x = s * 0.70
    cockpit.append(pillar)
join(cockpit, "Cockpit")

bpy.ops.mesh.primitive_torus_add(major_radius=0.185, minor_radius=0.017, major_segments=32, minor_segments=8)
rim = bpy.context.object
finish(rim, RUBBER, 0)
steering = [rim, box("Spoke", TRIM, (0.35, 0.045, 0.02), (0, 0, 0), 0.005), box("SpokeLow", TRIM, (0.045, 0.17, 0.02), (0, -0.09, 0), 0.005), box("Boss", DASH, (0.11, 0.09, 0.035), (0, 0, 0.005), 0.01)]
join(steering, "SteeringWheel")
bpy.context.object.rotation_euler = (math.radians(68), 0, 0)
bpy.context.object.location = (-0.36, 0.36, 1.13)

for name, x, y in (("WheelFL", -0.86, 1.10), ("WheelFR", 0.86, 1.10), ("WheelRL", -0.86, -1.08), ("WheelRR", 0.86, -1.08)):
    out = math.copysign(1, x)
    parts = [
        wheel_cylinder("Tire", RUBBER, 0.40, 0.34, (x, y, 0.40), 0.06),
        wheel_cylinder("Hub", CHROME, 0.23, 0.05, (x + out * 0.16, y, 0.40), 0.015),
    ]
    for k in range(5):
        a = k * math.tau / 5
        parts.append(box("Slot", TRIM, (0.03, 0.07, 0.07), (x + out * 0.18, y + 0.14 * math.cos(a), 0.40 + 0.14 * math.sin(a)), 0.0))
    wheel = join(parts, name)
    bpy.context.scene.cursor.location = (x, y, 0.40)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")

out_path = sys.argv[sys.argv.index("--") + 1]
bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", export_apply=True)
print("triangles", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons))
