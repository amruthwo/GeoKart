extends SceneTree
## godot --headless --path game -s res://tests/test_music.gd

var _failed := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for station in Music.STATIONS:
		var right := true
		for tune: String in ["day", "night"]:
			for bpm: int in station["tempos"]:
				var stream: AudioStream = load("res://music/%s_%s_%d.ogg" % [station["id"], tune, bpm])
				right = right and stream != null and absf(stream.get_length() - 32.0 * 240.0 / bpm) < 0.02
		check(right, "%s: every tempo is exactly 32 bars long" % station["name"])
	check(Music.pace(0.0, 8) == 0 and Music.pace(0.99, 1) == Music.NOTCHES - 1, "music starts calm at the back and peaks when leading the last lap")
	check(Music.pace(0.5, 5) > Music.pace(0.1, 5) and Music.pace(0.5, 1) > Music.pace(0.5, 5), "later laps and better places both speed it up")
	check(absf(Music.moment(60.0, 0, 4, 3) * 98.0 - 60.0 * 74.0) < 0.001, "a tempo change keeps the place in the tune")
	check(AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("Effects") > 0, "music and sounds have their own volumes")
	Music.set_volume("Music", 0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music can be turned off")
	Music.set_volume("Music", 2)
	var music := Music.shared(self)
	music.play("night")
	await process_frame
	await process_frame
	music.want = 2
	var clock := 0.0
	var worst := 0.0
	var beat := 0.0
	var started := Time.get_ticks_msec()
	var hops := 0
	var last := music.now
	while clock < 16.0 and hops < 2:
		await process_frame
		clock = (Time.get_ticks_msec() - started) / 1000.0
		var tape := music._tapes[music._side]
		var here := tape.get_playback_position() * music.tempo() / 60.0
		if music.now != last:
			hops += 1
			last = music.now
			worst = maxf(worst, absf(here - beat))
		beat = here
	check(hops == 2 and music.now == 2, "the tempo climbs one step at a time (%d hops in %.1f s)" % [hops, clock])
	check(worst < 0.25, "the beat carries on through a hop (off by %.2f beats)" % worst)
	music.play("night", 3)
	await process_frame
	check(music._tapes[music._side].stream == load("res://music/lofi_night_%d.ogg" % music.tempo()), "changing the station changes the tune")
	print("FAILED %d" % _failed if _failed else "ALL GOOD")
	quit(1 if _failed else 0)
