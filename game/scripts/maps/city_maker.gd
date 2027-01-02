class_name CityMaker
extends CityCountry
## Makes a race on the real streets of a real city. Rules, not hand work: streets are as wide as the space between their
## buildings, the race follows the real slopes, and every street it doesn't take is closed where it meets the race.
## Works in small steps, so a phone or browser never stalls. x is east, y is south, in meters.
## The first version of these rules was tools/make_real_city.py.


## `land` gives the height of the real land at a point.
func _init(where: Dictionary, ways: Array, houses: Array, extra: Dictionary, land: Callable) -> void:
	place = where
	_ways = ways
	_houses = houses
	_extra = extra
	_land = land
	_sloping = place.get("sloping", false)
	_steep = place.get("steepest", STEEP)
	_level = LEAN_LEVEL if _sloping else STRAIGHT_LEVEL
	_rng.seed = 5
	_plan = [
		["streets", 1, _cut_streets], ["route", 1, _find_route], ["town", 1, _read_town], ["smooth", 1, _smooth_route], ["country", 1, _find_country], ["land frame", 1, _frame_land], ["land", -1, _keep_land], ["towers", 1, _drop_towers], ["peaks", 1, _raise_peaks],
		["houses", -2, _read_house], ["widths", 0, _measure], ["set widths", 1, _set_widths], ["looks", 1, _find_looks],
		["levels", 0, _set_level], ["turns", 1, _find_turns], ["clear", 0, _clear_race], ["beside", 1, _fit_beside], ["heights", 1, _set_heights],
		["hills", 0, _find_hill], ["banks", 1, _bank_race], ["dig", 1, _dig_decks], ["forks", 1, _follow_race], ["stacked", 1, _part_stacked], ["straights", 1, _shorten_straights], ["ground", 1, _index], ["course", 1, _make_course], ["areas", 1, _make_areas],
		["sights", 1, _make_sights], ["mosques", 1, _make_monuments], ["lots", 1, _fill_lots], ["buildings", -2, _stand_house], ["edges", 0, _find_edges], ["close", 1, _join_edges], ["neon", 1, _light_up],
		["paint", 0, _paint_street], ["rails", 1, _lay_rails], ["arrows", 1, _paint_arrows], ["signals", 1, _hang_signals],
		["things", 0, _line_street], ["slopes", 1, _dress_slopes], ["roadsides", 1, _dress_edges], ["uses", 1, _read_uses], ["farms", 1, _farm], ["trees", 1, _plant], ["woods", 1, _grow_country], ["freeway signs", 1, _sign_freeways], ["lawns", 1, _lay_lawns], ["finish", 1, _finish],
	]


## Works for about this long, and says whether it's done.
func work(ms: float) -> bool:
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	while _step < _plan.size() and problem == "":
		var step: Array = _plan[_step]
		var many: int = step[1]
		if many < 0:
			many = _land_rows if many == -1 else _houses.size()
		elif many == 0:
			many = _boxes.size() if step[0] == "edges" else _chains.size()
		var from := Time.get_ticks_usec()
		while _i < many:
			step[2].call(_i)
			_i += 1
			if Time.get_ticks_usec() > until or problem != "":
				break
		times[step[0]] = times.get(step[0], 0) + Time.get_ticks_usec() - from
		if _i >= many:
			_i = 0
			_step += 1
		if Time.get_ticks_usec() > until:
			break
	return _step >= _plan.size() or problem != ""


## Stretches without paving, as [from, to] shares of the race.
func _dirt() -> Array:
	var runs := []
	if not _route.any(func(r: Array) -> bool: return (r[0] as Chain).look == CityGround.DIRT):
		return runs
	var known := ground.looks(0.0)
	var from := -1
	for i in _path.size() + 1:
		var rough := i < _path.size() and ground.look_at(_path[i], known) == CityGround.DIRT
		if rough and from < 0:
			from = i
		elif not rough and from >= 0:
			if i - from > 3:
				runs.append([_r(float(from) / _path.size(), 0.0001), _r(float(i - 1) / _path.size(), 0.0001)])
			from = -1
	return runs


func _finish(_n: int) -> void:
	_clear_decks()
	_keep_off_walls()
	var box := Rect2(_lap[0], Vector2.ZERO)
	for p in _lap:
		box = box.expand(p)
	box = box.grow(900.0)
	var cols := ceili(box.size.x / LAND_CELL)
	var heights := []
	var kinds := []
	var green := not ground.wild.is_empty()
	for y in ceili(box.size.y / LAND_CELL):
		for x in cols:
			var p := box.position + Vector2(x, y) * LAND_CELL
			var h := ground.land_at(p)
			var d := to_lap(p)
			var kind := 3 if d < SEEN - 41.0 else 2 if h < 0.8 else 0
			if kind == 0 and green:
				var c := Vector2i((p / (CityGround.TILE * 4.0)).floor())
				var many := 0
				for u in range(-1, 2):
					for v in range(-1, 2):
						many += _homes.get(c + Vector2i(u, v), 0)
				kind = int(many < 6)
			kinds.append(kind)
			heights.append(_sea - 5.6 if kind == 2 else _r(h - (2.2 if d < SEEN - 9.0 else 0.2), 0.1))
	var landmarks := []
	for l: Array in place.get("landmarks", []):
		landmarks.append({"kind": l[0], "x": _r(l[1].x, 0.1), "z": _r(l[1].y, 0.1), "y": _r(ground.ground(l[1]), 0.1), "r": l[2], "yaw": l[3]})
	var turn_at := []
	for n: int in _turns:
		var best := 0
		for i in _path.size():
			if _path[i].distance_squared_to(_spot[n]) < _path[best].distance_squared_to(_spot[n]):
				best = i
		turn_at.append(roundi(_run[best]))
	turn_at.sort()
	var great := _great_bridges()
	for g: Array in great:
		# Nothing stands in the way of the steel.
		var reach := (_route[0][0] as Chain).row + 9.0
		_buildings = _buildings.filter(func(b: Dictionary) -> bool:
			for i in _path.size():
				if _run[i] > g[0] - 20.0 and _run[i] < g[1] + 20.0:
					for k in range(0, b["p"].size(), 2):
						var a := Vector2(b["p"][k], b["p"][k + 1])
						var q := Vector2(b["p"][(k + 2) % b["p"].size()], b["p"][(k + 3) % b["p"].size()])
						if Geometry2D.get_closest_point_to_segment(_path[i], a, q).distance_to(_path[i]) < reach:
							return false
			return true)
		if int(g[4]):
			var mid := _path[_run.bsearch((g[0] + g[1]) / 2.0)]
			ground.arches.append([Vector2(_r(mid.x, 0.1), _r(mid.y, 0.1)), _r((g[1] - g[0]) / 2.0, 0.1)])
	var city := {"theme": "real", "region": place["region"], "look": "day", "sea": _r(_sea),
		"ground": {"x": _r(box.position.x, 0.1), "z": _r(box.position.y, 0.1), "cell": LAND_CELL, "cols": cols, "h": heights, "g": kinds},
		"buildings": _buildings, "trees": _trees, "signs": _neon, "props": [], "streets": [], "flowers": [], "landmarks": landmarks}
	var dirt := _dirt()
	if not dirt.is_empty():
		city["dirt"] = dirt
	var spans := _spans()
	if not spans.is_empty():
		city["spans"] = spans
	var real := {"turns": turn_at, "areas": _areas, "cuts": _cuts, "ground": ground.pack(), "lines": _paint, "faces": _faces, "walls": _edges_of("walls"), "guards": _edges_of("guards"), "woods": _edges_of("woods"), "stones": _edges_of("stones"), "rocks": _rocks,
		"closures": _closures, "signals": _signals, "parked": _parked, "crowds": _crowds, "lamps": _lamps, "props": _props, "arch": _r((_route[0][0] as Chain).row + 0.4, 0.1)}
	if not great.is_empty():
		real["great"] = great
	if _tilts.any(func(t: float) -> bool: return t != 0.0):
		real["banks"] = _tilts
	for more: Array in [["country", _country], ["poles", _poles], ["gantries", _gantries]]:
		if not more[1].is_empty():
			real[more[0]] = more[1]
	if not _monuments.is_empty():
		real["monuments"] = _monuments
	out = {"name": place["name"], "open": _open, "width": 15, "verge": 2.6, "points": _course, "boost_pads": place["pads"] if place.has("pads") else _pads(), "real": real, "city": city}
