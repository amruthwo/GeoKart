class_name ItemArt
extends RefCounted
## How items look, as 3D models on the track and as icons in the HUD.

const ORANGE := Color(1.0, 0.36, 0.04)


static func model(kind: int) -> Node3D:
	var p := Node3D.new()
	match kind:
		Race.Item.CONE:
			SetPieces.box(p, Vector3(1.0, 0.1, 1.0), Vector3(0, 0.05, 0), SetPieces.paint(ORANGE.darkened(0.2), 0.4))
			SetPieces.tube(p, 0.38, 0.07, 1.15, Vector3(0, 0.65, 0), SetPieces.paint(ORANGE, 0.5))
			SetPieces.tube(p, 0.31, 0.225, 0.3, Vector3(0, 0.62, 0), SetPieces.paint(Color.WHITE, 0.6))
		Race.Item.OIL:
			SetPieces.tube(p, 0.36, 0.36, 0.75, Vector3(0, 0.42, 0), SetPieces.paint(Color(0.22, 0.12, 0.4), 0.4))
			SetPieces.tube(p, 0.375, 0.375, 0.3, Vector3(0, 0.42, 0), SetPieces.paint(Color(1.0, 0.8, 0.1), 0.5))
			SetPieces.tube(p, 0.3, 0.04, 0.45, Vector3(0, 1.0, 0), SetPieces.paint(Color(0.7, 0.72, 0.8), 0.3))
		Race.Item.FUEL:
			SetPieces.box(p, Vector3(0.75, 0.9, 0.36), Vector3(0, 0.5, 0), SetPieces.paint(Color(0.95, 0.06, 0.08), 0.5))
			SetPieces.box(p, Vector3(0.45, 0.45, 0.38), Vector3(0, 0.48, 0), SetPieces.paint(Color(1.0, 0.85, 0.2), 0.6))
			SetPieces.tube(p, 0.09, 0.09, 0.3, Vector3(0.24, 1.05, 0), SetPieces.paint(Color(1.0, 0.8, 0.1), 0.5), Vector3(0, 0, -0.5))
		Race.Item.HONK:
			var gold := SetPieces.paint(Color(1.0, 0.72, 0.1), 0.5)
			SetPieces.tube(p, 0.5, 0.1, 0.8, Vector3(0, 0.4, -0.5), gold, Vector3(PI / 2, 0, 0))
			SetPieces.tube(p, 0.1, 0.1, 0.6, Vector3(0, 0.4, 0.15), gold, Vector3(PI / 2, 0, 0))
			SetPieces.ball(p, Vector3(0.62, 0.62, 0.7), Vector3(0, 0.4, 0.65), SetPieces.paint(Color(0.9, 0.08, 0.15), 0.4))
		Race.Item.HOOK:
			var steel := SetPieces.paint(Color(0.72, 0.8, 0.88), 0.35)
			SetPieces.tube(p, 0.08, 0.08, 0.7, Vector3(0, 0.4, 0.35), steel, Vector3(PI / 2, 0, 0))
			for k in 6:
				var a := -PI / 2 + k * 0.72
				SetPieces.box(p, Vector3(0.34, 0.2, 0.2), Vector3(cos(a) * 0.36, 0.4, -0.36 + sin(a) * -0.36), steel, Vector3(0, a + PI / 2, 0))
		Race.Item.RED:
			SetPieces.box(p, Vector3(0.62, 1.5, 0.4), Vector3(0, 0.75, 0), SetPieces.paint(Color(0.1, 0.11, 0.15), 0.2))
			for k in 3:
				SetPieces.ball(p, Vector3(0.42, 0.42, 0.3), Vector3(0, 1.22 - k * 0.46, 0.18), SetPieces.paint([Color(1.0, 0.06, 0.05), Color(0.35, 0.24, 0.05), Color(0.05, 0.25, 0.1)][k], [2.5, 0.1, 0.1][k]))
				SetPieces.ball(p, Vector3(0.42, 0.42, 0.3), Vector3(0, 1.22 - k * 0.46, -0.18), SetPieces.paint([Color(1.0, 0.06, 0.05), Color(0.35, 0.24, 0.05), Color(0.05, 0.25, 0.1)][k], [2.5, 0.1, 0.1][k]))
		Race.Item.DRONE:
			var steel := SetPieces.paint(Color(0.16, 0.17, 0.23), 0.3)
			SetPieces.ball(p, Vector3(1.1, 0.6, 1.4), Vector3(0, 0.6, 0), SetPieces.paint(Color(1.0, 0.75, 0.08), 0.5))
			SetPieces.ball(p, Vector3(0.42, 0.42, 0.42), Vector3(0, 0.55, -0.6), SetPieces.paint(Color(1.0, 0.1, 0.1), 2.0))
			for x: float in [-1.0, 1.0]:
				SetPieces.tube(p, 0.16, 0.16, 0.2, Vector3(x * 0.2, 0.95, 0), SetPieces.paint(Color(1.0, 0.1, 0.1) if x < 0 else Color(0.15, 0.35, 1.0), 2.5))
				for z: float in [-0.75, 0.75]:
					SetPieces.box(p, Vector3(0.9, 0.09, 0.12), Vector3(x * 0.55, 0.68, z * 0.75), steel, Vector3(0, -x * signf(z) * 0.6, 0))
					SetPieces.tube(p, 0.52, 0.52, 0.05, Vector3(x * 0.95, 0.82, z), SetPieces.paint(Color(0.75, 0.85, 0.95), 0.4))
			SetPieces.tube(p, 0.04, 0.04, 0.5, Vector3(0, 0.15, 0), steel)
			SetPieces.box(p, Vector3(0.36, 0.1, 0.1), Vector3(0.1, -0.1, 0), steel)
			SetPieces.box(p, Vector3(0.1, 0.24, 0.1), Vector3(0.26, 0.0, 0), steel)
		Race.Item.RC:
			var shell := SetPieces.paint(Color(0.1, 0.75, 0.95), 0.6)
			SetPieces.box(p, Vector3(0.62, 0.2, 1.15), Vector3(0, 0.34, 0), shell)
			SetPieces.box(p, Vector3(0.46, 0.2, 0.5), Vector3(0, 0.52, 0.08), SetPieces.paint(Color(0.1, 0.12, 0.2), 0.3))
			SetPieces.box(p, Vector3(0.16, 0.03, 1.17), Vector3(0, 0.45, 0), SetPieces.paint(Color(1.0, 0.85, 0.15), 0.7))
			SetPieces.box(p, Vector3(0.8, 0.05, 0.22), Vector3(0, 0.66, 0.52), SetPieces.paint(Color(1.0, 0.35, 0.1), 0.6))
			for x: float in [-0.42, 0.42]:
				for z: float in [-0.38, 0.4]:
					SetPieces.tube(p, 0.23, 0.23, 0.2, Vector3(x, 0.23, z), SetPieces.paint(Color(0.12, 0.12, 0.15), 0.2), Vector3(0, 0, PI / 2))
			SetPieces.tube(p, 0.018, 0.018, 1.0, Vector3(0.2, 1.05, 0.3), SetPieces.paint(Color(0.85, 0.88, 0.95), 0.5))
			SetPieces.ball(p, Vector3(0.12, 0.12, 0.12), Vector3(0.2, 1.56, 0.3), SetPieces.paint(Color(1.0, 0.15, 0.1), 2.5))
		Race.Item.BUBBLE:
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			var m := ShaderMaterial.new()
			m.shader = load("res://scripts/bubble.gdshader")
			ball.material = m
			SetPieces.add(p, ball, Vector3.ZERO)
	return p


static func slick() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.6, 4.6)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/slick.gdshader")
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Draws an icon that fits in a circle of radius r.
static func icon(ci: CanvasItem, kind: int, at: Vector2, r: float) -> void:
	var shape := func(points: Array, color: Color) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in points:
			out.append(at + p * r)
		ci.draw_colored_polygon(out, color)
		out.append(out[0])
		ci.draw_polyline(out, Ink.DARK, r * 0.09, true)
	match kind:
		Race.Item.CONE:
			shape.call([Vector2(-0.75, 0.55), Vector2(0.75, 0.55), Vector2(0.75, 0.78), Vector2(-0.75, 0.78)], ORANGE)
			shape.call([Vector2(-0.12, -0.8), Vector2(0.12, -0.8), Vector2(0.5, 0.55), Vector2(-0.5, 0.55)], ORANGE)
			shape.call([Vector2(-0.23, -0.28), Vector2(0.23, -0.28), Vector2(0.37, 0.18), Vector2(-0.37, 0.18)], Color.WHITE)
		Race.Item.OIL:
			shape.call([Vector2(-0.12, -0.85), Vector2(0.12, -0.85), Vector2(0.45, -0.35), Vector2(-0.45, -0.35)], Color(0.8, 0.82, 0.9))
			shape.call([Vector2(-0.5, -0.35), Vector2(0.5, -0.35), Vector2(0.5, 0.78), Vector2(-0.5, 0.78)], Color(0.36, 0.2, 0.62))
			shape.call([Vector2(0, -0.12), Vector2(0.24, 0.3), Vector2(0.15, 0.52), Vector2(-0.15, 0.52), Vector2(-0.24, 0.3)], Color(1.0, 0.8, 0.1))
		Race.Item.BUBBLE:
			ci.draw_circle(at, r * 0.85, Ink.DARK)
			ci.draw_circle(at, r * 0.77, Color(0.5, 0.86, 1.0))
			for k in 7:
				var p := at + (Vector2.ZERO if k == 6 else Vector2.from_angle(TAU * k / 6) * r * 0.47)
				ci.draw_circle(p, r * 0.21, Color(0.22, 0.6, 0.95))
				ci.draw_circle(p - Vector2.ONE * r * 0.03, r * 0.17, Color(0.82, 0.96, 1.0))
		Race.Item.FUEL:
			shape.call([Vector2(0.2, -0.6), Vector2(0.42, -0.95), Vector2(0.62, -0.85), Vector2(0.45, -0.5)], Color(1.0, 0.8, 0.1))
			shape.call([Vector2(-0.6, -0.55), Vector2(0.45, -0.55), Vector2(0.62, -0.35), Vector2(0.62, 0.8), Vector2(-0.6, 0.8)], Color(0.95, 0.12, 0.15))
			shape.call([Vector2(0.12, -0.3), Vector2(-0.3, 0.2), Vector2(-0.04, 0.2), Vector2(-0.12, 0.6), Vector2(0.32, 0.05), Vector2(0.05, 0.05)], Color(1.0, 0.85, 0.2))
		Race.Item.RED:
			shape.call([Vector2(-0.42, -0.92), Vector2(0.42, -0.92), Vector2(0.42, 0.92), Vector2(-0.42, 0.92)], Color(0.24, 0.26, 0.34))
			for k in 3:
				var lamp := at + Vector2(0, -0.56 + k * 0.56) * r
				ci.draw_circle(lamp, r * 0.26, Ink.DARK)
				ci.draw_circle(lamp, r * 0.21, [Color(1.0, 0.15, 0.12), Color(0.45, 0.34, 0.1), Color(0.1, 0.36, 0.18)][k])
		Race.Item.DRONE:
			for x: float in [-0.62, 0.62]:
				ci.draw_line(at + Vector2(0, -0.05) * r, at + Vector2(x, -0.42) * r, Ink.DARK, r * 0.2)
				shape.call([Vector2(x - 0.36, -0.56), Vector2(x + 0.36, -0.56), Vector2(x + 0.36, -0.42), Vector2(x - 0.36, -0.42)], Color(0.8, 0.9, 1.0))
			shape.call([Vector2(-0.4, -0.25), Vector2(0.4, -0.25), Vector2(0.55, 0.02), Vector2(0.4, 0.3), Vector2(-0.4, 0.3), Vector2(-0.55, 0.02)], Color(1.0, 0.76, 0.1))
			ci.draw_circle(at + Vector2(0, 0.02) * r, r * 0.21, Ink.DARK)
			ci.draw_circle(at + Vector2(0, 0.02) * r, r * 0.15, Color(1.0, 0.15, 0.12))
			ci.draw_line(at + Vector2(0, 0.3) * r, at + Vector2(0, 0.6) * r, Ink.DARK, r * 0.12)
			ci.draw_arc(at + Vector2(0.14, 0.66) * r, r * 0.17, 0.0, PI + 0.2, 10, Ink.DARK, r * 0.12, true)
		Race.Item.RC:
			ci.draw_line(at + Vector2(0.42, -0.1) * r, at + Vector2(0.62, -0.88) * r, Ink.DARK, r * 0.09)
			ci.draw_circle(at + Vector2(0.62, -0.88) * r, r * 0.12, Color(1.0, 0.2, 0.12))
			shape.call([Vector2(-0.85, 0.42), Vector2(-0.85, 0.1), Vector2(-0.35, 0.0), Vector2(-0.1, -0.36), Vector2(0.42, -0.36), Vector2(0.62, 0.0), Vector2(0.88, 0.0), Vector2(0.88, 0.42)], Color(0.12, 0.75, 0.95))
			shape.call([Vector2(-0.12, 0.0), Vector2(0.0, -0.22), Vector2(0.32, -0.22), Vector2(0.42, 0.0)], Color(0.85, 0.95, 1.0))
			for x: float in [-0.48, 0.5]:
				ci.draw_circle(at + Vector2(x, 0.46) * r, r * 0.3, Ink.DARK)
				ci.draw_circle(at + Vector2(x, 0.46) * r, r * 0.12, Color(0.85, 0.88, 0.95))
		Race.Item.HONK:
			ci.draw_circle(at + Vector2(-0.55, 0.3) * r, r * 0.36, Ink.DARK)
			ci.draw_circle(at + Vector2(-0.55, 0.3) * r, r * 0.29, Color(0.92, 0.12, 0.18))
			shape.call([Vector2(-0.3, 0.05), Vector2(0.25, -0.62), Vector2(0.62, 0.35), Vector2(-0.2, 0.32)], Color(1.0, 0.75, 0.1))
			for k in 2:
				ci.draw_arc(at + Vector2(0.3, -0.15) * r, r * (0.45 + 0.22 * k), -0.95, 0.4, 10, Color.WHITE, r * 0.1, true)
		Race.Item.HOOK:
			ci.draw_line(at + Vector2(0, -0.85) * r, at + Vector2(0, -0.1) * r, Ink.DARK, r * 0.38)
			ci.draw_arc(at + Vector2(-0.1, 0.25) * r, r * 0.42, -1.2, PI + 0.3, 24, Ink.DARK, r * 0.4, true)
			ci.draw_line(at + Vector2(0, -0.82) * r, at + Vector2(0, -0.1) * r, Color(0.85, 0.92, 1.0), r * 0.22)
			ci.draw_arc(at + Vector2(-0.1, 0.25) * r, r * 0.42, -1.2, PI + 0.2, 24, Color(0.85, 0.92, 1.0), r * 0.23, true)
