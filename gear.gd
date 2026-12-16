@abstract
extends Node3D

@abstract func _devices() -> void

const INK = Color("15202a")
const RUBBER = Color("303844")
const STEEL = Color("8e9fa8")
const SILVER = Color("ccd5d5")
const TEAL = Color("215864")
const BRASS = Color("d68636")
const LCD = Color("10343c")
const MINT = Color("86f8cf")
const PAPER = Color("fff1bc")
const RED = Color("76252b")
const SKIN = Color("9b614d")
const NAIL = Color("b5806b")
const CUFF = Color("712e3d")
const SLEEVE = Color("512333")
const LAYER = 1 << 18

var _rig = Node3D.new()
var _camera = Node3D.new()
var _projector = Node3D.new()
var _nova := Node3D.new()
var _orbit := Node3D.new()
var _flash = Node3D.new()
var _slide = Node3D.new()
var _fill = OmniLight3D.new()
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _cube = BoxMesh.new()
var _ball = SphereMesh.new()
var _disc = CylinderMesh.new()
var _slot = 0
var _switch = 0.0

func _ready() -> void:
	_ball.radial_segments = 20
	_ball.rings = 10
	_disc.height = 1
	_disc.radial_segments = 32
	add_child(_rig)
	_rig.scale = Vector3.ONE * 0.00048
	_rig.add_child(_camera)
	_rig.add_child(_projector)
	_rig.add_child(_nova)
	_nova.add_child(_orbit)
	_camera.add_child(_flash)
	_projector.add_child(_slide)
	_devices()
	_hands()
	add_child(_fill)
	_fill.position = Vector3(-0.02, 0.025, -0.07)
	_fill.light_color = Color("c4e7ff")
	_fill.light_cull_mask = LAYER
	_fill.omni_range = 0.32
	pose(0, 0, 0, 0)

func pose(slot: int, walk_phase: float, recoil: float, reload_fraction: float) -> void:
	if _slot != slot:
		_slot = slot
		_switch = 1.0
	_camera.visible = slot == 0
	_projector.visible = slot == 1
	_nova.visible = slot == 2
	if _nova.visible:
		_orbit.rotate_z(get_process_delta_time() * (1.1 + 6.0 * recoil))
		_orbit.scale = Vector3.ONE * (1.0 + recoil * 0.63)
	var change = _switch * _switch
	_switch = move_toward(_switch, 0.0, get_process_delta_time() * 3.6)
	var loading = sin(PI * reload_fraction)
	var sway = sin(walk_phase)
	var bob = sin(walk_phase * 2.0)
	_rig.position = Vector3(151 + sway * 3 - loading * 4, -108 + bob * 2 + recoil * 8 - loading * 40 - change * 93, -292 + recoil * 9) * 0.00048
	_rig.rotation = Vector3(0.025 + recoil * 0.12 + loading * 0.24, 0.04 - loading * 0.23, -0.052 + sway * 0.016 + recoil * 0.04 - loading * 0.18 + change * 0.14)
	_flash.position.y = -loading * 13 + recoil * 2
	_slide.position.y = loading * loading * 36 + recoil * 3
	_fill.light_energy = 0.046 + recoil * (0.35 if slot == 0 else 0.21)

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var paint = StandardMaterial3D.new()
		paint.albedo_color = tint
		if tint in [PAPER, LCD, MINT]:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			paint.roughness = 0.36 if tint in [STEEL, SILVER, TEAL] else 0.79
			paint.emission_enabled = true
			paint.emission = tint
			paint.emission_energy_multiplier = 0.09
		_materials[tint] = paint
	var item = MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = _materials[tint]
	item.position = pos
	item.scale = size
	item.layers = LAYER
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _box(parent: Node3D, pos: Vector3, size: Vector3, tint: Color, radius: float = 0) -> MeshInstance3D:
	if radius == 0:
		return _part(parent, _cube, pos, size, tint)
	var box = BoxMesh.new()
	box.size = size
	box.subdivide_width = 2
	box.subdivide_height = 2
	box.subdivide_depth = 2
	var arrays = box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inner = size * 0.5 - Vector3.ONE * radius
	for i in points.size():
		var corner = points[i].sign() * inner
		var normal = Vector3.ZERO
		for axis in 3:
			if absf(points[i][axis]) > size[axis] * 0.4:
				normal[axis] = signf(points[i][axis])
		normals[i] = normal.normalized()
		points[i] = corner + normals[i] * radius
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var rounded = ArrayMesh.new()
	rounded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _part(parent, rounded, pos, Vector3.ONE, tint)

func _round(parent: Node3D, pos: Vector3, diameter: float, depth: float, tint: Color, upright: bool = false) -> MeshInstance3D:
	var item = _part(parent, _disc, pos, Vector3(diameter, depth, diameter), tint)
	if not upright:
		item.rotation.x = PI / 2
	return item

func _finger(a: Vector3, b: Vector3, width: float, depth: float, tint: Color = SKIN) -> void:
	_span(_part(_rig, _ball, Vector3.ZERO, Vector3.ONE, tint), a, b, width, depth)

func _span(part: MeshInstance3D, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var axis := b - a
	part.position = (a + b) * 0.5
	part.scale = Vector3(width, axis.length() + width * 0.7, depth)
	part.quaternion = Quaternion(Vector3.UP, axis.normalized())

func _sleeve(wrist: Vector3, axis: Vector3, arm: Vector3) -> void:
	_finger(wrist - axis * 34, arm, 65, 64, SLEEVE)

func _grip(side: int) -> void:
	for i in 3:
		var y = -26 + i * 14
		_finger(Vector3(side * 82, y, -13), Vector3(side * 77, y + 3, -33), 14, 14)
	if side < 0:
		_finger(Vector3(-81, 3, -17), Vector3(-76, 17, -29), 14, 15)
	else:
		_finger(Vector3(82, 4, -16), Vector3(75, 35, -19), 17, 18)
		_finger(Vector3(75, 35, -19), Vector3(52, 44, -18), 16, 16)
		_finger(Vector3(59, 49, -16), Vector3(53, 50, -16), 9, 4, NAIL)

func _hands() -> void:
	for side in [-1, 1]:
		var wrist = Vector3(68 * side, -54, 18)
		var arm = Vector3(59 * side, -111, 56)
		var axis = (wrist - arm).normalized()
		_finger(wrist, Vector3(78 * side, -17, 3), 37, 36)
		_finger(Vector3(81 * side, -29, -7), Vector3(81 * side, 4, -9), 23, 39)
		_grip(side)
		var thumb = Vector3(76 * side, -22, 12)
		var tip = Vector3(57 * side, 3 if side == 1 else -11, 12)
		_finger(wrist + axis * 8, thumb, 26, 22)
		_finger(thumb, tip, 19, 17)
		_finger(tip + Vector3(side * 5, -5, 7), tip + Vector3(0, 0, 7), 10, 4, NAIL)
		var cuff = _round(_rig, wrist - axis * 11, 49, 27, CUFF, true)
		cuff.quaternion = Quaternion(Vector3.UP, axis)
		for distance in [0, 4, 20]:
			var rib = _round(_rig, wrist - axis * distance, 50, 2, SLEEVE, true)
			rib.quaternion = cuff.quaternion
		_sleeve(wrist, axis, arm)
