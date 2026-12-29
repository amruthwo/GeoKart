class_name GhostView
extends Node3D
## A see-through car driving a lap from before. Nothing can touch it.

var ghost: Ghost
var tint := Color(0.55, 0.85, 1.0, 0.3)
var _tag := Label3D.new()
var _shown := false


static func make(from: Ghost, words: String, color: Color) -> GhostView:
	var v := GhostView.new()
	v.ghost = from
	v.tint = color
	v._tag.text = words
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
	_tag.font = Ink.FONT
	_tag.font_size = 56
	_tag.outline_size = 18
	_tag.outline_modulate = Ink.DARK
	_tag.pixel_size = 0.0011
	_tag.fixed_size = true
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position = Vector3(0, 2.3, 0)
	_tag.modulate = Color(tint, 1.0).lightened(0.4)
	add_child(_tag)
	visible = false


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
