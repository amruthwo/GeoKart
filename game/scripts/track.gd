class_name Track
extends RefCounted
## A ribbon of road, either a loop or a drive from A to B, built from centerline points. Answers "where am I on the track?"
## without the physics engine, so many karts stay cheap and behave the same on every device.

const SPACING := 3.0
const SEARCH := 10
const MAX_BANK := 0.1        ## steepest sideways tilt, about 6 degrees
const TIGHT_FROM := 1.0 / 30.0  ## corners tighter than this help karts around
const TIGHT_FULL := 1.0 / 14.0  ## and give all their help here
const TIGHT_HELP := 0.6         ## extra turning for karts that steer into them
const BANK_PER_BEND := 4.0   ## tilt for each 1/meter of curvature

var name := ""
var length := 0.0
var half_width := 7.5
var verge := 5.0
var centers := PackedVector3Array()
var rights := PackedVector3Array()
var dists := PackedFloat32Array()
var banks := PackedFloat32Array()  ## sideways tilt: positive when the right side is higher
var helps := PackedFloat32Array()   ## extra turning in tight corners
var pads := PackedFloat32Array()
var jumps := PackedFloat32Array()  ## distances of the ramps
var open := false      ## a point-to-point road instead of a loop
var start := 0.0       ## distance of the start line
var finish := 0.0      ## distance of the finish line on open roads
var lap_length := 0.0  ## meters from start to finish
var dirt := PackedByteArray()  ## 1 where the road isn't paved. Empty when it all is
var snowy := false             ## whether it ever snows here
var weather := 0               ## a Weather kind, chosen for each race
var real := {}  ## for races on real streets: what to draw, and the streets that can be driven on
const CLOSE := 10.0
const BLOCK := 40.0

var _beside := {}
var _around := {}
var areas: Array[Area] = []
var _last_area: Area
var cuts: Array[PackedVector2Array] = []   ## slanted walls across the outside of turns: both ends, and the way out
var city := {}  ## buildings, ground and landmarks for tracks made from real places


## A piece of street that can be driven on. Where two of them cross, the crossing is open.
class Area:
	var from := Vector2.ZERO
	var way := Vector2.RIGHT
	var long := 0.0
	var half := 0.0
	var verge := 0.0
	var tall := Vector2(NAN, NAN)    ## heights of both ends, where the race has bridges

	## Whether something this high up can be on it, and not on a bridge over it or below it.
	func reaches(y: float) -> bool:
		return is_nan(tall.x) or y > minf(tall.x, tall.y) - 3.5 and y < maxf(tall.x, tall.y) + 3.5


class Hit:
	var index := 0
	var dist := 0.0
	var lateral := 0.0
	var height := 0.0
	var slope := 0.0
	var bank := 0.0
	var help := 0.0   ## extra turning in a tight corner, above zero to the left like banks
	var tilt := 0.0   ## how much of the height comes from banking
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT


static func load_file(path: String) -> Track:
	return from_data(data_of(path))


## A track's text. The browser version keeps its tracks compressed, to download a fifth as much.
static func read(path: String) -> String:
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path)
	var small := FileAccess.open_compressed(path + ".z", FileAccess.READ, FileAccess.COMPRESSION_DEFLATE)
	return small.get_as_text() if small else ""


static func data_of(path: String) -> Variant:
	var data: Variant = JSON.parse_string(read(path))
	return folded(data, false) if data is Dictionary else data


## Heights of the land take up most of a download. Folded, each is stored as how far it's off from what its neighbors
## suggest, which is mostly zero. Returns the track with its heights folded or as they were.
static func folded(data: Dictionary, away: bool) -> Dictionary:
	for grid: Variant in [data.get("city", {}).get("ground"), data.get("real", {}).get("ground", {}).get("land")]:
		if not grid is Dictionary or not grid.has("h" if away else "folded"):
			continue
		var cols := int(grid["cols"])
		var from: Array = grid["h" if away else "folded"]
		var out := []
		out.resize(from.size())
		var above := PackedInt32Array()     # in tenths of a meter, like everything in between
		above.resize(cols)
		var exact := true
		if away:
			var before := 0
			for i in from.size():
				var n := i % cols
				var tall := roundi(from[i] * 10.0)
				exact = exact and tall / 10.0 == from[i]
				var rise := tall - above[n]
				out[i] = rise - (before if n > 0 else 0)
				before = rise
				above[n] = tall
		else:
			var i := 0
			while i < from.size():
				var rise := 0
				for n in cols:
					rise += from[i]
					var tall := above[n] + rise
					above[n] = tall
					out[i] = tall / 10.0
					i += 1
		if exact:
			grid.erase("h" if away else "folded")
			grid["folded" if away else "h"] = out
	return data


## Whether a track comes with the game.
static func comes_with(id: String) -> bool:
	return FileAccess.file_exists("res://tracks/%s.json" % id) or FileAccess.file_exists("res://tracks/%s.json.z" % id)


static func from_data(data: Dictionary) -> Track:
	var track := Track.new()
	track.open = data.get("open", false)
	track.name = data["name"]
	track.half_width = float(data["width"]) / 2.0
	track.verge = float(data["verge"])
	track.real = data.get("real", {})
	for a: Array in track.real.get("areas", []):
		var area := Area.new()
		area.from = Vector2(a[0], a[1])
		var run := Vector2(a[2], a[3]) - area.from
		area.long = run.length()
		area.way = run / area.long
		area.half = a[4]
		area.verge = a[5]
		if a.size() > 7:
			area.tall = Vector2(a[6], a[7])
		track.areas.append(area)
	for c: Array in track.real.get("cuts", []):
		track.cuts.append(PackedVector2Array([Vector2(c[0], c[1]), Vector2(c[2], c[3]), Vector2(c[4], c[5])]))
	var points := PackedVector3Array()
	for p in data["points"]:
		points.append(Vector3(p[0], p[1], p[2]))
	track._build(points)
	track.lap_length = track.length
	if track.open:
		# Leave room for the starting grid before the line, and for slowing down after the other one.
		track.start = 50.0
		track.finish = track.length - 80.0
		track.lap_length = track.finish - track.start
	track.city = data.get("city", {})
	var recipe: Dictionary = data.get("recipe", {})
	var drawn: Array = recipe.get("stops", []) + recipe.get("line", [])
	if track.city.has("region"):
		# Looked up again each time, so tracks made before a local style was added get it too.
		if not drawn.is_empty() and not track.city.has("place"):
			track.city["place"] = [rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * drawn[0][1])))), drawn[0][0] * 360.0 - 180.0]
		if track.city.has("place"):
			track.city["region"] = Region.at(track.city["place"][0], track.city["place"][1])
		# ...and the trees that grow there.
		var grows: Array = Region.kit(track.city["region"])["trees"]
		for i: int in track.city.get("trees", []).size():
			var tree: Array = track.city["trees"][i]
			if tree.size() > 3 and not int(tree[3]) in grows:
				tree[3] = grows[i % grows.size()]
	track._find_dirt()
	for f in data.get("boost_pads", []):
		track.pads.append(float(f) * track.length)
	Ground.settle(track)
	Lands.settle(track)
	if track.areas.is_empty():
		track._find_jumps()
	track.snowy = Weather.snows_on(data)
	return track


func _find_dirt() -> void:
	for run: Array in city.get("dirt", []):
		dirt.resize(size())
		for i in range(int(float(run[0]) * size()), mini(int(float(run[1]) * size()) + 1, size())):
			dirt[i] = 1


func unpaved(index: int) -> bool:
	return not dirt.is_empty() and dirt[index] == 1


func _build(points: PackedVector3Array) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	var n := points.size()
	for i in (n if open else n + 1):
		var tangent := (points[step_index(i, 1, n)] - points[step_index(i, -1, n)]) / 6.0
		curve.add_point(points[i % n], -tangent, tangent)
	var total := curve.get_baked_length()
	var count := int(round(total / SPACING))
	for i in count:
		centers.append(curve.sample_baked(total * i / ((count - 1) if open else count), true))
	for i in count:
		var along := centers[step_index(i, 1, count)] - centers[step_index(i, -1, count)]
		rights.append(Vector3(-along.z, 0, along.x).normalized())
		dists.append(length)
		length += _flat(centers[step_index(i, 1, count)] - centers[i]).length()
	if areas.is_empty():
		_build_banks()
		_build_helps()
	else:
		helps.resize(size())
		banks.resize(size())     # Real streets are flat, but some lean in the country.
		var lean: Array = real.get("banks", [])
		if lean.size() == n:
			var run := PackedFloat32Array([0.0])
			for i in (n - 1 if open else n):
				run.append(run[-1] + points[i].distance_to(points[(i + 1) % n]))
			var k := 0
			for i in count:
				var d := run[-1] * i / ((count - 1) if open else count)
				while k < run.size() - 2 and run[k + 1] <= d:
					k += 1
				banks[i] = lerpf(lean[k], lean[(k + 1) % n], clampf((d - run[k]) / maxf(run[k + 1] - run[k], 0.01), 0.0, 1.0))


## The stretches of street and slanted walls that can matter within one square of the map. A city has hundreds, and every
## kart asks several times a step. Leaves out only what can't be the nearest anywhere in the square, so answers are the same.
func _nearby(at: Vector2) -> Array:
	var key := Vector2i((at / CLOSE).floor())
	if _beside.has(key):
		return _beside[key]
	var mid := (Vector2(key) + Vector2(0.5, 0.5)) * CLOSE
	var slack := CLOSE * sqrt(2.0) + 0.01     # each distance changes by half of this at most within the square
	# With bridges, what's nearest may be on another level, so more of them stay.
	if not areas.is_empty() and not is_nan(areas[0].tall.x):
		slack += 24.0
	var block := Vector2i((mid / BLOCK).floor())
	if not _around.has(block):
		# First those that can matter anywhere in a larger square, or every small one would go through the whole city.
		_around[block] = _matter(areas, (Vector2(block) + Vector2(0.5, 0.5)) * BLOCK, slack + BLOCK * sqrt(2.0) + 0.1)
	var streets := _matter(_around[block], mid, slack)
	var walls: Array[PackedVector2Array] = []
	for c in cuts:
		if Geometry2D.get_closest_point_to_segment(mid, c[0], c[1]).distance_to(mid) < 16.0 + slack:
			walls.append(c)
	_beside[key] = [streets, walls]
	return _beside[key]


## Those of some streets that are, give or take this much, as near to a spot as the nearest one.
func _matter(some: Array[Area], mid: Vector2, slack: float) -> Array[Area]:
	var paved := PackedFloat32Array()
	var walled := PackedFloat32Array()
	var least := Vector2(INF, INF)
	for a in some:
		var u := (mid - a.from).dot(a.way)
		var ends := maxf(-u, u - a.long)
		var side := absf((mid - a.from).cross(a.way)) - a.half
		paved.append(maxf(ends, side))
		walled.append(maxf(ends, side - a.verge))
		least = least.min(Vector2(paved[-1], walled[-1]))
	var out: Array[Area] = []
	for i in some.size():
		if paved[i] <= least.x + slack or walled[i] <= least.y + slack:
			out.append(some[i])
	return out


## How far off the pavement a spot is, or below zero on it. Only for races on real streets.
func off_street(at: Vector2, y := NAN) -> float:
	var best := INF
	for a: Area in _nearby(at)[0]:
		if not is_nan(y) and not a.reaches(y):
			continue
		var u := (at - a.from).dot(a.way)
		best = minf(best, maxf(maxf(-u, u - a.long), absf((at - a.from).cross(a.way)) - a.half))
	return best


## Whether a spot is further off the streets than this. Spots asked about in a row mostly lie on the same street, so
## that one is tried first.
func is_off_street(at: Vector2, y: float, by := 0.0) -> bool:
	if _last_area and _last_area.reaches(y) and _past(_last_area, at) <= by:
		return false
	for a: Area in _nearby(at)[0]:
		if a.reaches(y) and _past(a, at) <= by:
			_last_area = a
			return false
	return true


static func _past(a: Area, at: Vector2) -> float:
	var u := (at - a.from).dot(a.way)
	return maxf(maxf(-u, u - a.long), absf((at - a.from).cross(a.way)) - a.half)


## How to get back within the walls, for something this wide: the way out through the nearest wall, times how far past it.
func past_wall(at: Vector2, room: float, y := NAN) -> Vector2:
	var near := _nearby(at)
	for c: PackedVector2Array in near[1]:
		var deep := (at - c[0]).dot(c[2]) + room
		var run := c[1] - c[0]
		var along := (at - c[0]).dot(run) / run.length_squared()
		if deep > 0.0 and deep < 12.0 and along > 0.0 and along < 1.0:
			return c[2] * deep
	var best := INF
	var out := Vector2.ZERO
	for a: Area in near[0]:
		if not is_nan(y) and not a.reaches(y):
			continue
		var u := (at - a.from).dot(a.way)
		var across := Vector2(-a.way.y, a.way.x)
		var v := (at - a.from).dot(across)
		var ends := maxf(-u, u - a.long)
		var sides := absf(v) - a.half - a.verge
		if maxf(ends, sides) < best:
			best = maxf(ends, sides)
			out = across * signf(v) if sides > ends else a.way * (1.0 if u > a.long - u else -1.0)
	if best == INF and not is_nan(y):
		return past_wall(at, room)     # on no level at all: any road is better than none
	return out * (best + room) if best > -room else Vector2.ZERO


## Tilts corners toward their inside. Real streets are flat, but this reads better at kart speed.
## The inside edge stays at the real height and everything else rises, so the ground never pokes through.
func _build_banks() -> void:
	var n := size()
	var bends := PackedFloat32Array()
	for i in n:
		var turn := rights[step_index(i, -2, n)].signed_angle_to(rights[step_index(i, 2, n)], Vector3.UP)
		bends.append(clampf(turn / (4.0 * SPACING) * BANK_PER_BEND, -MAX_BANK, MAX_BANK))
	# Three passes of averaging ease the tilt in and out over about 70 m.
	for step in 3:
		var smooth := PackedFloat32Array()
		for i in n:
			var sum := 0.0
			for k in range(-4, 5):
				sum += bends[step_index(i, k, n)]
			smooth.append(sum / 9.0)
		bends = smooth
	banks = bends
	for i in n:
		centers[i].y += lift(banks[i])


## Real hairpins are too tight for a kart at full speed. Like a steeper camber, they turn it in further,
## from a little before the corner until a little after it.
func _build_helps() -> void:
	var n := size()
	var raw := PackedFloat32Array()
	for i in n:
		var bend := rights[step_index(i, -2, n)].signed_angle_to(rights[step_index(i, 2, n)], Vector3.UP) / (4.0 * SPACING)
		raw.append(signf(bend) * clampf((absf(bend) - TIGHT_FROM) / (TIGHT_FULL - TIGHT_FROM), 0.0, 1.0) * TIGHT_HELP)
	helps.resize(n)
	for i in n:
		var most := 0.0
		for k in range(-3, 4):
			var near := raw[step_index(i, k, n)]
			if absf(near) > absf(most):
				most = near
		helps[i] = most


## Picks spots for ramps: straight road that doesn't drop away, in the gaps between rows of coins, clear of
## boost pads and tunnels. Worked out from the track alone, so every device agrees.
func _find_jumps() -> void:
	var last := (finish if open else length) - 160.0
	var spots := []
	var hidden := Ground.in_tunnel(self)
	var at := start + 70.0 + 30.0 + Pickups.GROUP_SPACING
	while at < last:
		var bend := 0.0
		var clear := true
		for k in range(-24, 84, 6):
			bend = maxf(bend, right_at(at - 24.0).angle_to(right_at(at + k)))
			clear = clear and not hidden[_index_at(at + k)]
		for pad in pads:
			var gap := ahead(at, pad)
			clear = clear and (gap < -40.0 or gap > 80.0)
		var drop := (point_at(at + 50.0).y - point_at(at).y) / 50.0
		if clear and bend < 0.3 and drop > -0.07 and drop < 0.12:
			spots.append([bend, at])
		at += Pickups.GROUP_SPACING
	spots.sort()
	for s: Array in spots.slice(0, clampi(int(lap_length / 900.0), 1, 5)):
		jumps.append(s[1])
	jumps.sort()


## How far banking raises the middle of the road above the real ground.
func lift(bank: float) -> float:
	return absf(bank) * (half_width + verge)


## The sample some steps away: round the loop, or stopping at the end of an open road.
func step_index(i: int, by: int, n: int) -> int:
	return clampi(i + by, 0, n - 1) if open else posmod(i + by, n)


## A distance brought back into range.
func on_road(dist: float) -> float:
	return clampf(dist, 0.0, length - 0.01) if open else fposmod(dist, length)


## Signed distance from one place to another, taking the short way round on loops.
func ahead(from: float, to: float) -> float:
	return to - from if open else fposmod(to - from + length / 2.0, length) - length / 2.0


## Which of these places, listed in road order, are at most this far ahead.
func coming_up(places: PackedFloat32Array, from: float, reach: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	if not open and from + reach > length:
		for i in places.size():
			if places[i] > from + reach - length:
				break
			found.append(i)
	for i in range(places.bsearch(from), places.size()):
		if places[i] > from + reach:
			break
		found.append(i)
	return found


## Where the grid sits, this far behind the start line.
func grid_at(back: float) -> float:
	return on_road(start - back)


func size() -> int:
	return centers.size()


## Finds the closest piece of road. Pass the previous index so a nearby road isn't picked by mistake.
func locate(pos: Vector3, hint := -1) -> Hit:
	var n := size()
	var from := 0 if hint < 0 else hint - SEARCH
	var to := n if hint < 0 else hint + SEARCH + 1
	var best := INF
	var best_i := 0
	var best_t := 0.0
	if open:
		from = maxi(from, 0)
		to = mini(to, n - 1)
	for k in range(from, to):
		var i := posmod(k, n)
		var a := _flat(centers[i])
		var ab := _flat(centers[(i + 1) % n]) - a
		var ap := _flat(pos) - a
		var t := clampf(ap.dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (ap - ab * t).length_squared()
		if d < best:
			best = d
			best_i = i
			best_t = t
	var j := (best_i + 1) % n
	var seg := centers[j] - centers[best_i]
	var run := _flat(seg).length()
	var hit := Hit.new()
	hit.index = best_i
	hit.dist = on_road(dists[best_i] + run * best_t)
	hit.height = lerpf(centers[best_i].y, centers[j].y, best_t)
	hit.slope = seg.y / run
	hit.bank = lerpf(banks[best_i], banks[j], best_t)
	hit.help = lerpf(helps[best_i], helps[j], best_t)
	hit.right = rights[best_i].lerp(rights[j], best_t).normalized()
	hit.forward = Vector3(hit.right.z, 0, -hit.right.x)
	hit.lateral = _flat(pos - centers[best_i].lerp(centers[j], best_t)).dot(hit.right)
	hit.tilt = hit.bank * hit.lateral + lift(hit.bank)
	hit.height += hit.bank * hit.lateral
	return hit


const SQUARE := 64.0
var _squares := {}   ## 64 m squares: the samples of the road in each, so scenery can be checked quickly


func _in_square(at: Vector2) -> PackedInt32Array:
	if _squares.is_empty():
		for i in size():
			var key := Vector2i((Vector2(centers[i].x, centers[i].z) / SQUARE).floor())
			if not _squares.has(key):
				_squares[key] = PackedInt32Array()
			_squares[key].append(i)
	var c := Vector2i((at / SQUARE).floor())
	var found := PackedInt32Array()
	for x in range(-1, 2):
		for y in range(-1, 2):
			found.append_array(_squares.get(c + Vector2i(x, y), PackedInt32Array()))
	return found


## Whether the middle of the road passes this close, between these heights. For distances up to 64 m.
func passes(at: Vector2, reach: float, low := -INF, high := INF) -> bool:
	for i in _in_square(at):
		var c := centers[i]
		if Vector2(c.x, c.z).distance_squared_to(at) < reach * reach and c.y > low and c.y < high:
			return true
	return false


## The sample of the road closest to this spot.
func closest(at: Vector2) -> Vector2:
	var best := INF
	var spot := at
	for ids: PackedInt32Array in [_in_square(at), PackedInt32Array(range(0, size(), 3))]:
		for i in ids:
			var c := Vector2(centers[i].x, centers[i].z)
			if c.distance_squared_to(at) < best:
				best = c.distance_squared_to(at)
				spot = c
		if best < SQUARE * SQUARE:
			break
	return spot


const LINE_STEP := 4          ## samples between the points of the racing line
var _line := PackedFloat32Array()


## How far to the side a good driver would be here: wide before a corner, close to its inside, and wide again.
## It's what a rubber band laid along the road and pulled tight would do.
func line_at(dist: float) -> float:
	if _line.is_empty():
		_find_line()
	var x := on_road(dist) / SPACING / LINE_STEP
	var i := mini(int(x), _line.size() - 1)
	var j := mini(i + 1, _line.size() - 1) if open else (i + 1) % _line.size()
	return lerpf(_line[i], _line[j], x - int(x))


func _find_line() -> void:
	var spots := PackedVector2Array()
	var ways := PackedVector2Array()
	for i in range(0, size(), LINE_STEP):
		spots.append(Vector2(centers[i].x, centers[i].z))
		ways.append(Vector2(rights[i].x, rights[i].z))
	var n := spots.size()
	var most := half_width - 2.2
	_line.resize(n)
	var at := spots.duplicate()
	for turn in 140:
		for i in n:
			if open and (i == 0 or i == n - 1):
				continue
			var middle := (at[i - 1] + at[(i + 1) % n]) / 2.0
			# Going a little too far each time gets there sooner.
			_line[i] = clampf(_line[i] + (middle - at[i]).dot(ways[i]) * 1.6, -most, most)
			at[i] = spots[i] + ways[i] * _line[i]


func point_at(dist: float) -> Vector3:
	var i := _index_at(dist)
	var j := (i + 1) % size()
	var run := _flat(centers[j] - centers[i]).length()
	return centers[i].lerp(centers[j], (on_road(dist) - dists[i]) / run)


func bank_at(dist: float) -> float:
	var i := _index_at(dist)
	var j := (i + 1) % size()
	return lerpf(banks[i], banks[j], clampf((on_road(dist) - dists[i]) / SPACING, 0.0, 1.0))


## A point on the road surface, including the banking.
func surface_at(dist: float, lateral: float) -> Vector3:
	return point_at(dist) + right_at(dist) * lateral + Vector3.UP * bank_at(dist) * lateral


func right_at(dist: float) -> Vector3:
	return rights[_index_at(dist)]


func _index_at(dist: float) -> int:
	return clampi(dists.bsearch(on_road(dist), false) - 1, 0, size() - (2 if open else 1))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
