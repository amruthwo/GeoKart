class_name Switchbacks
## Opens the hairpins of a mountain road until karts can take them: pinched turns swell outward, the way real ones are
## built, and the legs between them move apart until there's room for both roads. Everything else stays where it is.

const STEP := 4.0
const NUDGE := 1.5      ## as far as legs move at once, or they'd jump over each other and never come apart
const GROW := 20        ## in this many rounds turns and gaps grow to full size. At once, legs would end up across each other
const AIM := 1.15       ## turns are made this much wider than they have to be, or they stop just short of it
const CALM := 0.05      ## how much tight turns are straightened. Much more, and short hairpins disappear. Much less, and new ones grow


## A line with both ends where they were, in steps of about 4 m. `full_radius` is for the tightest turns, `full_room` between the middles of two legs.
static func open(line: PackedVector2Array, full_radius: float, full_room: float, usual := CALM) -> PackedVector2Array:
	var path := _even(line)
	var crosses := not _crossings(path).is_empty()
	for turn in 3:
		path = _soften(path, range(1, path.size() - 1), 0.5)
	path = _even(path)
	var most := path.size() * 1.1     # opening turns takes some length, but not a lot
	for turn in GROW + 90:
		var share := lerpf(0.4, 1.0, minf((turn + 1.0) / GROW, 1.0))
		var radius := full_radius * share
		var room := full_room * share
		var busy := {}
		for i in range(1, path.size() - 1):
			if _radius(path, i) < radius * (0.94 if turn < GROW + 40 else 0.85):
				for j in range(maxi(i - 18, 1), mini(i + 19, path.size() - 1)):
					busy[j] = true
		if busy.is_empty() and _part(path, room, crosses) < 0.8:
			if share < 1.0:
				continue
			break
		radius *= AIM
		var calm := usual if path.size() < most else 0.2
		var list := busy.keys()
		list.sort()
		for again in 20:
			for i: int in list:
				# Points this far apart along the road can't be closer than on a circle of the smallest size.
				for reach: int in [1, 2, 4, 7]:
					if i - reach >= 0 and i + reach < path.size():
						_hold(path, i - reach, i + reach, 2.0 * radius * sin(reach * STEP / radius), INF)
				_hold(path, i, i + 1, STEP * 0.9, STEP * 1.3)
				if _radius(path, i) < radius:
					path[i] = path[i].lerp((path[i - 1] + path[i + 1]) / 2.0, calm)
			if again % 4 == 3:
				_part(path, room, crosses)
		path = _even(path)
	return path


static func _even(line: PackedVector2Array) -> PackedVector2Array:
	var street := CityGround.Street.new()
	street.set_line(line)
	var n := maxi(roundi(street.long / STEP), 4)
	var out := PackedVector2Array()
	for k in n + 1:
		out.append(street.at(street.long * k / n))
	return out


static func _soften(path: PackedVector2Array, which: Array, share: float) -> PackedVector2Array:
	var out := path.duplicate()
	for i: int in which:
		out[i] = path[i].lerp((path[i - 1] + path[i + 1]) / 2.0, share)
	return out


static func _radius(path: PackedVector2Array, i: int) -> float:
	var one := path[i] - path[i - 1]
	var two := path[i + 1] - path[i]
	return two.length() / maxf(absf(one.angle_to(two)), 0.000001)


## Moves two points so their distance is within range.
static func _hold(path: PackedVector2Array, a: int, b: int, least: float, most: float) -> void:
	var between := path[b] - path[a]
	var gap := between.length()
	var want := clampf(gap, least, most)
	if absf(gap - want) < 0.001 or gap < 0.001:
		return
	var move := between / gap * (want - gap) * 0.5
	if a > 0:
		path[a] -= move
	if b < path.size() - 1:
		path[b] += move


## Nudges legs apart that are closer than this. Returns how much too close the closest were.
static func _part(path: PackedVector2Array, room: float, crosses := false) -> float:
	const CELL := 28.0
	var squares := {}
	for i in path.size():
		squares.get_or_add(Vector2i((path[i] / CELL).floor()), []).append(i)
	var apart := int(room * 1.7 / STEP)
	var reach := ceili(room / CELL)
	var worst := 0.0
	var shove := {}
	var over: Array[Vector2i] = []
	if crosses:
		over = _crossings(path)
	for i in path.size():
		var cell := Vector2i((path[i] / CELL).floor())
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				for j: int in squares.get(cell + Vector2i(x, y), []):
					if j - i < apart or path[i].distance_squared_to(path[j]) >= room * room:
						continue
					if over.any(func(c: Vector2i) -> bool: return absi(c.x - i) + absi(c.y - j) < apart * 4):
						continue
					var gap := path[i].distance_to(path[j])
					worst = maxf(worst, room - gap)
					var way := (path[j] - path[i]) / gap if gap > 0.1 else Vector2.from_angle(i)
					for side: Array in [[i, -1.0], [j, 1.0]]:
						var push: Vector2 = way * float(side[1]) * (room - gap) * 0.6
						if push.length() > (shove.get(side[0], Vector2.ZERO) as Vector2).length():
							shove[side[0]] = push
	# The push is evened out along the road, not the road itself: that would take a bit of its length each time.
	var push := PackedVector2Array()
	push.resize(path.size())
	for i: int in shove:
		push[i] = (shove[i] as Vector2).limit_length(NUDGE)
	for again in 4:
		var old := push.duplicate()
		for i in range(1, path.size() - 1):
			if old[i - 1] != Vector2.ZERO or old[i] != Vector2.ZERO or old[i + 1] != Vector2.ZERO:
				push[i] = (old[i - 1] + old[i] * 2.0 + old[i + 1]) / 4.0
	for i in range(1, path.size() - 1):
		path[i] += push[i]
	return worst


## Where the road passes over itself. Both parts stay there: they'd be pushed back and forth forever.
static func _crossings(path: PackedVector2Array) -> Array[Vector2i]:
	const CELL := 12.0
	var squares := {}
	for i in path.size() - 1:
		squares.get_or_add(Vector2i((path[i] / CELL).floor()), []).append(i)
	var over: Array[Vector2i] = []
	for i in path.size() - 1:
		var cell := Vector2i((path[i] / CELL).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for j: int in squares.get(cell + Vector2i(x, y), []):
					if j - i > 1 and Geometry2D.segment_intersects_segment(path[i], path[i + 1], path[j], path[j + 1]) != null:
						over.append(Vector2i(i, j))
	return over
