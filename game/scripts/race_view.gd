class_name RaceView
extends Node3D
## Shows item boxes, traps, tow cables and comic callouts.

const WORDS := {
	"hit": ["BONK!", Color(1.0, 0.3, 0.25)], "block": ["BLOCKED!", Color(0.35, 0.9, 1.0)],
	"steal": ["YOINK!", Color(0.4, 1.0, 0.5)], "bump": ["WHAM!", Color(1.0, 0.65, 0.2)], "honk": ["HOOONK!", Color(1.0, 0.8, 0.15)], "pop": ["POP!", Color(0.6, 0.9, 1.0)],
	"red": ["RED LIGHT!", Color(1.0, 0.2, 0.15)], "repo": ["REPO'D!", Color(1.0, 0.8, 0.15)], "downed": ["DOWNED!", Color(0.4, 1.0, 0.5)],
	"cut": ["SNAP!", Color(0.4, 1.0, 0.5)],
}
const HEAR := 75.0

var race: Race
var _boxes := MultiMesh.new()
var _box_shown := PackedByteArray()
var _traps := {}
var _sparks: CPUParticles3D
var _cables: Array[MeshInstance3D] = []
var _callouts: Array[Label3D] = []
var _callout_ages := PackedFloat32Array()
var _next := 0
var _ring: MeshInstance3D
var _ring_age := 9.0
var _sounds := {}
var _lights: Array[Node3D] = []    ## a red light over each kart it holds up
var _yanks := {}                   ## who has just hooked someone behind: [their id, seconds left]
var _chasers := {}                 ## Race.Chaser id: Node3D


func build(source: Race) -> void:
	race = source
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 1.45
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/box.gdshader")
	cube.material = m
	_boxes.transform_format = MultiMesh.TRANSFORM_3D
	_boxes.mesh = cube
	_boxes.instance_count = race.boxes.size()
	_box_shown.resize(race.boxes.size())
	var node := MultiMeshInstance3D.new()
	node.multimesh = _boxes
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	for i in race.boxes.size():
		_show_box(i, true)
	for i in race.karts.size():
		var cable := SetPieces.box(self, Vector3(0.14, 0.14, 1.0), Vector3.ZERO, SetPieces.paint(Color(0.9, 0.95, 1.0), 0.6))
		cable.visible = false
		_cables.append(cable)
		var light := ItemArt.model(Race.Item.RED)
		light.scale = Vector3.ONE * 0.55
		light.visible = false
		add_child(light)
		_lights.append(light)
	for i in 6:
		var word := Label3D.new()
		word.font = Ink.FONT
		word.font_size = 160
		word.pixel_size = 0.009
		word.outline_size = 48
		word.outline_modulate = Ink.DARK
		word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		word.no_depth_test = true
		word.render_priority = 4
		word.outline_render_priority = 3
		word.visible = false
		add_child(word)
		_callouts.append(word)
		_callout_ages.append(9.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	torus.material = SetPieces.paint(Color(1.0, 0.8, 0.2), 2.0)
	_ring = SetPieces.add(self, torus, Vector3.ZERO)
	_ring.visible = false
	var bit := BoxMesh.new()
	bit.size = Vector3(0.09, 0.09, 0.3)
	bit.material = SetPieces.paint(Color(1.0, 0.75, 0.2), 3.0)
	_sparks = CPUParticles3D.new()
	_sparks.mesh = bit
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.lifetime = 0.45
	_sparks.amount = 18
	_sparks.direction = Vector3.UP
	_sparks.spread = 80.0
	_sparks.initial_velocity_min = 4.0
	_sparks.initial_velocity_max = 10.0
	_sparks.gravity = Vector3(0, -22, 0)
	_sparks.particle_flag_align_y = true
	add_child(_sparks)
	for sound: String in ["box", "honk", "pop", "hit"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://sounds/%s.wav" % sound)
		player.bus = "Effects"
		add_child(player)
		_sounds[sound] = player


func _show_box(i: int, on: bool) -> void:
	_box_shown[i] = int(on)
	var spot := race.boxes[i]
	_boxes.set_instance_transform(i, Transform3D(Basis.IDENTITY, race.track.surface_at(spot.x, spot.y) + Vector3.UP * 1.15) if on else PickupView.HIDDEN)


## Plays a sound quieter the farther it is from the player.
func _play(sound: String, at: Vector3, db := -6.0, pitch := 1.0) -> void:
	var gap := at.distance_to(race.karts[race.me].pos)
	if gap > HEAR:
		return
	var player: AudioStreamPlayer = _sounds[sound]
	player.volume_db = db - 5.0 - gap * 0.3
	player.pitch_scale = pitch
	player.play()


func _say(key: String, at: Vector3) -> void:
	if at.distance_to(race.karts[race.me].pos) > HEAR:
		return
	var word := _callouts[_next]
	word.text = WORDS[key][0]
	word.modulate = WORDS[key][1]
	word.position = at + Vector3.UP * 2.0
	word.reset_physics_interpolation()
	word.visible = true
	_callout_ages[_next] = 0.0
	_next = (_next + 1) % _callouts.size()


func show_step(dt: float) -> void:
	for i in race.boxes.size():
		var on := race.box_waits[i] <= 0.0
		if on != bool(_box_shown[i]):
			_show_box(i, on)
	for e in race.events:
		_react(e)
	_show_traps(dt)
	_show_chasers()
	for i in race.karts.size():
		var kart := race.karts[i]
		# The player has a warning on screen instead of a light in the way.
		var held := kart.red_time > 0.0 and i != race.me
		_lights[i].position = kart.pos + Vector3.UP * 1.5
		_lights[i].rotation.y = kart.yaw
		if held and not _lights[i].visible:
			_lights[i].reset_physics_interpolation()
		_lights[i].visible = held
		var cable := _cables[i]
		# A hook thrown behind lets go at once, but the cable stays long enough to see.
		var held_by := kart.hook_target
		if held_by < 0 and _yanks.has(i):
			_yanks[i][1] -= dt
			held_by = _yanks[i][0]
			if _yanks[i][1] <= 0.0:
				_yanks.erase(i)
		cable.visible = held_by >= 0
		if cable.visible:
			var a := kart.pos + Vector3.UP * 0.5
			var b := race.karts[held_by].pos + Vector3.UP * 0.5
			if a.distance_to(b) > 0.5:
				cable.transform = Transform3D(Basis.looking_at(b - a).scaled_local(Vector3(1, 1, a.distance_to(b))), (a + b) / 2.0)
	for i in _callouts.size():
		_callout_ages[i] += dt
		var t := _callout_ages[i] / 0.9
		var word := _callouts[i]
		word.visible = t < 1.0
		if word.visible:
			word.position.y += 1.6 * dt
			word.scale = Vector3.ONE * (0.4 + 0.9 * minf(t * 7.0, 1.0) - 0.3 * smoothstep(0.14, 0.3, t))
			word.modulate.a = 1.0 - smoothstep(0.7, 1.0, t)
			word.outline_modulate.a = word.modulate.a
			# Driving into a word would fill the whole screen with it, so it never looks bigger than from 11 m.
			var eye := get_viewport().get_camera_3d()
			var away := eye.global_position.distance_to(word.global_position) if eye else 99.0
			word.scale *= clampf(away / 11.0, 0.01, 1.0)
			word.visible = away > 3.0
	_ring_age += dt
	_ring.visible = _ring_age < 0.45
	if _ring.visible:
		_ring.scale = Vector3(1, 0.6, 1) * (1.0 + _ring_age / 0.45 * Race.HONK_REACH)


func _react(e: Array) -> void:
	var at := race.karts[e[1]].pos
	match e[0]:
		"box":
			if e[1] == race.me:
				_play("box", at)
		"hit":
			_say("hit", at)
			if e[1] != race.me:
				_play("hit", at, -10.0)
		"block":
			_say("block", at)
			_play("pop", at, -2.0)
		"repo":
			_play("pop", at, -2.0, 0.7)
		"downed":
			_say("downed", at)
			_play("pop", at, -2.0, 1.2)
		"cut":
			_say("cut", at)
			_play("pop", at, -2.0, 1.4)
		"yank":
			_yanks[e[1]] = [e[2], 0.6]
			_play("pop", at, -4.0, 0.8)
		"steal", "snatch":
			_say("steal", at)
			_play("pop", at, -4.0, 1.3)
		"bump":
			if e[3] > 2.0:
				_play("hit", at, lerpf(-20.0, -7.0, clampf(e[3] / 14.0, 0.0, 1.0)), 1.35 - 0.4 * clampf(e[3] / 14.0, 0.0, 1.0))
				_spark((at + race.karts[e[2]].pos) / 2.0 + Vector3.UP * 0.5, e[3])
			if e[3] > 9.0:
				_say("bump", at)
		"use":
			match e[2]:
				Race.Item.HONK:
					_say("honk", at)
					_honk(at)
				Race.Item.RED:
					_say("red", at)
					_play("honk", at, -10.0, 1.5)
				Race.Item.DRONE, Race.Item.RC:
					_play("box", at, -4.0, 0.6)
				Race.Item.BUBBLE:
					_say("pop", at)
					_play("pop", at, -2.0)
				Race.Item.CONE, Race.Item.OIL, Race.Item.HOOK:
					_play("pop", at, -10.0, 0.7)


## A puff of sparks where two karts meet.
func _spark(at: Vector3, force: float) -> void:
	if at.distance_to(race.karts[race.me].pos) > HEAR:
		return
	_sparks.position = at
	_sparks.reset_physics_interpolation()
	_sparks.initial_velocity_max = 5.0 + minf(force, 14.0) * 0.6
	_sparks.restart()


func _honk(at: Vector3) -> void:
	_play("honk", at, -3.0)
	if at.distance_to(race.karts[race.me].pos) < HEAR:
		_ring.position = at + Vector3.UP * 0.7
		_ring.reset_physics_interpolation()
		_ring_age = 0.0


func _show_chasers() -> void:
	var seen := {}
	for chaser in race.chasers:
		seen[chaser.id] = true
		var fresh := not _chasers.has(chaser.id)
		if fresh:
			_chasers[chaser.id] = ItemArt.model(chaser.kind)
			add_child(_chasers[chaser.id])
		var node: Node3D = _chasers[chaser.id]
		var right := race.track.right_at(chaser.dist)
		node.position = race.track.surface_at(chaser.dist, chaser.lateral) + Vector3.UP * chaser.height
		if chaser.kind == Race.Item.DRONE:
			node.scale = Vector3.ONE * 1.25
			node.rotation = Vector3(-0.2, atan2(-right.z, right.x), 0.12 * sin(chaser.age * 6.0))
		else:
			node.rotation = Vector3(0.03 * sin(chaser.age * 40.0), atan2(-right.z, right.x) + PI * chaser.back + 0.1 * sin(chaser.age * 9.0), 0)
		if fresh:
			node.reset_physics_interpolation()
	for id: int in _chasers.keys():
		if not seen.has(id):
			_chasers[id].queue_free()
			_chasers.erase(id)


func _show_traps(dt: float) -> void:
	var seen := {}
	for trap in race.traps:
		seen[trap.id] = true
		var flying := trap.speed > 0.0
		var node: Node3D = _traps.get(trap.id)
		# A guest can guess wrong about what was dropped.
		if node and node.get_meta("kind") != trap.kind:
			node.queue_free()
			node = null
		# Oil flies as a can and lands as a puddle.
		if node and trap.kind == Race.Item.OIL and not flying and node.get_meta("flying"):
			node.queue_free()
			node = null
		if node == null:
			node = ItemArt.slick() if trap.kind == Race.Item.OIL and not flying else ItemArt.model(trap.kind)
			node.set_meta("flying", flying)
			node.set_meta("kind", trap.kind)
			add_child(node)
			_traps[trap.id] = node
		var road := race.track.surface_at(trap.dist, trap.lateral)
		if flying:
			node.position = road + Vector3.UP * trap.height
			node.rotation = Vector3(-trap.age * 12.0, 0, 0)
		elif trap.kind == Race.Item.OIL:
			var right := (race.track.right_at(trap.dist) + Vector3.UP * race.track.bank_at(trap.dist)).normalized()
			var ahead := race.track.point_at(trap.dist + 1.5) - race.track.point_at(trap.dist - 1.5)
			var up := right.cross(ahead).normalized()
			node.transform = Transform3D(Basis(right, up, right.cross(up)), road + up * 0.07)
		else:
			node.position = road
			node.rotation = Vector3.ZERO
		if trap.age <= dt * 1.5:
			node.reset_physics_interpolation()
	for id: int in _traps.keys():
		if not seen.has(id):
			_traps[id].queue_free()
			_traps.erase(id)
