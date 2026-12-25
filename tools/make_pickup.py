"""Builds the heavy-class parody pickup.  blender -b -P tools/make_pickup.py -- game/cars/pickup.glb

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


body = [
    # Lower body with an open bed and a tall, blunt nose.
    prism("Lower", PAINT, [(-1.75, 0.42), (1.7, 0.42), (1.78, 0.62), (1.74, 1.02), (1.62, 1.12), (0.62, 1.18), (-1.75, 1.0)], 0.88, 0.05, 0.08),
    prism("Cab", PAINT, [(-0.55, 1.0), (0.85, 1.0), (0.36, 1.7), (-0.44, 1.72)], 0.80, 0.14, 0.07),
    prism("Windshield", GLASS, [(0.80, 1.12), (0.86, 1.14), (0.44, 1.66), (0.38, 1.64)], 0.68, 0.10, 0.0),
    prism("RearGlass", GLASS, [(-0.58, 1.2), (-0.52, 1.2), (-0.45, 1.6), (-0.51, 1.6)], 0.62, 0.08, 0.0),
    prism("SideGlass", GLASS, [(-0.40, 1.2), (0.60, 1.2), (0.32, 1.60), (-0.36, 1.62)], 0.785, 0.075, 0.0),
    box("BedLeft", PAINT, (0.12, 1.2, 0.26), (-0.77, -1.15, 1.09)),
    box("BedRight", PAINT, (0.12, 1.2, 0.26), (0.77, -1.15, 1.09)),
    box("Tailgate", PAINT, (1.62, 0.12, 0.28), (0, -1.70, 1.09)),
    box("BedFloor", TRIM, (1.44, 1.1, 0.04), (0, -1.12, 1.02), 0.0),
    box("Grille", CHROME, (1.24, 0.10, 0.36), (0, 1.77, 0.83), 0.04),
    box("GrilleSlot1", TRIM, (1.06, 0.06, 0.09), (0, 1.81, 0.92), 0.0),
    box("GrilleSlot2", TRIM, (1.06, 0.06, 0.09), (0, 1.81, 0.76), 0.0),
    box("BumperFront", CHROME, (1.74, 0.24, 0.20), (0, 1.80, 0.48), 0.06),
    box("BumperRear", CHROME, (1.70, 0.20, 0.18), (0, -1.82, 0.50), 0.05),
    box("Plate", LAMP, (0.42, 0.03, 0.16), (0, -1.77, 0.78), 0.0),
]
for s in (-1, 1):
    body += [
        box("Head", LAMP, (0.20, 0.10, 0.30), (s * 0.73, 1.76, 0.84), 0.03),
        box("Tail", TAIL, (0.13, 0.08, 0.34), (s * 0.78, -1.76, 0.92), 0.02),
        box("Mirror", TRIM, (0.16, 0.12, 0.18), (s * 0.89, 0.62, 1.24), 0.03),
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
