class_name Weather
extends Node3D
## Rain and snow: how they fall, and how they change the light. What they do to the tires is in KartSim, and
## the shaders whiten or wet everything themselves through two global values.

enum { CLEAR, RAIN, SNOW }
const NAMES: Array[String] = ["CLEAR", "RAIN", "SNOW", "SURPRISE"]
const SURPRISE := 3

var kind := CLEAR
var _track: Track
var _covered := PackedByteArray()   ## 1 where the road runs through a tunnel
var _sound: AudioStreamPlayer
var _drops := MeshInstance3D.new()


## Built-in tracks where it snows, if not every year.
const SNOWY: Array[String] = ["grandcanyon", "istanbul", "cappadocia", "ankara", "bosphorus", "tokyo", "seoul", "yosemite", "dragon", "pikespeak", "prague", "edinburgh", "reykjavik", "irohazaka", "tianmen", "trollstigen", "gotthard", "transfagarasan", "stelvio", "paris", "london", "osaka", "glockner", "greenhell", "haruna", "lapaz", "crownrange", "atlantic"]
## Milder winters than elsewhere this far from the equator: south, north, west, east, and by how many degrees.
const MILD: Array[Array] = [[34.0, 44.5, -10.0, 20.0, 7.0], [34.0, 40.0, 20.0, 36.5, 7.0], [32.0, 42.5, -125.0, -117.0, 7.0], [30.0, 37.0, -117.0, -110.0, 7.0], [26.0, 29.5, 80.0, 90.0, 5.0], [-48.0, -25.0, -180.0, 180.0, 4.0]]


## A real kind of weather for a choice that may be a surprise. Half of those are clear. Where it never snows,
## it rains instead.
static func settle(choice: int, snowy: bool) -> int:
	if choice == SURPRISE:
		return ([CLEAR, CLEAR, RAIN, SNOW] if snowy else [CLEAR, RAIN]).pick_random()
	return RAIN if choice == SNOW and not snowy else clampi(choice, CLEAR, SNOW)


## How a choice reads for a track.
static func shown(choice: int, snowy: bool) -> String:
	return "RAIN (NO SNOW HERE)" if choice == SNOW and not snowy else NAMES[choice]


## Whether it's likely to snow in winter: a rough guess at the coldest month, from latitude and height.
static func snows(lat: float, lon: float, high: float) -> bool:
	var cold := 27.0 - maxf(absf(lat) - 10.0, 0.0) * 0.75 - maxf(high, 0.0) * 0.005
	for m in MILD:
		if lat > m[0] and lat < m[1] and lon > m[2] and lon < m[3]:
			cold += m[4]
	return cold <= 8.0


## The same for a custom map, which knows where its first point is.
static func snows_on(map: Dictionary) -> bool:
	var recipe: Variant = map.get("recipe")
	if not recipe is Dictionary:
		return false
	for list: Variant in [recipe.get("stops"), recipe.get("line")]:
		if list is Array and not list.is_empty() and list[0] is Array and list[0].size() >= 2:
			var lat := rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * float(list[0][1])))))
			var city: Variant = map.get("city")
			return snows(lat, float(list[0][0]) * 360.0 - 180.0, float(city.get("high", 0.0)) if city is Dictionary else 0.0)
	return false


static func tell_shaders(what: int) -> void:
	RenderingServer.global_shader_parameter_set("wet", 1.0 if what == RAIN else 0.0)
	RenderingServer.global_shader_parameter_set("snow", 1.0 if what == SNOW else 0.0)


## One mesh, moved entirely by its shader, that always surrounds the camera.
func build(track: Track, night: bool) -> void:
	kind = track.weather
	_track = track
	if kind == CLEAR:
		return
	_covered = Ground.in_tunnel(track)
	var spots := PackedVector3Array()
	var corners := PackedVector2Array()
	var order := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 700 if kind == RAIN else 900:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			spots.append(at)
			corners.append(c)
		for k: int in [0, 1, 2, 0, 2, 3]:
			order.append(i * 4 + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/falling.gdshader")
	m.set_shader_parameter("flakes", 1.0 if kind == SNOW else 0.0)
	m.set_shader_parameter("tint", Color(0.8, 0.86, 1.0, 0.45 if night else 0.75) if kind == RAIN else Color(0.85, 0.88, 1.0, 0.85) if night else Color(1.0, 1.0, 1.0, 1.0))
	_drops.mesh = mesh
	_drops.material_override = m
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_drops)
	if kind == RAIN:
		_sound = AudioStreamPlayer.new()
		var loop: AudioStreamWAV = load("res://sounds/rain.wav").duplicate()
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = loop.data.size() / 2
		_sound.stream = loop
		_sound.bus = "Effects"
		_sound.volume_db = -26.0
		add_child(_sound)
		_sound.play()


## Nothing falls inside a tunnel.
func follow(camera: Camera3D, index: int) -> void:
	if kind == CLEAR:
		return
	_drops.global_position = camera.global_position
	_drops.visible = _covered.is_empty() or _covered[index] == 0
	if _sound:
		_sound.volume_db = move_toward(_sound.volume_db, -26.0 if _drops.visible else -45.0, 1.5)


static func dim(what: int, night: bool, sun: DirectionalLight3D, env: Environment) -> void:
	if what == CLEAR:
		return
	var haze := Color(0.5, 0.55, 0.62) if what == RAIN else Color(0.6, 0.67, 0.78)
	if night:
		haze = haze * 0.2 + Color(0.02, 0.01, 0.07)
	haze.a = 1.0
	sun.light_energy *= 0.4 if what == RAIN else 0.55
	sun.light_color = sun.light_color.lerp(Color(0.85, 0.9, 1.0), 0.7)
	env.fog_light_color = haze
	env.fog_density = 0.005 if what == RAIN else 0.0065
	env.fog_sky_affect = 0.75
	if not night:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.72, 0.78, 0.9)
		env.ambient_light_energy = 0.62 if what == RAIN else 0.6
	var paint := env.sky.sky_material as ProceduralSkyMaterial
	paint.sky_top_color = paint.sky_top_color.lerp(haze * (0.75 if what == RAIN else 0.95), 0.85)
	paint.sky_horizon_color = haze
	paint.ground_horizon_color = haze
