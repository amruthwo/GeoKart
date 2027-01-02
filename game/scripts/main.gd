class_name Main
extends Node3D
## Runs a race or time trial: builds the world, steps the race and shows it.

const SETTINGS := "user://settings.cfg"

enum Phase { TITLE, RACING, PAUSED, DONE }
enum View { STANDARD, FAR, COCKPIT, BUMPER }
const VIEW_NAMES: Array[String] = ["STANDARD", "FAR", "COCKPIT", "BUMPER"]
const STYLE_NAMES: Array[String] = ["POLISHED", "INK", "POP"]
const BASE_FOV := 62.0
const MODE_NAMES: Array[String] = ["RACE", "TIME TRIAL"]
const RIVALS := 7
const DEMO_WAIT := 4.0      ## seconds after the finish before the race behind the menus starts again
const RESULTS_WAIT := 2.2   ## seconds to enjoy the finish before the results appear

## Every built-in track. The first five keep their places, because settings and tools count on them.
static var TRACKS: Array[String] = ["las_vegas", "test_loop", "san_francisco", "istanbul", "ankara"]
static var TRACK_NAMES: Array[String] = ["LAS VEGAS", "TEST LOOP", "SAN FRANCISCO", "ISTANBUL", "ANKARA"]
static var LAPS: Array[int] = [2, 3, 3, 2, 1]
static var track_index := -1  ## survives reloading the scene; tools can set it first
static var custom_id := ""    ## one of the player's own tracks instead
static var open_page := Menu.Page.HOME
static var start_now := false ## go straight to the starting grid after loading
static var _from_phone := Net.page_host() != ""   ## in a browser: a friend's phone handed out this page
static var _visited := false   ## in a browser: this page has already opened its host's lobby

var track: Track
var race: Race
var kart: KartSim      ## the player's
var pickups: Pickups
var phase := Phase.TITLE
var solo := false      ## time trial
var level := 0         ## CPU difficulty
var car := 0
var assist := false    ## steering help
var controls := Controls.new()
var bot: AutoDriver:   ## set by tools to drive without a player
	set(value):
		bot = value
		_set_phase(Phase.RACING)
var countdown := 3.0
var _start_taps: Array[int] = [0, 0, 0]   ## taps of drift on 1, 2 and 3
var _start_down := false
var _launch := 0        ## how many counts were hit, until the race takes it
var best := 0.0
var _rival: Ghost                    ## the friend's one
var _best_before := 0.0
var _record := false
var _lap_ghost: Ghost                ## the lap being driven in a time trial
var _ghosts: Array[GhostView] = []   ## the player's best one here, and a friend's

var _views: Array[KartView] = []
var _view: KartView
var _race_view: RaceView
var _drivers: Array[CpuDriver] = []
var _menu := Menu.new()
var _maker_screen: MapMaker
var _alerts := Alerts.new()
var _card := TitleCard.new()
var _night := false
var _smooth := false   ## up to 120 frames a second instead of 60
var _music: Music
var _music_level := 2
var _station := 0
var _sound_level := 2
var _done_time := 0.0
var _note_time := 0.0
var _pickup_view: PickupView
var _net: Net
var _online := false     ## in a networked race
var _here_look := 0
static var weather := 0         ## the player's choice, which may be a surprise
static var trial := false        ## a time trial was picked from the list of best times
static var _looks := {}            ## times of day picked for single races, by track. The player's own maps keep theirs
static var _race_weather := -1  ## what the next track to load gets, or -1 for the choice
var _raced := false             ## this track has been raced since it loaded
var _sky_life := Weather.new()
var _env: Environment
var _haze := 0.0      ## how thick the air is
var _speed_wait := 0.0
var _here := ""          ## the track this scene was built from, as the network names it
var _borrowed := false   ## built from the host's choice instead of the player's own
var _waiting := false    ## on the grid until everyone has loaded
var _host: HostSync
var _guest: GuestSync
var _heard: Array[Array] = []   ## events for guests, or from the host
var _finish_wait := 0.0
var _move_on := 0.0
var light_detail := false   ## for slow graphics chips: softer, a shorter view, and a steady 30 frames a second
var _detail_chosen := false
var _watched := 0.0
var _watched_frames := 0
var _sun: DirectionalLight3D
var _leaving := false    ## another track is about to load
var _name := ""
var _map := MiniMap.new()
var _showroom := Showroom.new()
var _paid := false  ## this race's prize has been handed out
var _banked := 0    ## how many of this run's coins are already in the bank
var _camera := Camera3D.new()
var _camera_yaw := 0.0
var _camera_up := Vector3.UP
var _camera_grade := 0.0
var _jolt := 0.0
var _coin_icon := CoinIcon.new()
var _hud: Dictionary[String, Label] = {}
var _said_time := 0.0
var _seen_lap := 0
var _style_quad := MeshInstance3D.new()
var _world: Node3D
var view := View.STANDARD
var style := 1


static func _static_init() -> void:
	for cup in Cups.LIST + [Cups.EXTRAS]:
		for t: Array in cup["tracks"]:
			if t[0] in TRACKS:
				LAPS[TRACKS.find(t[0])] = t[2]
			else:
				TRACKS.append(t[0])
				TRACK_NAMES.append(t[1])
				LAPS.append(t[2])


## Godot leaves A, B and Select (called Back on some gamepads) out of its menu actions.
static func _add_pad_buttons() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["ui_cancel", JOY_BUTTON_BACK]]:
		var press := InputEventJoypadButton.new()
		press.device = -1
		press.button_index = pair[1]
		if not InputMap.action_has_event(pair[0], press):
			InputMap.action_add_event(pair[0], press)


func _ready() -> void:
	_add_pad_buttons()
	if not Curtain.up:
		Curtain.raise(get_tree())
	if OS.has_feature("web_ios") or OS.has_feature("web_android"):
		# A browser doesn't count as a phone by itself, and would get a desktop's shadows: four times the memory.
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	if track_index < 0:
		track_index = clampi(saved.get_value("video", "track", 0), 0, TRACKS.size() - 1)
	if custom_id != "" and not FileAccess.file_exists(TrackShelf.path(custom_id)):
		custom_id = ""
	_net = Net.shared(get_tree())
	_here = TRACKS[track_index] if custom_id == "" else ""
	var path := TrackShelf.path(custom_id) if custom_id != "" else "res://tracks/%s.json" % TRACKS[track_index]
	if _net.racing:
		Cups.playing = false
		var key: String = _net.race["track"]
		_borrowed = key != _here
		_here = key
		path = Net.shared_path(key) if key.begins_with("shared:") else "res://tracks/%s.json" % key
	track = Track.load_file(path)
	if _net.racing and int(_net.race["look"]) > 0:
		_here_look = _net.race["look"]
		track.city["look"] = Net.LOOKS[_here_look]
	elif not _net.racing and not Cups.playing and _looks.has(_track_key()):
		track.city["look"] = _looks[_track_key()]
	weather = clampi(saved.get_value("race", "weather", 0), 0, Weather.SURPRISE)
	track.snowy = track.snowy or _here in Weather.SNOWY
	if _net.racing:
		track.weather = _net.race["weather"]
	else:
		track.weather = _race_weather if _race_weather >= 0 else Weather.settle(weather, track.snowy)
	_race_weather = -1
	Weather.tell_shaders(track.weather)
	solo = trial or bool(saved.get_value("race", "solo", false))
	_name = Net.clean_name(saved.get_value("race", "name", ""))
	if _name == "":
		_name = Net.random_name()
		_save_setting("name", _name, "race")
	assist = bool(saved.get_value("race", "assist", false))
	level = _saved_level(saved)
	Cups.restore()
	Cups.playing = Cups.playing and not Cups.run.is_empty()
	if Cups.playing:
		solo = false
		level = Cups.run["level"]
	_smooth = bool(saved.get_value("video", "smooth", false))
	light_detail = bool(saved.get_value("video", "light", false))
	_detail_chosen = saved.has_section_key("video", "light")
	Units.imperial = bool(saved.get_value("video", "imperial", Units.usual()))
	_station = clampi(saved.get_value("video", "station", 0), 0, Music.STATIONS.size() - 1)
	_music_level = clampi(saved.get_value("video", "music", 2), 0, 3)
	_sound_level = clampi(saved.get_value("video", "sound", 2), 0, 3)
	Music.set_volume("Music", _music_level)
	Music.set_volume("Effects", _sound_level)
	car = clampi(saved.get_value("race", "car", 0), 0, Garage.CARS.size() - 1)
	get_tree().quit_on_go_back = false
	BackButton.listen()
	GeoStore.sweep()
	var theme: String = track.city.get("theme", "las_vegas" if not track.city.is_empty() else "")
	var look: String = track.city.get("look", "")
	_night = look == "night" or (theme == "las_vegas" and look == "")
	if _night:
		_build_night()
	else:
		_build_light(look == "day" or (theme == "san_francisco" and look == ""))
	_music = Music.shared(get_tree())
	_music.play("night" if _night else "day", _station)
	var world: TrackView
	match theme:
		"las_vegas": world = CityView.new()
		"custom": world = CustomView.new()
		"real": world = RealView.new()
		"country": world = CountryView.new()
		"san_francisco": world = SanFranciscoView.new()
		_: world = TrackView.new()
	_world = world
	# Scenery stands still or moves with each frame, so there's nothing to smooth between physics steps.
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(world)
	world.build(track)
	Weather.dim(track.weather, _night, _sun, _env)
	Shaders.tell_light(_env)
	add_child(_sky_life)
	_sky_life.build(track, _night)
	pickups = Pickups.new(track)
	_pickup_view = PickupView.new()
	add_child(_pickup_view)
	_pickup_view.build(pickups, track.city.get("region", theme))
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 900
	_camera.near = 0.06
	add_child(_camera)
	_build_style()
	Shaders.keep(self)
	_build_hud()
	controls.reset_pressed.connect(restart)
	controls.camera_pressed.connect(func() -> void: set_view((view + 1) % VIEW_NAMES.size() as View))
	controls.map_pressed.connect(func() -> void:
		_map.whole = not _map.whole
		_save_setting("whole_map", int(_map.whole)))
	_map.whole = bool(saved.get_value("video", "whole_map", 0))
	controls.pause_pressed.connect(func() -> void: _set_phase(Phase.PAUSED))
	controls.set_tilt(bool(saved.get_value("video", "tilt", 0)))
	_menu.changed.connect(_change)
	_menu.track_picked.connect(pick_track)
	_menu.cup_pressed.connect(_play_cup)
	_menu.race_picked.connect(pick_built_in)
	_menu.trial_picked.connect(func(id: String) -> void:
		trial = true
		if id in TRACKS:
			pick_built_in(id)
		else:
			pick_track(id))
	_menu.normal_picked.connect(func() -> void: trial = false)
	_menu.ghost_pasted.connect(_welcome)
	_menu.make_pressed.connect(func() -> void: _open_maker())
	_menu.exit_pressed.connect(func() -> void:
		_save_coins()
		get_tree().quit())
	_menu.code_pasted.connect(_welcome_map)
	_menu.quit_pressed.connect(func() -> void:
		_save_coins()
		if _online:
			_net.leave()
			return
		var was_cup := Cups.playing
		if was_cup and phase == Phase.DONE:
			_count_race()
		Cups.playing = false
		phase = Phase.TITLE
		restart()
		_set_phase(Phase.TITLE)
		if was_cup:
			_menu.open(Menu.Page.CUP))
	_menu.restart_pressed.connect(func() -> void:
		restart()
		_set_phase(Phase.RACING))
	_menu.go_pressed.connect(func() -> void:
		if _online and phase == Phase.DONE:
			if _menu.unfinished == 0:
				_finish_net()
			return
		if Cups.playing and phase == Phase.DONE:
			if _count_race():
				_menu.quit_pressed.emit()
				_menu.open(Menu.Page.CUP)
			else:
				_play_cup(Cups.run["cup"], false)
			return
		if phase != Phase.PAUSED:
			# The weather is part of the scenery, so a change means loading the track again.
			# A surprise is rolled again for every race, but not between loading a track and its first one.
			var next := track.weather if weather == Weather.SURPRISE and not _raced else Weather.settle(weather, track.snowy)
			var dressed: bool = _look() == _looks.get(_track_key(), _look()) or Cups.playing
			if (next != track.weather or not dressed) and not _online:
				_save_coins()
				_race_weather = next
				start_now = true
				_load_track()
				return
			_raced = true
			phase = Phase.RACING
			restart()
		_set_phase(Phase.RACING))
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	set_view(settings.get_value("video", "camera", View.STANDARD))
	set_style(settings.get_value("video", "style", 1))
	best = Records.best(_track_key(), track.weather)
	Shop.restore()
	_connect_net()
	if not _visited and _from_phone:
		# This page came from a friend's phone, so go straight to joining their game.
		_visited = true
		open_page = Menu.Page.MULTI
	elif not _visited:
		_visited = true
		MultiPage.invited = RtcDoor.invited()
		if MultiPage.invited != "":
			open_page = Menu.Page.MULTI
	Updates.look(get_tree())
	LowerScreen.on = bool(saved.get_value("video", "lower", true))
	LowerScreen.shared(get_tree()).page.game = self
	if DisplayServer.get_name() != "headless":
		_rehearse.call_deferred()     # once the cars are there
	Curtain.built()
	if Cups.playing:
		StreetStore.prepare(get_tree(), Cups.coming(Cups.run["cup"]))
	if _net.racing:
		_join_grid()
		return
	restart()
	_set_phase(Phase.TITLE)
	_menu.open(open_page)
	_follow_link.call_deferred()
	if start_now:
		start_now = false
		_raced = true
		phase = Phase.RACING
		restart()
		_set_phase(Phase.RACING)


## Before there was an easier level, the choice was saved under another name and counted from one lower.
static func _saved_level(saved: ConfigFile) -> int:
	var old: int = saved.get_value("race", "difficulty", -1)
	return clampi(saved.get_value("race", "skill", old + 1), 0, CpuDriver.LEVELS.size() - 1)


func laps() -> int:
	if _online:
		return _net.race["laps"]
	if custom_id == "":
		return LAPS[track_index]
	return 1 if track.open else Cups.laps_for(track.length, false)


## Adds newly collected coins to the bank. Called often, so quitting mid-lap never loses coins.
func _save_coins() -> void:
	if kart == null:
		return
	var fresh := kart.collected - _banked
	if bot or phase == Phase.TITLE or fresh <= 0:
		return
	_banked = kart.collected
	Shop.bank += fresh
	Shop.keep()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and not Curtain.up:
		_follow_link.call_deferred()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_coins()
	if phase == Phase.RACING and not bot and (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST):
		_set_phase(Phase.PAUSED)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if _maker_screen:
			_maker_screen.close()
		elif phase == Phase.PAUSED:
			_set_phase(Phase.RACING)
		elif phase == Phase.DONE:
			_menu.quit_pressed.emit()
		elif not _menu.back():
			get_tree().quit()


func _set_phase(value: Phase) -> void:
	phase = value
	var racing := phase == Phase.RACING
	controls.active = racing
	_menu.visible = not racing
	if phase != Phase.DONE:
		_menu.results.clear()
	for label: Label in _hud.values():
		label.visible = racing
	_map.visible = racing
	_set_quality()
	_coin_icon.visible = racing
	_alerts.visible = racing
	if not racing:
		_card.visible = false
	_fill_menu()
	match phase:
		Phase.PAUSED: _menu.open(Menu.Page.PAUSE)
		Phase.DONE: _menu.open(Menu.Page.DONE)
		Phase.TITLE:
			if _menu.page in [Menu.Page.PAUSE, Menu.Page.DONE]:
				_menu.open(Menu.Page.SETUP)


## Phones have far sharper screens than this art needs, and drawing every pixel twice as often as
## necessary only makes heat. Menus and buttons stay at full sharpness.
func _set_quality() -> void:
	var tall := maxf(get_window().size.y, 1.0)
	var sharpness := clampf(640.0 / tall, 0.4, 0.75) if light_detail else clampf(1220.0 / tall, 0.5, 1.0)
	# Adreno graphics chips can't smooth edges and read the picture back, which the ink needs: grids of white
	# and black boxes flash up. Smoothing as well as scaling also loses them about 6 MB of memory a second.
	var smooth_edges := sharpness == 1.0 and style == 0
	if sharpness == 1.0 and not smooth_edges and tall >= 1000.0:
		sharpness = 1220.0 / tall   # drawn a little larger instead, as sharp as phones with more pixels
	get_viewport().scaling_3d_scale = sharpness
	get_viewport().msaa_3d = Viewport.MSAA_2X if smooth_edges else Viewport.MSAA_DISABLED
	_camera.far = 350.0 if light_detail else 900.0
	if _sun:
		_sun.directional_shadow_max_distance = CustomView.SHADOWS
		_sun.directional_shadow_fade_start = 0.7     # shadows come in softly
		# One picture for the first 20 m, where the cars are, and one for everything beyond.
		_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		_sun.directional_shadow_split_1 = 0.1
		# Trees up on a hillside are far from the road towards the sun, and their shadows count up close too.
		_sun.directional_shadow_pancake_size = 350.0
		_sun.shadow_normal_bias = 4.0     # with less, the far picture draws fine stripes on sunny slopes
	Music.muffle(phase == Phase.PAUSED)
	Engine.max_fps = 30 if light_detail or (phase == Phase.PAUSED and not _online) else (120 if _smooth else 60)


## Slow devices switch to light detail by themselves, once. After that it's up to the player.
func _watch_speed(dt: float) -> void:
	if light_detail or _detail_chosen or Curtain.up or _showroom.visible or _maker_screen or phase == Phase.PAUSED or DisplayServer.get_name() == "headless":
		return
	_watched += dt
	_watched_frames += 1
	if _watched < 4.0:
		return
	if _watched_frames / _watched < 42.0:
		_set_detail(true)
	_watched = 0.0
	_watched_frames = 0


func _set_detail(light: bool) -> void:
	light_detail = light
	_detail_chosen = true
	_save_setting("light", light)
	_set_quality()
	_fill_menu()


func _track_key() -> String:
	return custom_id if custom_id != "" else TRACKS[track_index]


## The time of day the track was loaded with.
func _look() -> String:
	var look: String = track.city.get("look", "")
	return look if look != "" else "day" if track.city.get("theme", "las_vegas") == "san_francisco" else "night"


func _turn_look(by: int) -> void:
	var all: Array = Net.LOOKS.slice(1)
	var look: String = all[posmod(all.find(_looks.get(_track_key(), _look())) + by, all.size())]
	_looks[_track_key()] = look
	if custom_id != "":
		TrackShelf.set_look(custom_id, look)


func _fill_menu() -> void:
	_menu.online = _online
	_menu.in_cup = Cups.playing
	_menu.player_name = _name
	_menu.car = car
	_menu.bank = Shop.bank
	_menu.track_name = track.name.to_upper() if custom_id != "" else TRACK_NAMES[track_index]
	_menu.custom = custom_id != ""
	_menu.track_id = _track_key()
	_menu.solo = solo
	_menu.next_weather = track.weather if weather == Weather.SURPRISE else Weather.settle(weather, track.snowy)
	_menu.values = {
		"track": _menu.track_name,
		"solo": MODE_NAMES[int(solo)],
		"level": "NO RIVALS" if solo else CpuDriver.LEVELS[level]["name"],
		"weather": Weather.shown(weather, track.snowy or _menu.page == Menu.Page.CUP),
		"look": Net.LOOK_NAMES[maxi(Net.LOOKS.find(_looks.get(_track_key(), _look())), 0)],
		"car": Garage.CARS[car]["name"],
		"camera": VIEW_NAMES[view],
		"style": STYLE_NAMES[style],
		"tilt": "TILT" if controls._touch_mode == Controls.Mode.TILT else "TOUCH",
		"assist": "ON" if assist else "OFF",
		"music": Music.LEVELS[_music_level],
		"station": Music.STATIONS[_station]["name"],
		"sound": Music.LEVELS[_sound_level],
		"units": Units.NAMES[int(Units.imperial)],
		"lower": "ON" if LowerScreen.on else "OFF",
		"smooth": "30 (LIGHT)" if light_detail else "120 (WARMER)" if _smooth else "60 (COOLER)",
		"detail": "LIGHT (FASTER)" if light_detail else "FULL",
	}
	_menu.refresh()


func _change(key: String, by: int) -> void:
	match key:
		"solo":
			solo = not solo
			trial = false
			_save_setting("solo", solo, "race")
		"level":
			if solo:
				return
			level = posmod(level + by, CpuDriver.LEVELS.size())
			_save_setting("skill", level, "race")
		"look": _turn_look(by)
		"weather":
			weather = posmod(weather + by, Weather.NAMES.size())
			_save_setting("weather", weather, "race")
		"car":
			car = posmod(car + by, Garage.CARS.size())
			_save_setting("car", car, "race")
		"camera": set_view(posmod(view + by, VIEW_NAMES.size()) as View)
		"style": set_style(posmod(style + by, STYLE_NAMES.size()))
		"music":
			_music_level = posmod(_music_level + by, Music.LEVELS.size())
			_save_setting("music", _music_level)
			Music.set_volume("Music", _music_level)
		"station":
			_station = posmod(_station + by, Music.STATIONS.size())
			_save_setting("station", _station)
			_music.play("night" if _night else "day", _station)
		"sound":
			_sound_level = posmod(_sound_level + by, Music.LEVELS.size())
			_save_setting("sound", _sound_level)
			Music.set_volume("Effects", _sound_level)
		"detail": _set_detail(not light_detail)
		"smooth":
			if light_detail:
				return
			_smooth = not _smooth
			_save_setting("smooth", _smooth)
			_set_quality()
		"units":
			Units.imperial = not Units.imperial
			_save_setting("imperial", Units.imperial)
		"lower":
			LowerScreen.shared(get_tree()).set_on(not LowerScreen.on)
			_save_setting("lower", LowerScreen.on)
		"assist":
			assist = not assist
			_save_setting("assist", assist, "race")
		"tilt":
			var tilt := controls._touch_mode != Controls.Mode.TILT
			controls.set_tilt(tilt)
			_save_setting("tilt", int(tilt))
	# Race settings need a fresh grid, so a paused race ends here.
	if key in ["solo", "level", "car"]:
		_save_coins()
		phase = Phase.TITLE
		restart()
		_set_phase(Phase.TITLE)
	if key == "car" and _net.role != Net.Role.OFF:
		_net.update_me(_profile())
	_fill_menu()
	if _menu.page == Menu.Page.SETUP and (key == "solo" or (key == "weather" and solo)):
		_menu.open(Menu.Page.SETUP)   # its ghosts are different ones now


func restart() -> void:
	_save_coins()
	_banked = 0
	if _online:
		_restart_online()
		return
	var cars: Array[int] = [car]
	if Cups.playing:
		cars = Cups.lineup(car)
	elif not solo:
		# Seven rivals, picked at random from the rest of the garage.
		var others: Array = range(Garage.CARS.size()).filter(func(i: int) -> bool: return i != car)
		others.shuffle()
		cars.append_array(others.slice(0, RIVALS))
	race = Race.new(track, cars, laps() if not solo else 9999 if phase == Phase.TITLE else 1, randi(), Shop.outfit(car)["ups"], 1, Cups.run.get("grid", []) if Cups.playing else [])
	if not solo:
		race.help_player()
	var look := Shop.outfit(car)
	look.erase("ups")
	var looks: Array[Dictionary] = [look]
	for i in cars.size() - 1:
		looks.append({})
	_set_up(cars, looks)


## Points everything on screen at a new race.
func _set_up(cars: Array[int], looks: Array[Dictionary]) -> void:
	kart = race.karts[race.me]
	pickups = race.pickups
	_drivers.clear()
	for i in cars.size():
		_drivers.append(CpuDriver.new(race, level, randi()))
	_pickup_view.pickups = pickups
	_pickup_view.refresh()
	if _race_view:
		_race_view.queue_free()
	_race_view = RaceView.new()
	add_child(_race_view)
	_race_view.build(race)
	_build_karts(cars, looks)
	controls.kart = kart
	_map.rivals = race.karts
	_alerts.race = race
	_map.rival_colors.clear()
	for i in cars.size():
		_map.rival_colors.append(Shop.PAINTS[looks[i].get("paint", 0)].get("color", Garage.CARS[cars[i]]["color"]))
	countdown = 0.0 if phase == Phase.TITLE else 3.0
	_start_taps = [0, 0, 0]
	_start_down = true   # a finger already down isn't a tap
	_launch = 0
	if phase != Phase.TITLE:
		_announce()
	_done_time = 0.0
	_paid = false
	_menu.prize = 0
	_note_time = 0.0
	_seen_lap = 0
	_lap_ghost = null
	_show_ghosts()
	_camera_yaw = kart.yaw


## Reuses the models unless the lineup changed.
func _build_karts(cars: Array[int], looks: Array[Dictionary]) -> void:
	if _views.map(func(v: KartView) -> Array: return [v.car, v.look]) != range(cars.size()).map(func(i: int) -> Array: return [cars[i], looks[i]]) or not _views[race.me].player:
		for old in _views:
			old.queue_free()
		_views.clear()
		for i in cars.size():
			var node := KartView.new(cars[i], i == race.me, looks[i])
			add_child(node)
			node.set_night(_night)
			_views.append(node)
		_view = _views[race.me]
		set_view(view)
	for i in _views.size():
		_views[i].set_tag(_net.race["names"][i] if _online and i != race.me and i < race.humans else "")
		_views[i].nudge = Vector3.ZERO
		_views[i].turned = 0.0
		_views[i].show_kart(race.karts[i], 1.0)
		_views[i].reset_physics_interpolation()


## For the notes a development build keeps on browsers: see guest_door.gd.
func _note_speed(dt: float) -> void:
	_speed_wait -= dt
	if _speed_wait <= 0.0:
		_speed_wait = 5.0
		var said := "%s %s frame %.1f ms, step %.1f ms x%d, draws %d, %d MB, sharp %.2f, light %s, ahead %d" % [_here.left(30), Phase.keys()[phase], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(60.0 / maxf(Engine.get_frames_per_second(), 1.0) + 0.5), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6, get_viewport().scaling_3d_scale, light_detail, _guest.tick - _guest.host_tick if _guest else 0]
		JavaScriptBridge.eval("window.GEOKART_NOTE = " + JSON.stringify(said), true)


func _physics_process(dt: float) -> void:
	if _waiting or Curtain.up:
		return
	if countdown > 0.0:
		if phase != Phase.PAUSED or _online:
			_watch_start()
			countdown -= dt
		return
	if phase == Phase.PAUSED and not _online:
		return
	if _online:
		_step_online(dt)
	else:
		_step_alone(dt)
	_show_step(dt)


func _step_alone(dt: float) -> void:
	var inputs: Array[KartInput] = []
	for i in race.karts.size():
		if i > 0 or phase != Phase.RACING or kart.finish_time > 0.0:
			inputs.append(_drivers[i].drive(race.karts[i], track))
		else:
			kart.pace = 1.0
			inputs.append(_own_input())
	race.step(inputs, dt)


func _show_step(dt: float) -> void:
	for i in _views.size():
		_views[i].show_kart(race.karts[i], dt)
	_race_view.show_step(dt)
	for e in race.events:
		if e[0] == "bump" and (e[1] == race.me or e[2] == race.me):
			_jolt = maxf(_jolt, clampf(e[3] / 16.0, 0.0, 1.0))
			if e[3] > 5.0 and phase == Phase.RACING and not bot and controls.mode != Controls.Mode.PAD:
				Input.vibrate_handheld(int(clampf(e[3] * 5.0, 25.0, 90.0)))
		elif e[0] == "hit" and e[1] == race.me:
			_jolt = 1.0
	_pickup_view.show_step(kart, dt)
	_note_time -= dt
	_said_time -= dt
	_hud["said"].modulate.a = clampf(_said_time * 3.0, 0.0, 1.0)
	if phase == Phase.RACING:
		for e in race.events:
			# It happens behind the player, so say what the hook did.
			if e[0] == "yank" and e[1] == race.me:
				_tell("STAY BACK!")
			elif e[0] == "yank" and e[2] == race.me:
				_tell("%s: STAY BACK!" % _name_of(e[1]))
			elif e[0] == "cut" and e[1] == race.me:
				_tell("YOU CUT %s'S HOOK" % _name_of(e[2]))
			elif e[0] == "cut" and e[2] == race.me:
				_tell("%s CUT YOUR HOOK" % _name_of(e[1]))
			elif e[0] == "shoved" and e[1] == race.me:
				# Whoever did it is often out of sight, and then it feels like a push from nowhere.
				_tell(("%s HONKED AT YOU" if e[3] == 1 else "%s'S BUBBLES GOT YOU") % _name_of(e[2]))
				_jolt = maxf(_jolt, 0.6)
	_music.want = _music_pace()
	if phase == Phase.TITLE:
		# The race behind the menus never runs out. Time trials have no last lap, but an A to B road still ends.
		if kart.finish_time > 0.0 or (track.open and kart.progress >= track.lap_length):
			_done_time += dt
			if _done_time > DEMO_WAIT:
				restart()
		return
	if kart.finish_time > 0.0:
		_done_time += dt
		# A guest gives the host a moment to confirm the order.
		if not _paid and not solo and not bot and (_guest == null or _done_time > 1.0):
			_paid = true
			_menu.prize = Shop.prize(kart.rank, level)
			Shop.bank += _menu.prize
			Shop.keep()
		if phase == Phase.RACING and _done_time > RESULTS_WAIT:
			_save_coins()
			_set_phase(Phase.DONE)
	if phase == Phase.DONE:
		_fill_results()
	if kart.lap > _seen_lap:
		_seen_lap = kart.lap
		_save_coins()
		if solo and not bot and (best == 0.0 or kart.last_lap < best):
			_best_before = best
			best = kart.last_lap
			_record = true
			if _lap_ghost:
				_lap_ghost.spots.append(kart.pos)
				_lap_ghost.yaws.append(kart.yaw)
				_lap_ghost.time = best
			Records.keep(_track_key(), track.weather, best, _lap_ghost)
		elif not solo and race.laps > 1 and kart.lap == race.laps - 1:
			_note("FINAL LAP!")
		_lap_ghost = null
	if solo and not bot and phase == Phase.RACING and kart.finish_time == 0.0:
		if _lap_ghost == null:
			_lap_ghost = Ghost.new()
			_lap_ghost.track = Records.road_key(_track_key())
			_lap_ghost.length = roundi(track.lap_length)
			_lap_ghost.weather = track.weather
			_lap_ghost.name = _name
			_lap_ghost.car = car
			_lap_ghost.look = Shop.outfit(car)
		_lap_ghost.note(kart)
	if solo and not bot and phase in [Phase.RACING, Phase.DONE]:
		# Slower ghosts still get to the finish.
		for g in _ghosts:
			g.show_at(kart.lap_time if kart.finish_time == 0.0 else race.time, kart.pos)


## Puts the ghosts for this track and weather on the road.
func _show_ghosts() -> void:
	for g in _ghosts:
		g.queue_free()
	_ghosts.clear()
	_rival = null
	_record = false
	_best_before = best
	if not solo or bot or phase == Phase.TITLE:
		return
	for friend: bool in [false, true]:
		var g := Records.ghost(_track_key(), track.weather, friend)
		# On a map built from newer streets the old lap may not fit anymore.
		if g and g.fits(track):
			var v := GhostView.make(g, Color(1.0, 0.62, 0.3, 0.32) if friend else Color(0.55, 0.85, 1.0, 0.3))
			add_child(v)
			_ghosts.append(v)
			if friend:
				_rival = g


func _music_pace() -> int:
	if phase != Phase.RACING or kart.finish_time > 0.0:
		return 0
	return Music.pace(kart.progress / (track.lap_length * race.laps), kart.rank, solo)


## Names the place at the start of a race.
func _announce() -> void:
	var about := "TIME TRIAL" if solo else "A TO B, %s" % Units.far(track.lap_length) if track.open else "%d %s, %s EACH" % [race.laps, "LAP" if race.laps == 1 else "LAPS", Units.far(track.lap_length)]
	if Cups.playing:
		about = "%s, RACE %d OF 4" % [Cups.all()[Cups.run["cup"]]["name"] + (" CUP" if Cups.run["cup"] < Cups.LIST.size() else ""), int(Cups.run["race"]) + 1]
	if track.weather > 0:
		about += ", IN THE " + Weather.NAMES[track.weather]
	_card.announce(_title(), Cups.where(_here), about)


func _title() -> String:
	var known := TRACKS.find(_here)
	return TRACK_NAMES[known] if known >= 0 else track.name.to_upper()


func _process(dt: float) -> void:
	_watch_speed(dt)
	if _from_phone:
		_note_speed(dt)
	Diary.keep(dt, _title(), "WAITING" if _waiting else ("RACING WITH FRIENDS" if _online else "RACING") if phase == Phase.RACING else Phase.keys()[phase], race.time if phase == Phase.RACING else 0.0)
	if phase == Phase.RACING and not _waiting and not Curtain.up:
		_card.pass_time(dt)
	var pace := clampf(kart.speed / kart.top_speed, 0, 1)
	var boosting := kart.boost_time > 0
	var fov := BASE_FOV + 8.0 * pace + (24.0 if boosting else 0.0)
	_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-(7.0 if boosting else 2.5) * dt))
	_camera_yaw = lerp_angle(_camera_yaw, kart.travel, 1.0 - exp(-5.5 * dt))
	if view == View.COCKPIT or view == View.BUMPER:
		_camera.global_transform = _view.eye(view == View.COCKPIT)
	else:
		# Dolly zoom: as the lens widens, move in so the kart stays the same size while the world stretches.
		var zoom := tan(deg_to_rad(BASE_FOV) / 2) / tan(deg_to_rad(_camera.fov) / 2)
		var reach := (10.5 if view == View.FAR else 6.6) * zoom
		var height := 1.0 + (3.8 if view == View.FAR else 2.1) * zoom
		var at := _view.get_global_transform_interpolated().origin
		var back := Vector3(sin(_camera_yaw), 0, cos(_camera_yaw))
		# Tip with the hill, or the road behind would swallow the camera on the way down.
		var grade := kart.hit.slope * -back.dot(kart.hit.forward)
		_camera_grade = lerpf(_camera_grade, grade, 1.0 - exp(-3.5 * dt))
		_camera.position = at + back * reach + Vector3.UP * (height - _camera_grade * reach * 0.8)
		# Lean a little with banked corners.
		var up := (Vector3.UP - kart.hit.right * kart.hit.bank * 0.6).normalized()
		_camera_up = _camera_up.lerp(up, 1.0 - exp(-4.0 * dt)).normalized()
		_camera.look_at(at - back * 5.0 + Vector3.UP * (1.0 + _camera_grade * 4.0), _camera_up)
	if _jolt > 0.01:
		# A short shake when something hits.
		var t := Time.get_ticks_msec() * 0.001
		_camera.h_offset = sin(t * 71.0) * 0.12 * _jolt
		_camera.v_offset = sin(t * 83.0 + 1.0) * 0.12 * _jolt
		_jolt *= exp(-7.0 * dt)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
	if Curtain.up:
		# Look all around behind the curtain, so nothing has to be prepared once the race is on.
		_camera.rotate_y(Engine.get_frames_drawn() % 6 * PI / 3.0)
	_sky_life.follow(_camera, kart.hit.index)
	_update_hud()


## Loads whichever track is chosen now, behind a picture of it.
func _load_track() -> void:
	if _leaving:
		return
	_leaving = true
	var id := TRACKS[track_index] if custom_id == "" else ""
	if _net.racing:
		id = _net.race["track"]
	var known := TRACKS.find(id)
	if known >= 0:
		Curtain.raise(get_tree(), TRACK_NAMES[known], Cups.where(id), Cups.picture(id) if Cups.where(id) != "" else null)
	else:
		var mine := TrackShelf.all().filter(func(t: Dictionary) -> bool: return t["id"] == custom_id)
		Curtain.raise(get_tree(), "CUSTOM MAP" if _net.racing or mine.is_empty() else String(mine[0]["name"]).to_upper())
	Diary.keep(9.0, TRACK_NAMES[known] if known >= 0 else "CUSTOM MAP", "LOADING", 0.0)
	# Building a track holds everything up, so let the curtain reach the screen first.
	for i in 3:
		await get_tree().process_frame
	get_tree().reload_current_scene()


## A single race on one of the built-in tracks.
func pick_built_in(id: String) -> void:
	_save_coins()
	custom_id = ""
	track_index = TRACKS.find(id)
	_save_setting("track", track_index)
	open_page = Menu.Page.SETUP
	_load_track()


## Goes to a cup's next race, or its first.
func _play_cup(cup: int, fresh: bool) -> void:
	trial = false
	if fresh or Cups.run.is_empty():
		Cups.begin(cup, level, car, RIVALS)
	Cups.playing = true
	start_now = true
	var id := Cups.track()
	if id in TRACKS:
		pick_built_in(id)
	else:
		# One made by an older version is brought up to date first.
		start_now = not TrackShelf.stale(id)
		pick_track(id, start_now)


## Banks a cup race's points. True after the last one.
func _count_race() -> bool:
	var coins := Cups.bonus(Cups.standings(race.order).find(0) + 1, Cups.run["level"]) if Cups.last_race() else 0
	var place := Cups.finish_race(race.order)
	Shop.bank += coins
	Shop.keep()
	return place > 0


## Switches to one of the player's own tracks, or back to the built-in ones with "".
## A ghost's link was tapped, and Android or the website brought it here.
func _follow_link() -> void:
	var words := Links.take()
	if words == "":
		return
	var map := MapCode.read(words)
	var ghost := GhostCode.read(words)
	if not map.is_empty():
		_welcome_map(map)
	elif ghost:
		_welcome(ghost)
	else:
		var why := GhostCode.old_news(words)
		_said_link(why if why != "" else "THAT LINK IS DAMAGED. ASK FOR IT AGAIN")


## A friend's map, maybe with their ghost on it. It's built first, unless it's here already.
func _welcome_map(map: Dictionary) -> void:
	if phase != Phase.TITLE or _online or _net.role != Net.Role.OFF or _maker_screen or _leaving:
		_said_link("OPEN %s AGAIN AFTER THIS" % map["name"].to_upper())
		return
	var id := TrackShelf.find(map["recipe"])
	if id == "":
		_open_maker("", map.merged({"id": ""}))
	elif TrackShelf.stale(id):
		_open_maker(id, map)
	elif map.has("ghost"):
		_welcome(map["ghost"], id)
	else:
		Menu.arrived = map.get("lost", "THIS MAP IS HERE ALREADY")
		Menu.from_trial = false
		trial = false
		pick_track(id)


## Keeps a friend's ghost and goes to its track, unless something is going on that shouldn't be interrupted.
func _welcome(ghost: Ghost, on := "") -> void:
	var told := Records.add_friend(ghost, on)
	var id: String = told[1]
	if id == "" or phase != Phase.TITLE or _online or _net.role != Net.Role.OFF or _maker_screen or _leaving:
		_said_link(told[0] if id == "" else "%s ON %s" % [told[0], Cups.row(id)[1]])
		return
	Menu.arrived = told[0]
	Menu.from_trial = true
	Cups.playing = false
	trial = true
	if track.weather != ghost.weather or id != _track_key() or not solo:
		weather = ghost.weather
		_save_setting("weather", weather, "race")
		open_page = Menu.Page.SETUP
		if id in TRACKS:
			pick_built_in(id)
		else:
			pick_track(id, false) if id != custom_id else _load_track()
	else:
		_menu.open(Menu.Page.SETUP)


func _said_link(words: String) -> void:
	_menu.ghost_note = words
	if phase != Phase.TITLE:
		_tell(words)
	elif _menu.page != Menu.Page.TRIAL and _net.role == Net.Role.OFF and _maker_screen == null:
		Menu.arrived = words
		_menu.open(Menu.Page.TRIAL)


func pick_track(id: String, go := false) -> void:
	if not go and id != "" and TrackShelf.stale(id):
		_open_maker(id)
		return
	if id == custom_id and not go:
		_menu.open(Menu.Page.SETUP)
		return
	_save_coins()
	custom_id = id
	open_page = Menu.Page.SETUP
	start_now = go
	_load_track()


func _open_maker(redo := "", map := {}) -> void:
	_maker_screen = MapMaker.new()
	_menu.visible = false
	get_viewport().disable_3d = true
	set_physics_process(false)
	if OS.has_feature("web"):
		_world.queue_free()   # Memory is short there, and the map needs plenty.
	_alerts.get_parent().add_child(_maker_screen)
	if redo != "":
		_maker_screen.rebuild(redo)
	elif not map.is_empty():
		_maker_screen.remake(map)
	_maker_screen.race_pressed.connect(func(id: String) -> void:
		get_viewport().disable_3d = false
		if not map.has("ghost") and not map.has("lost"):
			pick_track(id, true)
			return
		# The friend's lap is waiting on it.
		_maker_screen.queue_free()
		_maker_screen = null
		var told := Records.add_friend(map["ghost"], id) if map.has("ghost") else [map["lost"], ""]
		if told[1] != "":
			weather = map["ghost"].weather
			_save_setting("weather", weather, "race")
			Menu.from_trial = true
			trial = true
		Cups.playing = false
		Menu.arrived = told[0]
		custom_id = id
		open_page = Menu.Page.SETUP
		_load_track())
	_maker_screen.closed.connect(func() -> void:
		get_viewport().disable_3d = false
		set_physics_process(true)
		_maker_screen.queue_free()
		_maker_screen = null
		Cups.playing = false
		if OS.has_feature("web"):
			open_page = Menu.Page.MAPS
			_load_track()
			return
		_menu.visible = true
		_menu.open(Menu.Page.MAPS))


func set_view(value: View) -> void:
	view = value
	if _view == null:
		return
	_view.set_view(view == View.COCKPIT, view == View.COCKPIT or view == View.BUMPER)
	_save_setting("camera", view)


func set_style(value: int) -> void:
	style = value
	_style_quad.visible = style > 0
	_env.fog_density = 0.0 if style > 0 else _haze   # the ink look paints the haze itself
	_set_quality()
	_showroom.set_inked(style > 0)
	var m: ShaderMaterial = _style_quad.material_override
	m.set_shader_parameter("bands", 4.0 if style == 2 else 6.0)
	m.set_shader_parameter("saturation", 1.5 if style == 2 else 1.25)
	m.set_shader_parameter("line_width", 2.4 if style == 2 else 1.5)
	m.set_shader_parameter("pop", 1.0 if style == 2 else 0.0)
	_save_setting("style", style)


func _save_setting(key: String, value: Variant, section := "video") -> void:
	if bot:
		return
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	settings.set_value(section, key, value)
	settings.save(SETTINGS)


func _rehearse() -> void:
	Shaders.rehearse(_camera, self, "%s %d %s" % [_night, track.weather, light_detail])


## Whatever the race added gets kept too, before the scene is thrown away.
func _exit_tree() -> void:
	Shaders.keep(self)


func _build_style() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	_style_quad.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/style.gdshader")
	var haze := _env.fog_light_color.srgb_to_linear()
	m.set_shader_parameter("haze", Vector3(_toned(haze.r), _toned(haze.g), _toned(haze.b)))
	m.set_shader_parameter("haze_density", _env.fog_density)
	_haze = _env.fog_density
	# Drawn before sparks and flames, which would otherwise be painted over.
	m.render_priority = -128
	_style_quad.material_override = m
	_style_quad.extra_cull_margin = 16384
	_style_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_style_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.add_child(_style_quad)


## What the scene's tone curve makes of a brightness.
static func _toned(x: float) -> float:
	return ((x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.6) + 0.06) - 0.033333) * 1.729


func _build_light(bay := false) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	_sun = sun
	add_child(sun)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.13, 0.3, 0.68)
	sky_material.sky_horizon_color = Color(1.0, 0.72, 0.5)
	sky_material.ground_horizon_color = Color(0.85, 0.62, 0.48)
	sky_material.ground_bottom_color = Color(0.2, 0.22, 0.2)
	sky_material.sky_curve = 0.12
	if bay:
		# Bright afternoon with a bank of sea haze on the horizon.
		sun.rotation_degrees = Vector3(-42, -118, 0)
		sun.light_color = Color(1.0, 0.92, 0.78)
		sun.light_energy = 0.8
		sky_material.sky_top_color = Color(0.12, 0.42, 0.82)
		sky_material.sky_horizon_color = Color(0.8, 0.88, 0.93)
		sky_material.ground_horizon_color = Color(0.8, 0.88, 0.93)
		sky_material.ground_bottom_color = Color(0.6, 0.72, 0.8)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.72, 0.55)
	env.fog_density = 0.0016
	if bay:
		env.fog_light_color = Color(0.76, 0.85, 0.91)
		env.fog_density = 0.0006
		env.fog_sky_affect = 0.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.74, 0.76, 0.9)
		env.ambient_light_energy = 0.42
	var node := WorldEnvironment.new()
	node.environment = env
	_env = env
	add_child(node)


func _build_night() -> void:
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, 35, 0)
	moon.light_color = Color(0.62, 0.68, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	_sun = moon
	add_child(moon)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.015, 0.012, 0.07)
	sky_material.sky_horizon_color = Color(0.42, 0.13, 0.38)
	sky_material.ground_horizon_color = Color(0.3, 0.1, 0.3)
	sky_material.ground_bottom_color = Color(0.03, 0.02, 0.08)
	sky_material.sky_curve = 0.09
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.42, 0.75)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.2, 0.07, 0.24)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = env
	_env = env
	add_child(node)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_alerts.camera = _camera
	_alerts.controls = controls
	layer.add_child(_alerts)
	layer.add_child(_card)
	layer.add_child(controls)
	_showroom.visible = false
	layer.add_child(_showroom)
	layer.add_child(_menu)
	_menu.opened.connect(func(page: Menu.Page) -> void:
		# The race isn't drawn behind the showroom, which keeps the phone cool.
		_showroom.visible = page == Menu.Page.GARAGE
		_showroom.alone = _menu._garage_below != null
		get_viewport().disable_3d = _showroom.visible
		# Cups are always races, whatever single races were set to.
		if page == Menu.Page.CUP and solo:
			solo = false
			_fill_menu())
	_menu.dressed.connect(func(look: Dictionary) -> void: _showroom.show_car(car, look))
	_label(layer, "place", 92, Control.PRESET_TOP_LEFT, Vector2(56, 2))
	_label(layer, "lap", 34, Control.PRESET_TOP_LEFT, Vector2(60, 106))
	_label(layer, "coins", 40, Control.PRESET_TOP_LEFT, Vector2(112, 158))
	_coin_icon.position = Vector2(82, 184)
	layer.add_child(_coin_icon)
	_label(layer, "bank", 24, Control.PRESET_TOP_LEFT, Vector2(60, 212))
	layer.add_child(_map)
	_map.setup(track)
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -MiniMap.RADIUS * 2 - 122
	_map.offset_right = -122
	_map.offset_top = 24
	_map.offset_bottom = 24 + MiniMap.RADIUS * 2
	controls.mini_map = _map
	_label(layer, "said", 22, Control.PRESET_CENTER_TOP, Vector2(-330, 26))
	_label(layer, "tip", 32, Control.PRESET_CENTER_TOP, Vector2(-330, 262))
	_label(layer, "start", 28, Control.PRESET_CENTER_BOTTOM, Vector2(-330, -222))
	_label(layer, "count", 170, Control.PRESET_CENTER, Vector2(-400, -230))


func _name_of(id: int) -> String:
	if _online and id < _net.race["names"].size() and _net.race["names"][id] != "":
		return _net.race["names"][id]
	return Garage.CARS[_views[id].car]["name"]


func _note(words: String, lasts := 1.8) -> void:
	_hud["count"].text = words
	_note_time = lasts


## Smaller, at the top, for things that happen all the time.
func _tell(words: String) -> void:
	_hud["said"].text = words
	_said_time = 1.8


static func ordinal(n: int) -> String:
	return "%d%s" % [n, ["TH", "ST", "ND", "RD"][n] if n < 4 else "TH"]


func _fill_results() -> void:
	_menu.bank = Shop.bank
	_menu.results.clear()
	_menu.medal = 0
	_menu.record = solo and _record
	if solo:
		_menu.results.append(["", "YOUR TIME", clock(kart.last_lap), true])
		if _best_before > 0.0:
			_menu.results.append(["", "OLD BEST" if _record else "YOUR BEST", _apart(_best_before), false])
		if _rival:
			_menu.results.append(["", "%s'S GHOST" % (_rival.name if _rival.name != "" else "FRIEND"), _apart(_rival.time), false])
		return
	if Cups.playing:
		var sums := Cups.totals(race.order)
		var table := Cups.standings(race.order)
		for i in table.size():
			var id: int = table[i]
			_menu.results.append([ordinal(i + 1), Garage.CARS[_views[id].car]["name"], "+%d     %d" % [Cups.POINTS[race.karts[id].rank - 1], sums[id]], id == race.me])
		var place := table.find(0) + 1
		if Cups.last_race() and place <= 3:
			_menu.medal = place
			_menu.cup_bonus = Cups.bonus(place, Cups.run["level"])
		return
	for id in race.order:
		var k := race.karts[id]
		_menu.results.append([ordinal(k.rank), _net.race["names"][id] if _online else Garage.CARS[_views[id].car]["name"], clock(k.finish_time), id == race.me])


## A time to beat, and how far off this one was.
func _apart(time: float) -> String:
	return "%+.2f     %s" % [kart.last_lap - time, clock(time)]


func _label(parent: Node, key: String, font_size: int, preset: Control.LayoutPreset, offset: Vector2) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.15))
	label.set_anchors_preset(preset)
	label.offset_left = offset.x
	label.offset_top = offset.y
	if preset != Control.PRESET_TOP_LEFT:
		label.offset_right = -offset.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	_hud[key] = label


func _update_hud() -> void:
	_hud["place"].text = clock(kart.lap_time) if solo else ordinal(kart.rank)
	_hud["place"].modulate = Color(1.0, 0.85, 0.25) if solo or kart.rank == 1 else Color.WHITE
	if solo:
		_hud["lap"].text = "BEST %s" % clock(best) + ("    %s %s" % [_rival.name if _rival.name != "" else "FRIEND", clock(_rival.time)] if _rival else "")
		if kart.finish_time > 0.0:
			_hud["place"].text = clock(kart.last_lap)
	else:
		_hud["lap"].text = "LAP %d/%d    %s" % [mini(kart.lap + 1, race.laps), race.laps, clock(race.time)]
	if track.open and not solo:
		_hud["lap"].text = "%s TO GO    %s" % [Units.left(maxf(track.lap_length - kart.progress, 0.0)), clock(race.time)]
	_hud["coins"].text = "%d/%d" % [kart.coins, KartSim.MAX_COINS]
	_hud["bank"].text = "BANK %d" % (Shop.bank + kart.collected - _banked)
	_map.follow(kart)
	_hud["coins"].modulate = Color(1.0, 0.85, 0.3) if kart.coins == KartSim.MAX_COINS else Color.WHITE
	if _online and _waiting:
		_hud["tip"].text = "WAITING FOR %s" % ("%d MORE" % _net.loading() if _host and _net.loading() > 0 else "EVERYONE")
	elif _guest and _guest.host_tick > 0 and _guest.tick - _guest.host_tick > GuestSync.PATIENCE:
		_hud["tip"].text = "WAITING FOR THE HOST..."
	else:
		_hud["tip"].text = ""
	_hud["start"].text = "DOUBLE-TAP DRIFT ON 3, 2 AND 1 FOR A FAST START" if countdown > 0.0 and not _waiting and not bot else ""
	var beat := clampi(ceili(countdown) - 1, 0, 2)
	_hud["count"].modulate = Color(1.0, 0.85, 0.25) if countdown > 0.0 and _start_taps[beat] in [2, 3] else Color.WHITE
	if _waiting:
		_hud["count"].text = ""
	elif countdown > 0.0:
		_hud["count"].text = str(ceili(countdown))
	elif race.time < 0.8 and _note_time <= 0.0:
		_hud["count"].text = "GO!"
	elif kart.finish_time > 0.0:
		_hud["count"].text = ("NEW RECORD!" if _record else "FINISH!") if solo else "WINNER!" if kart.rank == 1 else "%s PLACE" % ordinal(kart.rank)
	elif _note_time <= 0.0:
		_hud["count"].text = ""


static func clock(seconds: float) -> String:
	if seconds <= 0.0:
		return "--"
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60)]


# --- Multiplayer

func _profile() -> Dictionary:
	var out := Shop.outfit(car)
	out["name"] = _name
	out["car"] = car
	return out


func _connect_net() -> void:
	_menu.net = _net
	_net.started.connect(_on_net_started)
	_net.go.connect(_on_net_go)
	_net.lobby_opened.connect(_on_net_lobby)
	_net.ended.connect(_on_net_ended)
	_net.race_message.connect(_on_net_race)
	_net.race_events.connect(_on_net_events)
	_net.left.connect(_on_net_left)
	_menu.multi_opened.connect(func(page: MultiPage) -> void:
		page.name_picked.connect(func(to: String) -> void:
			_name = to
			_save_setting("name", to, "race")
			_fill_menu())
		page.host_pressed.connect(func() -> void:
			MultiPage.notice = ""
			if not _net.host(_profile()):
				MultiPage.notice = "COULDN'T START A GAME. IS GEOKART ALREADY HOSTING?"
				return
			_net.rules["level"] = level
			_share(custom_id if custom_id != "" and not TrackShelf.stale(custom_id) else TRACKS[track_index])
			_menu.open(Menu.Page.MULTI))
		page.join_pressed.connect(func(address: String) -> void:
			MultiPage.notice = ""
			if not _net.join(address, _profile()):
				MultiPage.notice = "COULDN'T CONNECT. CHECK YOUR WI-FI"
				return
			_menu.open(Menu.Page.MULTI))
		page.leave_pressed.connect(func() -> void: _net.leave())
		page.start_pressed.connect(_net.start)
		page.car_turned.connect(func(by: int) -> void: _change("car", by))
		page.track_wanted.connect(func() -> void: _menu.open(Menu.Page.HOST_CUP if _net.rules["mode"] == Net.Mode.CUP else Menu.Page.HOST_TRACK))
		page.keep_pressed.connect(_keep_map)
		page.rule_turned.connect(_turn_rule))
	_menu.host_track.connect(func(id: String) -> void:
		if TrackShelf.stale(id):
			# Bring it up to date first. The lobby waits.
			_open_maker(id)
			return
		_share(id)
		_menu.open(Menu.Page.MULTI))
	_menu.host_cup.connect(func(which: int) -> void:
		var cup := Cups.all()[which]
		var ids: Array = cup["tracks"].map(func(t: Array) -> String: return t[0])
		if not Cups.whole(which) or ids.any(TrackShelf.stale):
			return
		_net.begin_cup(cup["name"] + ("" if cup.has("mine") else " CUP"), ids)
		_share(ids[0])
		_menu.open(Menu.Page.MULTI))
	_net.ballot_wanted.connect(func() -> void:
		var ids: Array = TRACKS.filter(func(t: String) -> bool: return t != "test_loop" and t != _here)
		ids.append_array(TrackShelf.all().map(func(t: Dictionary) -> String: return t["id"]).filter(func(t: String) -> bool: return not TrackShelf.stale(t)))
		ids.shuffle()
		_net.open_ballot(ids.slice(0, 4).map(func(t: String) -> Array: return [t, Cups.row(t)[1]])))
	_net.ballot_won.connect(_share)


func _turn_rule(key: String, by: int) -> void:
	match key:
		"mode": _net.set_mode(posmod(_net.rules["mode"] + by, Net.Mode.size()))
		"level": _net.set_rule(key, posmod(_net.rules["level"] + by, CpuDriver.LEVELS.size()))
		"weather": _net.set_rule(key, posmod(_net.rules["weather"] + by, Weather.NAMES.size()))
		"look": _net.set_rule(key, posmod(_net.rules["look"] + by, Net.LOOKS.size()))
		_: _net.set_rule(key, not _net.rules[key])


## Host: the track everyone races next, built in or the player's own.
func _share(id: String) -> void:
	var row := Cups.row(id)
	_net.rules["snowy"] = id in Weather.SNOWY
	if not id in TRACKS:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TrackShelf.path(id)))
		_net.rules["snowy"] = data is Dictionary and Weather.snows_on(data)
	if id == "test_loop":
		row = [id, "TEST LOOP", 3, ""]
	if not _net.set_track(id, row[1], row[2], "" if id in TRACKS else TrackShelf.path(id)):
		_net.set_track(TRACKS[0], TRACK_NAMES[0], LAPS[0])


## Guest: saves the host's map with the player's own.
func _keep_map() -> void:
	var key: String = _net.rules["track"]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Net.shared_path(key)))
	if not data is Dictionary or not data.get("name") is String:
		return
	# Only what a map code can say about the route is trusted, so it can be brought up to date later.
	var recipe := {}
	if data.get("recipe") is Dictionary and data["recipe"].get("way") is float:
		recipe = MapCode.read(MapCode.write(data)).get("recipe", {})
	data.erase("recipe")
	if not recipe.is_empty():
		data["recipe"] = recipe
	for field: Array in [["length", 0.0], ["open", false], ["climb", 0.0]]:
		if typeof(data.get(field[0])) != typeof(field[1]):
			data[field[0]] = field[1]
	data["name"] = String(data["name"]).left(40)
	if TrackShelf.save(data) != "":
		MultiPage.kept = key
	_menu.open(Menu.Page.MULTI)


## Host: everyone back to the lobby, with points counted and the next track ready in a cup.
func _finish_net() -> void:
	var next := ""
	if _net.rules["mode"] == Net.Mode.CUP and not _net.cup.is_empty():
		if _net.score_cup(race.order):
			next = _net.cup["ids"][_net.cup["at"]]
		else:
			_net.cup = {}
	_net.finish()
	if next != "":
		_share(next)


func _on_net_started() -> void:
	_save_coins()
	if _net.race["track"] == _here and _net.race["look"] == _here_look and _net.race["weather"] == track.weather:
		_join_grid()
	else:
		_load_track()


## The world is ready: line up and wait for the others.
func _join_grid() -> void:
	_online = true
	_waiting = true
	solo = false
	phase = Phase.RACING
	restart()
	_set_phase(Phase.RACING)
	_report_loaded()


func _report_loaded() -> void:
	await get_tree().process_frame
	while is_inside_tree() and Curtain.up:
		await get_tree().process_frame
	if is_inside_tree() and _online:
		_net.loaded()


func _restart_online() -> void:
	var plan := _net.race
	var people: int = plan["people"]
	race = Race.new(track, plan["cars"], plan["laps"], plan["seed"], plan["ups"] if people > 1 else plan["ups"][0], people)
	race.me = plan["seat"]
	level = plan["level"]
	_heard.clear()
	_finish_wait = 0.0
	_move_on = 0.0
	_menu.unfinished = people
	if _net.role == Net.Role.HOST:
		var guests: Array[int] = []
		for i in range(1, people):
			guests.append(i)
		_host = HostSync.new(race, guests)
	else:
		_guest = GuestSync.new(race, race.me)
		_guest.replays = _net.race["replays"]
	_set_up(plan["cars"], plan["looks"])
	for i in race.humans:
		race.karts[i].pace = 1.0


func _on_net_go(trip: float) -> void:
	if not _online:
		return
	_waiting = false
	# Guests start a touch early, because their driving takes time to reach the host.
	countdown = 3.0 - trip - (0.05 if _guest else 0.0)


func _on_net_race(seat: int, bytes: PackedByteArray) -> void:
	if _host:
		_host.take(seat, bytes)
	elif _guest:
		_guest.take(bytes)


func _on_net_events(list: Array) -> void:
	if _guest:
		_heard.append_array(list)


func _on_net_left(seat: int) -> void:
	if _host and _host.seats.has(seat):
		_host.seats[seat].gone = true
		_note("%s LEFT" % _net.race["names"][seat], 2.0)


func _on_net_lobby() -> void:
	_save_coins()
	_stop_online()
	phase = Phase.TITLE
	restart()
	_set_phase(Phase.TITLE)
	_menu.open(Menu.Page.MULTI)


func _on_net_ended(why: String) -> void:
	_save_coins()
	MultiPage.notice = why
	var was_racing := _online
	_stop_online()
	if _borrowed or _here_look > 0 or (was_racing and track.weather > 0):
		# Back to the player's own track behind the menus.
		open_page = Menu.Page.MULTI
		_load_track()
		return
	if was_racing:
		phase = Phase.TITLE
		restart()
		_set_phase(Phase.TITLE)
	_menu.open(Menu.Page.MULTI)


func _stop_online() -> void:
	_online = false
	_waiting = false
	_host = null
	_guest = null
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	solo = bool(saved.get_value("race", "solo", false))
	level = _saved_level(saved)


## What the player on this phone is doing. The race carries on behind the pause menu, so hands come off.
func _own_input() -> KartInput:
	if bot:
		return bot.drive(kart, track)
	var input := controls.read() if phase == Phase.RACING else KartInput.new()
	if assist and phase == Phase.RACING:
		input.steer = Assist.steer(kart, track, input.steer)
	input.launch = _launch
	if _launch > 0:
		_note(["GOOD START!", "GREAT START!", "PERFECT START!"][_launch - 1], 1.2)
	_launch = 0
	return input


## Counts taps of drift during the countdown. Two on a count earns part of a fast start. Mashing doesn't.
func _watch_start() -> void:
	if phase != Phase.RACING or bot:
		return
	var down := controls.read().drift
	var beat := clampi(ceili(countdown) - 1, 0, 2)
	if down and not _start_down:
		_start_taps[beat] += 1
		if _start_taps[beat] == 2 and controls.mode != Controls.Mode.PAD:
			Input.vibrate_handheld(30, 0.6)
	_start_down = down
	_launch = 0
	for taps in _start_taps:
		_launch += int(taps == 2 or taps == 3)


func _step_online(dt: float) -> void:
	if _host:
		_step_host(dt)
	else:
		_step_guest(dt)


func _step_host(dt: float) -> void:
	var inputs: Array[KartInput] = []
	for i in race.karts.size():
		var one := race.karts[i]
		var theirs: KartInput = _host.input_for(i) if _host.seats.has(i) else null
		if i >= race.humans or one.finish_time > 0.0 or (theirs and _host.away(i)):
			inputs.append(_drivers[i].drive(one, track))
		else:
			one.pace = 1.0
			inputs.append(theirs if theirs else _own_input())
	_host.step(inputs, dt)
	for id: int in _host.nudges:
		_views[id].nudge = _host.nudges[id]
		_views[id].turned = _host.turns[id]
	_heard.append_array(race.events.duplicate(true))
	if _host.due():
		var body := _host.snapshot()
		for seat: int in _host.seats:
			if not _host.seats[seat].gone:
				_net.send_race(seat, _host.address(seat, body))
		if not _heard.is_empty():
			_net.send_events(_heard)
			_heard.clear()
	# People still on the road, not counting anyone who left or has been at it far too long.
	var racing := 0
	for i in race.humans:
		racing += int(race.karts[i].finish_time <= 0.0 and not (_host.seats.has(i) and _host.away(i)))
	_finish_wait += dt if kart.finish_time > 0.0 else 0.0
	_menu.unfinished = racing if _finish_wait < 60.0 else 0
	# Endless games move on by themselves once everyone has seen the results.
	if _net.rules["mode"] == Net.Mode.VOTE and phase == Phase.DONE and _menu.unfinished == 0:
		_move_on += dt
		if _move_on > 12.0:
			_finish_net()


## Our own actions show at once. The host has the last word on everything else.
const OURS: Array[String] = ["box", "bump", "use", "draft", "guard", "miss"]


func _step_guest(dt: float) -> void:
	_guest.step(_own_input(), dt)
	if _guest.tick % 2 == 0:
		_net.send_race(0, _guest.message())
	var ours := func(e: Array) -> bool: return e[0] in OURS and (e[1] == race.me or (e[0] == "bump" and e[2] == race.me))
	race.events.clear()
	race.events.append_array(_guest.events.filter(ours))
	race.events.append_array(_heard.filter(func(e: Array) -> bool: return not ours.call(e) and e[1] < race.karts.size() and (e[0] != "bump" or e[2] < race.karts.size())))
	_heard.clear()
	for i in _views.size():
		_views[i].nudge = _guest.nudges[i]
		_views[i].turned = _guest.turns[i]
