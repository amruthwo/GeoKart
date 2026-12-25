class_name Track
extends RefCounted
## A closed ribbon of road built from centerline points. Answers "where am I on the track?"
## without the physics engine, so many karts stay cheap and behave the same on every device.

const SPACING := 3.0
const SEARCH := 10
const MAX_BANK := 0.1        ## steepest sideways tilt, about 6 degrees
const BANK_PER_BEND := 4.0   ## tilt for each 1/meter of curvature

var name := ""
var length := 0.0
var half_width := 7.5
var verge := 5.0
var centers := PackedVector3Array()
var rights := PackedVector3Array()
var dists := PackedFloat32Array()
var banks := PackedFloat32Array()  ## sideways tilt: positive when the right side is higher
var pads := PackedFloat32Array()
var city := {}  ## buildings, ground and landmarks for tracks made from real places


class Hit:
	var index := 0
	var dist := 0.0
	var lateral := 0.0
	var height := 0.0
	var slope := 0.0
	var bank := 0.0
	var tilt := 0.0   ## how much of the height comes from banking
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT


static func load_file(path: String) -> Track:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var track := Track.new()
	track.name = data["name"]
	track.half_width = float(data["width"]) / 2.0
	track.verge = float(data["verge"])
	var points := PackedVector3Array()
	for p in data["points"]:
		points.append(Vector3(p[0], p[1], p[2]))
	track._build(points)
	track.city = data.get("city", {})
	for f in data.get("boost_pads", []):
		track.pads.append(float(f) * track.length)
	return track


func _build(points: PackedVector3Array) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.5
	var n := points.size()
	for i in n + 1:
		var tangent := (points[(i + 1) % n] - points[(i + n - 1) % n]) / 6.0
		curve.add_point(points[i % n], -tangent, tangent)
	var total := curve.get_baked_length()
	var count := int(round(total / SPACING))
	for i in count:
		centers.append(curve.sample_baked(total * i / count, true))
	for i in count:
		var along := centers[(i + 1) % count] - centers[(i + count - 1) % count]
		rights.append(Vector3(-along.z, 0, along.x).normalized())
		dists.append(length)
		length += _flat(centers[(i + 1) % count] - centers[i]).length()
	_build_banks()


## Tilts corners toward their inside. Real streets are flat, but this reads better at kart speed.
## The inside edge stays at the real height and everything else rises, so the ground never pokes through.
func _build_banks() -> void:
	var n := size()
	var bends := PackedFloat32Array()
	for i in n:
		var turn := rights[posmod(i - 2, n)].signed_angle_to(rights[(i + 2) % n], Vector3.UP)
		bends.append(clampf(turn / (4.0 * SPACING) * BANK_PER_BEND, -MAX_BANK, MAX_BANK))
	# Three passes of averaging ease the tilt in and out over about 70 m.
	for step in 3:
		var smooth := PackedFloat32Array()
		for i in n:
			var sum := 0.0
			for k in range(-4, 5):
				sum += bends[posmod(i + k, n)]
			smooth.append(sum / 9.0)
		bends = smooth
	banks = bends
	for i in n:
		centers[i].y += lift(banks[i])


## How far banking raises the middle of the road above the real ground.
func lift(bank: float) -> float:
	return absf(bank) * (half_width + verge)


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
	hit.dist = fposmod(dists[best_i] + run * best_t, length)
	hit.height = lerpf(centers[best_i].y, centers[j].y, best_t)
	hit.slope = seg.y / run
	hit.bank = lerpf(banks[best_i], banks[j], best_t)
	hit.right = rights[best_i].lerp(rights[j], best_t).normalized()
	hit.forward = Vector3(hit.right.z, 0, -hit.right.x)
	hit.lateral = _flat(pos - centers[best_i].lerp(centers[j], best_t)).dot(hit.right)
	hit.tilt = hit.bank * hit.lateral + lift(hit.bank)
	hit.height += hit.bank * hit.lateral
	return hit


func point_at(dist: float) -> Vector3:
	var i := _index_at(dist)
	var j := (i + 1) % size()
	var run := _flat(centers[j] - centers[i]).length()
	return centers[i].lerp(centers[j], (fposmod(dist, length) - dists[i]) / run)


func bank_at(dist: float) -> float:
	var i := _index_at(dist)
	var j := (i + 1) % size()
	return lerpf(banks[i], banks[j], clampf((fposmod(dist, length) - dists[i]) / SPACING, 0.0, 1.0))


## A point on the road surface, including the banking.
func surface_at(dist: float, lateral: float) -> Vector3:
	return point_at(dist) + right_at(dist) * lateral + Vector3.UP * bank_at(dist) * lateral


func right_at(dist: float) -> Vector3:
	return rights[_index_at(dist)]


func _index_at(dist: float) -> int:
	return clampi(dists.bsearch(fposmod(dist, length), false) - 1, 0, size() - 1)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
