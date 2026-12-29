class_name GhostView
extends Node3D
## A see-through car driving a lap from before. Nothing can touch it.

var ghost: Ghost
var tint := Color(0.55, 0.85, 1.0, 0.3)
var _tag := Sprite3D.new()
var _shown := false

static var _icon: ImageTexture


static func make(from: Ghost, color: Color) -> GhostView:
	var v := GhostView.new()
	v.ghost = from
	v.tint = color
	return v


func _ready() -> void:
	var model: Node3D = (load("res://cars/%s.glb" % Garage.CARS[ghost.car]["body"]) as PackedScene).instantiate()
	model.scale = Vector3.ONE * KartSim.SIZE
	add_child(model)
	for inside: String in ["Cockpit", "SteeringWheel"]:
		model.find_child(inside, true, false).visible = false
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = tint
	glass.rim_enabled = true
	for part: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
		part.material_override = glass
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tag.texture = _picture()
	_tag.pixel_size = 0.0006
	_tag.fixed_size = true
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position = Vector3(0, 2.1, 0)
	_tag.modulate = Color(Color(tint, 1.0).lightened(0.35), 0.85)
	add_child(_tag)
	visible = false


## A small ghost to float above the car: a round head, a wavy hem and two eyes, with an ink outline.
static func _picture() -> ImageTexture:
	if _icon:
		return _icon
	const SIDE := 72
	const EDGE := 0.13
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var at := (Vector2(x, y) + Vector2.ONE * 0.5) / SIDE * 2.0 - Vector2.ONE
			# How far outside of the ghost this is, less than 0 on the inside.
			var hem := 0.66 + 0.11 * cos(at.x / 0.62 * PI * 3.0)
			var off := maxf(absf(at.x) - 0.62, at.y - hem) if at.y > -0.2 else (at - Vector2(0, -0.2)).length() - 0.62
			var eye := minf((at - Vector2(-0.23, -0.2)).length(), (at - Vector2(0.23, -0.2)).length()) - 0.13
			var white := clampf(0.5 - off * SIDE / 2.0, 0.0, 1.0) * clampf(0.5 + eye * SIDE / 2.0, 0.0, 1.0)
			image.set_pixel(x, y, Color(Ink.DARK.lerp(Color.WHITE, white), clampf(0.5 - (off - EDGE) * SIDE / 2.0, 0.0, 1.0)))
	image.generate_mipmaps()
	_icon = ImageTexture.create_from_image(image)
	return _icon


## Moves to where the lap was at this moment. Right beside the player it would only be in the way, so it fades out.
func show_at(seconds: float, player: Vector3) -> void:
	var now: Variant = ghost.at(seconds)
	var fresh: bool = now != null and not _shown
	_shown = now != null
	visible = _shown and now[0].distance_to(player) > 1.2
	if not _shown:
		return
	position = now[0]
	var ahead: Variant = ghost.at(seconds + 0.15)
	var pitch := 0.0
	if ahead != null:
		var way: Vector3 = ahead[0] - now[0]
		pitch = clampf(atan2(way.y, maxf(Vector2(way.x, way.z).length(), 0.5)), -0.5, 0.5)
	rotation = Vector3(pitch, now[1], 0)
	if fresh:
		reset_physics_interpolation()
