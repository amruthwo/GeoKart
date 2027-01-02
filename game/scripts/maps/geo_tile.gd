class_name GeoTile
extends RefCounted
## Reads one vector map tile (the Mapbox Vector Tile format). Safe to use on worker threads.
## Coordinates come out as 0..4096 across the tile, x east and y south.

const EXTENT := 4096.0
## Which layers and tags to read. Everything else is skipped, which saves most of the work.
const WANTED := {
	"water": ["class"], "landcover": ["class"], "park": ["class"], "building": ["render_height", "render_min_height", "colour"],
	"transportation": ["class", "subclass", "brunnel", "layer", "surface", "oneway", "ramp"], "poi": ["class", "subclass"], "landuse": ["class"], "transportation_name": ["name", "name:latin", "name:en", "ref", "network", "class"],
	"place": ["class", "name", "name:latin", "name:en"], "boundary": ["admin_level", "maritime"],
}
const ROADS := {"motorway": 5.0, "trunk": 4.6, "primary": 4.2, "secondary": 3.4, "tertiary": 2.8, "minor": 2.0, "raceway": 4.0, "busway": 2.0, "track": 1.4}

var layers := {}   ## name: Array of [type, tags, Array of PackedVector2Array]. Types: 1 point, 2 line, 3 area.
var _d: PackedByteArray
var _p := 0


static func decode(data: PackedByteArray) -> GeoTile:
	var tile := GeoTile.new()
	if data.size() > 2 and data[0] == 0x1f and data[1] == 0x8b:
		data = data.decompress_dynamic(24000000, FileAccess.COMPRESSION_GZIP)
	tile._d = data
	while tile._p < data.size():
		var tag := tile._int()
		if tag == 26:
			var size := tile._int()
			var end := tile._p + size
			tile._layer(end)
			tile._p = end
		else:
			tile._skip(tag & 7)
	tile._d = PackedByteArray()
	return tile


func _int() -> int:
	var b := _d[_p]
	_p += 1
	if b < 128:
		return b
	var value := b & 127
	var shift := 7
	while true:
		b = _d[_p]
		_p += 1
		value |= (b & 127) << shift
		if b < 128:
			break
		shift += 7
	return value


func _skip(wire: int) -> void:
	match wire:
		0: _int()
		1: _p += 8
		2:
			var size := _int()
			_p += size
		5: _p += 4
		_: _p = _d.size()


func _layer(end: int) -> void:
	var title := ""
	var keys: Array[String] = []
	var values := []
	var features: Array[int] = []
	var extent := 4096
	while _p < end:
		var tag := _int()
		match tag:
			10:
				var size := _int()
				title = _d.slice(_p, _p + size).get_string_from_utf8()
				_p += size
				if not WANTED.has(title):
					return
			18:
				var size := _int()
				features.append(_p)
				features.append(_p + size)
				_p += size
			26:
				var size := _int()
				keys.append(_d.slice(_p, _p + size).get_string_from_utf8())
				_p += size
			34:
				var size := _int()
				values.append(_value(_p + size))
			40: extent = _int()
			_: _skip(tag & 7)
	var wanted: Array = WANTED[title]
	var list := []
	var known := {}   ## most features have the same few tags as others, so they share them
	for i in range(0, features.size(), 2):
		_p = features[i]
		var stop := features[i + 1]
		var type := 0
		var tags := {}
		var shape := -1
		while _p < stop:
			var tag := _int()
			match tag:
				18:
					var size := _int()
					var last := _p + size
					var pairs := _d.slice(_p, last)
					if known.has(pairs):
						tags = known[pairs]
						_p = last
						continue
					while _p < last:
						var key := keys[_int()]
						var value := _int()
						if key in wanted:
							tags[key] = values[value]
					# The ones left out are often numbers of their own, so what remains is what counts.
					if not known.has(tags):
						known[tags] = tags
					tags = known[tags]
					known[pairs] = tags
				24: type = _int()
				34:
					var size := _int()
					shape = _p
					_p += size
				_: _skip(tag & 7)
		if shape >= 0 and title == "transportation" and type == 2 and tags.get("subclass", tags.get("class", "")) == "tram" and tags.get("brunnel", "") != "tunnel":
			_p = shape
			if not layers.has("tram"):
				layers["tram"] = []
			layers["tram"].append([type, tags, _shape(_after_size(shape), extent)])
			continue
		if shape < 0 or (title == "transportation" and (type != 2 or not ROADS.has(tags.get("class", "")))):
			continue
		_p = shape
		list.append([type, tags, _shape(_after_size(shape), extent)])
	layers[title] = list


## The geometry's end was passed over while reading; find it again from the length just before it.
func _after_size(shape: int) -> int:
	var start := shape - 1
	while start > 0 and _d[start - 1] >= 128:
		start -= 1
	_p = start
	var size := _int()
	return shape + size


func _shape(end: int, extent: int) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	var line := PackedVector2Array()
	var x := 0
	var y := 0
	var scale := EXTENT / extent
	while _p < end:
		var command := _int()
		var op := command & 7
		if op == 7:
			continue
		for k in command >> 3:
			var a := _int()
			var b := _int()
			x += (a >> 1) ^ -(a & 1)
			y += (b >> 1) ^ -(b & 1)
			if op == 1 and not line.is_empty():
				parts.append(line)
				line = PackedVector2Array()
			line.append(Vector2(x * scale, y * scale))
	if not line.is_empty():
		parts.append(line)
	return parts


func _value(end: int) -> Variant:
	var value: Variant = null
	while _p < end:
		var tag := _int()
		match tag:
			10:
				var size := _int()
				value = _d.slice(_p, _p + size).get_string_from_utf8()
				_p += size
			21:
				value = _d.decode_float(_p)
				_p += 4
			25:
				value = _d.decode_double(_p)
				_p += 8
			32, 40, 56: value = _int()
			48:
				var n := _int()
				value = (n >> 1) ^ -(n & 1)
			_: _skip(tag & 7)
	return value


static func name_of(tags: Dictionary) -> String:
	for key: String in ["name:en", "name:latin", "name"]:
		if tags.get(key):
			return tags[key]
	return ""


## Capital letters, minding that Turkish has a dotted and a dotless i. The place is 0..1 across the world map.
static func loud(words: String, x: float, y: float) -> String:
	if x > 0.572 and x < 0.625 and y > 0.369 and y < 0.392:
		words = words.replace("i", "İ")
	return words.to_upper()
