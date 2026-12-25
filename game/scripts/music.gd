class_name Music
extends Node
## The lo-fi soundtrack. Each tune is recorded at five tempos, and the music hops between them on a
## bar line, so it gets faster as the race heats up without changing pitch.

const TEMPOS: Array[int] = [74, 80, 86, 92, 98]
const LEVELS: Array[String] = ["OFF", "LOW", "MEDIUM", "HIGH"]
const VOLUMES: Array[float] = [-80.0, -16.0, -9.0, -3.0]
const HOLD := 2             ## bars to stay at one tempo before the next hop
const BLEND := 0.12

static var _shared: Music

var tune := ""
var now := 0                ## tempo being played
var want := 0               ## tempo asked for
var _tapes: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _side := 0
var _bar := 0
var _held := 0


## One player for the whole game, so the music carries on while tracks load.
static func shared(tree: SceneTree) -> Music:
	if _shared == null:
		_shared = Music.new()
		_shared.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_shared)
	return _shared


## How lively the music should be: up a notch each third of the race, in the top three, and in the lead.
static func pace(progress: float, place: int, alone := false) -> int:
	var heat := int(clampf(progress, 0.0, 0.999) * 3.0)
	if alone:
		heat += 1
	else:
		heat += int(place <= 3) + int(place == 1)
	return clampi(heat, 0, TEMPOS.size() - 1)


## The same musical moment in a version at another tempo.
static func moment(at: float, from: int, to: int) -> float:
	return at * TEMPOS[from] / TEMPOS[to]


static func set_volume(bus: String, level: int) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, level == 0)
	AudioServer.set_bus_volume_db(i, VOLUMES[level] + (3.0 if bus == "Effects" else 0.0))


## Sounds as if it's playing in the next room, for the pause menu.
static func muffle(on: bool) -> void:
	var i := AudioServer.get_bus_index("Music")
	if i >= 0:
		AudioServer.set_bus_effect_enabled(i, 0, on)


func _init() -> void:
	for tape in _tapes:
		tape.bus = "Music"
		add_child(tape)


func _ready() -> void:
	if tune != "":
		_start(0.0)


func play(which: String) -> void:
	if which == tune:
		return
	tune = which
	now = want
	if is_inside_tree():
		_tapes[1 - _side].stop()
		_start(0.0)


func _start(at: float) -> void:
	var stream: AudioStreamOggVorbis = load("res://music/%s_%d.ogg" % [tune, TEMPOS[now]])
	stream.loop = true
	_tapes[_side].stream = stream
	_tapes[_side].volume_db = 0.0
	_tapes[_side].play(fmod(at, stream.get_length()))
	_bar = int(at * TEMPOS[now] / 240.0)
	_held = 0


func _process(dt: float) -> void:
	var tape := _tapes[_side]
	var other := _tapes[1 - _side]
	if other.playing:
		other.volume_db -= 60.0 * dt / BLEND
		if other.volume_db < -60.0:
			other.stop()
	if not tape.playing:
		return
	var at := tape.get_playback_position()
	var bar := int(at * TEMPOS[now] / 240.0)
	if bar == _bar:
		return
	_bar = bar
	_held += 1
	if want != now and _held >= HOLD:
		var from := now
		# One step at a time, so it builds.
		now += signi(want - now)
		_side = 1 - _side
		_start(moment(at + AudioServer.get_time_since_last_mix(), from, now))
