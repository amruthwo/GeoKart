class_name Surfaces
## Collects triangles for one mesh, like SurfaceTool, but in plain lists: more than twice as fast for the
## many thousands of small faces on a city's buildings.
extends RefCounted

# What the building being drawn needs to remember.
var mark := 2.0       ## for the wall shaders: 2 for plain parts, 3 for lit signs, 4 for roof tiles
var home := 0.0       ## 1000 while drawing a home, which tells the regional walls to leave out the shops
var winding := 1.0    ## which way round the current building's outline runs
var roof_spots := {}  ## what stands on the roofs
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _uv2s := PackedVector2Array()
var _order := PackedInt32Array()     ## the corners of each triangle
var _normal := Vector3.ZERO
var _color := Color.WHITE
var _uv := Vector2.ZERO
var _uv2 := Vector2.ZERO


func set_normal(to: Vector3) -> void:
	_normal = to


func set_color(to: Color) -> void:
	_color = to


func set_uv(to: Vector2) -> void:
	_uv = to


func set_uv2(to: Vector2) -> void:
	_uv2 = to


func add_vertex(at: Vector3) -> void:
	_order.append(_points.size())
	_points.append(at)
	_normals.append(_normal)
	_colors.append(_color)
	_uvs.append(_uv)
	_uv2s.append(_uv2)


## One triangle with the color, normal and second UV set before. Everything is written out one by one, here and below:
## loops and short lists take half as long again.
func tri(a: Vector3, b: Vector3, c: Vector3, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
	var k := _points.size()
	_order.append(k)
	_order.append(k + 1)
	_order.append(k + 2)
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_uvs.append(uv_a)
	_uvs.append(uv_b)
	_uvs.append(uv_c)
	_normals.append(_normal)
	_normals.append(_normal)
	_normals.append(_normal)
	_colors.append(_color)
	_colors.append(_color)
	_colors.append(_color)
	_uv2s.append(_uv2)
	_uv2s.append(_uv2)
	_uv2s.append(_uv2)


## Two triangles, a b c and a c d.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2) -> void:
	var k := _points.size()
	_order.append(k)
	_order.append(k + 1)
	_order.append(k + 2)
	_order.append(k)
	_order.append(k + 2)
	_order.append(k + 3)
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_points.append(d)
	_uvs.append(uv_a)
	_uvs.append(uv_b)
	_uvs.append(uv_c)
	_uvs.append(uv_d)
	_normals.append(_normal)
	_normals.append(_normal)
	_normals.append(_normal)
	_normals.append(_normal)
	_colors.append(_color)
	_colors.append(_color)
	_colors.append(_color)
	_colors.append(_color)
	_uv2s.append(_uv2)
	_uv2s.append(_uv2)
	_uv2s.append(_uv2)
	_uv2s.append(_uv2)


func commit(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _points.is_empty():
		return mesh
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = _points
	all[Mesh.ARRAY_NORMAL] = _normals
	all[Mesh.ARRAY_COLOR] = _colors
	all[Mesh.ARRAY_TEX_UV] = _uvs
	all[Mesh.ARRAY_TEX_UV2] = _uv2s
	all[Mesh.ARRAY_INDEX] = _order
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	mesh.surface_set_material(0, material)
	return mesh
