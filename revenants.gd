extends Node3D

enum { HEAD, LEFT, RIGHT, CHEST, LEFT_LEG, RIGHT_LEG }
const CAST = [
	{ id = "porter", eyes = Vector4(366, 282, 445, 215), mouth = Vector2(433, 362) },
	{ id = "cleaner", eyes = Vector4(352, 285, 437, 247), mouth = Vector2(404, 363) },
	{ id = "regular", eyes = Vector4(333, 265, 420, 230), mouth = Vector2(391, 359) },
	{ id = "student", eyes = Vector4(346, 319, 448, 290), mouth = Vector2(393, 427) },
]
const HIP := Vector3(0, 0.88, 0)
const NECK := Vector3(0, 1.53, 0.09)
const MAX_DROPS := 768
const Routes = preload("res://swarm_routes.gd")

class Batch extends MultiMesh:
	var count := 0

	func _init(parent: Node3D, geometry: Mesh, surface: Material, capacity: int) -> void:
		transform_format = TRANSFORM_3D
		use_custom_data = true
		mesh = geometry
		instance_count = capacity
		visible_instance_count = 0
		var group := MultiMeshInstance3D.new()
		group.multimesh = self
		group.material_override = surface
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(group)

	func put(frame: Transform3D, appearance: Color) -> void:
		set_instance_transform(count, frame)
		set_instance_custom_data(count, appearance)
		count += 1

	func flush() -> void:
		visible_instance_count = count
		count = 0

class Island:
	var bounds: Rect2
	var grid: Vector2i
	var vertices := PackedInt32Array()
	var errors := PackedFloat32Array()

	func _init(rect: Rect2, resolution: Vector2i) -> void:
		bounds = rect
		grid = resolution
		vertices.resize((grid.x + 1) * (grid.y + 1))
		errors.resize(vertices.size())
		errors.fill(INF)

	func sample(i: int, pixel: Vector2) -> void:
		var p := (pixel - bounds.position) / bounds.size * Vector2(grid)
		var nearest := p.round()
		var slot := int(nearest.y) * (grid.x + 1) + int(nearest.x)
		var error := p.distance_squared_to(nearest)
		if error < errors[slot]:
			vertices[slot] = i
			errors[slot] = error

	func mesh(source: Array, height_scale: float, step: int, arm: bool) -> ArrayMesh:
		var positions := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		var width := 1 + grid.x / step
		for y in range(0, grid.y + 1, step):
			for x in range(0, grid.x + 1, step):
				var slot := y * (grid.x + 1) + x
				assert(is_finite(errors[slot]), "Missing vertex on costume atlas")
				var i := vertices[slot]
				var pos: Vector3 = source[Mesh.ARRAY_VERTEX][i] * height_scale
				if arm:
					pos.z += 0.34 * maxf(0.0, 1.12 - pos.y)
				positions.append(pos)
				normals.append(source[Mesh.ARRAY_NORMAL][i])
				uv.append(source[Mesh.ARRAY_TEX_UV][i])
				if x and y:
					var end := positions.size() - 1
					indices.append_array(PackedInt32Array([end - width - 1, end - width, end - 1, end - 1, end - width, end]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		var geometry := ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return geometry

class Pattern:
	var close: Array[ArrayMesh] = []
	var distant: Array[ArrayMesh] = []
	var material := ShaderMaterial.new()

	func _init(model: Dictionary) -> void:
		var scene: PackedScene = load("res://models/%s.glb" % model.id)
		var figure := scene.instantiate()
		var body: MeshInstance3D = figure.find_children("*", "MeshInstance3D")[0]
		material.shader = preload("res://revenant_skin.gdshader")
		material.set_shader_parameter("costume", body.get_active_material(0).albedo_texture)
		material.set_shader_parameter("eyes", model.eyes)
		material.set_shader_parameter("mouth", model.mouth)
		var source := body.mesh.surface_get_arrays(0)
		var height_scale := 1.81 / body.mesh.get_aabb().size.y
		figure.free()
		var islands: Array[Island] = [
			Island.new(Rect2(8.5, 8.5, 783, 464), Vector2i(48, 36)),
			Island.new(Rect2(1563.5, 8.5, 439, 947), Vector2i(18, 24)),
			Island.new(Rect2(1105.5, 8.5, 439, 947), Vector2i(18, 24)),
			Island.new(Rect2(8.5, 492.5, 1079, 1519), Vector2i(24, 24)),
			Island.new(Rect2(1563.5, 977.5, 439, 1019), Vector2i(18, 24)),
			Island.new(Rect2(1105.5, 977.5, 439, 1019), Vector2i(18, 24)),
		]
		var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			var px := uv[i] * 2048.0
			var part: int
			if px.x < 1100:
				if px.y < 480 and px.x > 800:
					continue
				part = HEAD if px.y < 480 else CHEST
			elif px.y < 960:
				part = LEFT if px.x > 1550 else RIGHT
			else:
				part = LEFT_LEG if px.x > 1550 else RIGHT_LEG
			islands[part].sample(i, px)
		for part in islands.size():
			var arm := part == LEFT or part == RIGHT
			var island := islands[part]
			close.append(island.mesh(source, height_scale, 1, arm))
			distant.append(island.mesh(source, height_scale, 4 if part == HEAD else 3, arm))

class Costume:
	static var _patterns := {}
	var close: Array[Batch] = []
	var distant: Array[Batch] = []

	func _init(parent: Node3D, model: Dictionary, capacity: int) -> void:
		if not _patterns.has(model.id):
			_patterns[model.id] = Pattern.new(model)
		var pattern: Pattern = _patterns[model.id]
		for part in pattern.close.size():
			close.append(Batch.new(parent, pattern.close[part], pattern.material, capacity))
			distant.append(Batch.new(parent, pattern.distant[part], pattern.material, capacity))

class Actor:
	var costume: Costume
	var seed: float
	var height: float
	var recoil := 0.0
	var down := 0.0
	var turn := 0.0
	var foot: Vector3
	var joints: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY, Transform3D.IDENTITY]

class Remnant:
	var batch: Batch
	var seed: float
	var pivot: Vector3
	var start: Vector3
	var finish: Vector3
	var rotation: Quaternion
	var rest: Quaternion
	var scale: Vector3
	var age := 0.0

class Drop:
	var position: Vector3
	var velocity: Vector3
	var radius: float
	var age: float
	var angle: float

var _costumes: Array[Costume] = []
var _actors: Array[Actor] = []
var _remnants: Array[Remnant] = []
var _drops: Array[Drop] = []
var _next_drop := 0
var _shadows: Batch
var _spray: Batch
var _pools: Batch
var _rng := RandomNumberGenerator.new()

var _routes: Routes

func setup(zombies: Array, routes: Routes, reserve := 0) -> void:
	_routes = routes
	var slots := maxi(zombies.size(), reserve)
	var capacity := ceili(float(slots) / CAST.size())
	for model: Dictionary in CAST:
		_costumes.append(Costume.new(self, model, capacity))
	for i in slots:
		var actor := Actor.new()
		actor.costume = _costumes[i % CAST.size()]
		actor.seed = fmod(0.36 + i * 0.618034, 1.0)
		actor.height = 0.974 + 0.061 * fmod(0.5 + i * 0.414214, 1.0)
		_actors.append(actor)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.01, 0.014, 0.02, 0.89), Color(0.01, 0.014, 0.02, 0)])
	var fade := GradientTexture2D.new()
	fade.gradient = gradient
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1, 0.5)
	var dark := StandardMaterial3D.new()
	dark.albedo_texture = fade
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_shadows = Batch.new(self, plane, dark, slots)
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://revenant_floor.gdshader")
	_pools = Batch.new(self, plane, wet, MAX_DROPS)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("820819")
	red.roughness = 0.29
	red.emission_enabled = true
	red.emission = Color("37000a")
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	_spray = Batch.new(self, bead, red, MAX_DROPS)

func _pivot(point: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, point - basis * point)

func _turn_for_fall(foot: Vector3, yaw: float) -> float:
	var start := foot + Vector3.UP * 0.18
	for angle: float in [0.0, PI / 2, -PI / 2, PI, PI / 4, -PI / 4, 3 * PI / 4, -3 * PI / 4]:
		var end := start + Vector3.FORWARD.rotated(Vector3.UP, yaw + angle) * 1.8
		if _routes.clear(start, end):
			return angle
	return 0.0

func pose(delta: float, zombies: Array, viewer: Vector3) -> void:
	for i in zombies.size():
		var z = zombies[i]
		if z.arrival and z.arrival.window == Vector3.ZERO:
			break
		var actor := _actors[i]
		actor.foot = z.position
		if z.dead:
			if actor.down == 0:
				actor.turn = _turn_for_fall(z.position, z.yaw)
			actor.down += delta
			if actor.down >= 5.0:
				continue
		actor.recoil = maxf(0.0, actor.recoil - delta * 4.0)
		var fall := smoothstep(0.0, 0.58, actor.down)
		var fade := smoothstep(3.6, 5.0, actor.down)
		var seed := actor.seed
		var swing := sin(z.stride) * (1.0 - fall)
		var lift := cos(z.stride) * (1.0 - fall)
		var yaw := Basis(Vector3.UP, z.yaw + actor.turn * smoothstep(0.0, 0.28, fall))
		var base := Transform3D(yaw, z.position)
		if not z.arrival:
			var shadow := base.translated_local(Vector3(0, 0.009, -fall * 0.78))
			_shadows.put(shadow.scaled_local(Vector3(0.96, 1, 0.65 + 1.75 * fall) * (1.0 - fade)), Color.WHITE)
		var tilt := Basis(Vector3.RIGHT, -fall * PI * 0.5)
		var root := base * Transform3D(tilt.scaled(Vector3.ONE * actor.height), Vector3(0, fall * 0.175, 0))
		var lean := (0.12 + 0.1 * seed + 0.04 * lift - actor.recoil * 0.45) * (1.0 - fall)
		var slump := Basis.from_euler(Vector3(lean, 0.10 * swing, 0.06 * lift + 0.08 * (seed - 0.5)))
		var torso := root * _pivot(HIP, slump)
		torso.origin.y += 0.023 * absf(lift)
		var cut := float(not z.left) + 2.0 * float(not z.right)
		var style := Color(seed, fade, cut / 3.0, float(not z.head))
		var batches := actor.costume.close if viewer.distance_squared_to(z.position) < 81.0 else actor.costume.distant
		batches[CHEST].put(torso, style)
		if z.head:
			var neck := Basis.from_euler(Vector3(-0.09 + 0.07 * swing, -0.07 * swing, 0.28 * (seed - 0.5) + 0.06 * lift))
			actor.joints[HEAD] = torso * _pivot(NECK, neck)
			batches[HEAD].put(actor.joints[HEAD], style)
		for side: int in [-1, 1]:
			var leg := LEFT_LEG if side == 1 else RIGHT_LEG
			var step := _pivot(HIP, Basis(Vector3.RIGHT, side * swing * 0.33))
			step.origin.y += 0.071 * maxf(0.0, side * lift) - 0.03 * swing * swing
			batches[leg].put(root * step, style)
			if not (z.left if side == 1 else z.right):
				continue
			var arm := LEFT if side == 1 else RIGHT
			var reach := -0.86 + side * (seed - 0.5) * 0.88 + side * 0.20 * swing
			var shoulder := Basis.from_euler(Vector3(lerpf(reach, 0.0, fall), 0, side * (0.15 + fall * 0.52)))
			actor.joints[arm] = torso * _pivot(Vector3(0.19 * side, 1.43, 0), shoulder)
			batches[arm].put(actor.joints[arm], style)
	_fall(delta)
	_blood(delta)
	_shadows.flush()
	for costume in _costumes:
		for batch in costume.close:
			batch.flush()
		for batch in costume.distant:
			batch.flush()

func impact(index: int, part: String, point: Vector3, direction: Vector3, dead: bool) -> void:
	var actor := _actors[index]
	actor.recoil = 1.0
	if part != "torso":
		var id := HEAD if part == "head" else (LEFT if part == "left" else RIGHT)
		var joint := actor.joints[id]
		var piece := Remnant.new()
		piece.batch = actor.costume.close[id]
		piece.seed = actor.seed
		piece.pivot = piece.batch.mesh.get_aabb().get_center()
		piece.start = joint * piece.pivot
		piece.finish = piece.start + direction * 1.6 + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
		piece.finish.y = 0.12 if id == HEAD else 0.10
		piece.finish = _routes.landing(actor.foot, piece.finish)
		piece.rotation = joint.basis.get_rotation_quaternion()
		piece.scale = joint.basis.get_scale()
		piece.rest = Quaternion.from_euler(Vector3(-PI / 2, _rng.randf_range(-PI, PI), 0))
		_remnants.append(piece)
	for i in (54 if dead else 36):
		if _next_drop == _drops.size():
			_drops.append(Drop.new())
		var drop := _drops[_next_drop]
		_next_drop = (_next_drop + 1) % MAX_DROPS
		drop.position = point
		drop.age = 0.0
		drop.angle = _rng.randf_range(-PI, PI)
		drop.velocity = Vector3(sin(drop.angle), 0, cos(drop.angle)) * _rng.randf_range(0.2, 2.6)
		drop.velocity += direction * _rng.randf_range(-1.45, 2.7)
		drop.velocity.y += _rng.randf_range(-2.2, 3.0)
		drop.radius = _rng.randf_range(0.009, 0.032) * (2.1 if i < 7 else 1.0)
		if i == 0:
			drop.position.y = 0.0
			drop.radius = 0.29 if dead else 0.19

func _fall(delta: float) -> void:
	for i in range(_remnants.size() - 1, -1, -1):
		var piece := _remnants[i]
		piece.age += delta
		if piece.age >= 4.5:
			_remnants.remove_at(i)
			continue
		var t := minf(1.0, piece.age / 0.73)
		var center := piece.start.lerp(piece.finish, t)
		center.y += t * (1.0 - t) * 3.5
		var spin := piece.rotation.slerp(piece.rest, t) * Quaternion(Vector3.RIGHT, TAU * t)
		var basis := Basis(spin).scaled(piece.scale)
		piece.batch.put(Transform3D(basis, center - basis * piece.pivot), Color(piece.seed, smoothstep(3.3, 4.5, piece.age), 1, 1))

func _blood(delta: float) -> void:
	for i in _drops.size():
		var drop := _drops[i]
		if drop.age >= 11.0:
			continue
		if drop.position.y > 0.0:
			drop.velocity.y -= delta * 10.8
			drop.position += drop.velocity * delta
			if drop.position.y > 0.0:
				var size := Vector3(0.55, 0.55, 0.65 + drop.velocity.length() * 0.6) * drop.radius
				var streak := Basis.looking_at(drop.velocity).scaled_local(size)
				_spray.put(Transform3D(streak, drop.position), Color.WHITE)
				continue
		drop.age += delta
		var spread := (0.35 + smoothstep(0.0, 0.42, drop.age)) * (1.0 - smoothstep(9.0, 11.0, drop.age))
		if spread > 0.0:
			var size := Vector3(3.2, 1, 5.0) * drop.radius * spread
			var frame := Transform3D(Basis(Vector3.UP, drop.angle).scaled_local(size), drop.position)
			frame.origin.y = 0.011 + i * 0.000008
			_pools.put(frame, Color(drop.age / 11.0, 0, 0))
	_spray.flush()
	_pools.flush()
