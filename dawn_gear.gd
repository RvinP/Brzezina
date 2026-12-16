extends "res://gear.gd"

const Arsenal = preload("res://arsenal.gd")
const GOLD := Color("c4945b")
const OXBLOOD := Color("67332b")
const ENAMEL := Color("323435")
const GLOVE := Color("493430")
const BAND := Color("271d1b")
const ARM_RADIUS := 25.0

var _arms: Dictionary[Vector3, Node3D] = {}
var _mark := Node3D.new()
var _models: Array[Node3D] = [_camera, _projector, _mark]
var _handle := Node3D.new()
var _seal := Node3D.new()
var _rank := 0
var _aura := QuadMesh.new()
var _glows: Array[StandardMaterial3D] = []

func _finishes() -> void:
	var grain := FastNoiseLite.new()
	grain.frequency = 0.087
	var pits := grain.get_seamless_image(256, 256)
	pits.convert(Image.FORMAT_RGB8)
	pits.adjust_bcs(1.0, 0.15, 1.0)
	pits.adjust_bcs(1.83, 1.0, 1.0)
	pits.generate_mipmaps()
	var wear := ImageTexture.create_from_image(pits)
	pits.clear_mipmaps()
	pits.bump_map_to_normal_map(1.4)
	pits.generate_mipmaps()
	var relief := ImageTexture.create_from_image(pits)
	for tint: Color in [GLOVE, BAND, OXBLOOD, SKIN, CUFF, SLEEVE, GOLD, ENAMEL, SILVER, STEEL, Color.WHITE]:
		var metal := tint in [GOLD, ENAMEL, SILVER, STEEL, Color.WHITE]
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.albedo_texture = wear
		paint.emission_enabled = true
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission = Color.WHITE
		paint.emission_energy_multiplier = 0.29 if metal else 0.13
		if tint == OXBLOOD:
			paint.uv1_scale = Vector3(1.8, 0.39, 1)
		elif tint == SKIN:
			paint.uv1_scale = Vector3(1.5, 5, 1)
		paint.normal_enabled = true
		paint.normal_texture = relief
		paint.normal_scale = 0.13 if metal else 0.32
		paint.metallic = 0.44 if metal else 0.0
		paint.roughness = 0.34 if metal else 0.72
		_materials[tint] = paint
	_materials[NAIL] = _materials[GLOVE]
	var steel := _materials[Color.WHITE]
	steel.vertex_color_use_as_albedo = true
	steel.vertex_color_is_srgb = true
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ink := StandardMaterial3D.new()
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[MINT] = ink

func _devices() -> void:
	_finishes()
	_camera.position = Vector3(28, -6, -13)
	_projector.position = Vector3(0, -6, -13)
	_sabre(Arsenal.ITEMS[0].tint)
	_bow(Arsenal.ITEMS[1].tint)
	_sign(Arsenal.ITEMS[2].tint)
	_mark.hide()
	_relics()
	_insignia()
	var haze := GradientTexture2D.new()
	haze.fill = GradientTexture2D.FILL_RADIAL
	haze.fill_from = Vector2(0.5, 0.5)
	haze.fill_to = Vector2(1, 0.5)
	haze.gradient = Gradient.new()
	haze.gradient.colors = PackedColorArray([Color(1,1,1,0.68), Color(1,1,1,0.19), Color(1,1,1,0)])
	haze.gradient.offsets = PackedFloat32Array([0, 0.46, 1])
	_aura.size = Vector2(1.65, 1.65)
	for item: Dictionary in Arsenal.ITEMS:
		var tint: Color = item.tint
		var gem := _materials[tint]
		gem.emission_energy_multiplier = 0.72
		gem.roughness = 0.17
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.albedo_texture = haze
		glow.albedo_color = tint
		_glows.append(glow)

func _ribbon(parent: Node3D, profile: Array[Vector3], bands: Array[Color]) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, profile.size()):
		for band in bands.size():
			surface.set_color(bands[band])
			var bevel := 0.46 if band * 2 >= bands.size() else -0.46
			surface.set_normal(Vector3(0, bevel, 1).normalized())
			surface.set_tangent(Plane(1,0,0,1))
			for corner: int in [0, 1, 2, 2, 1, 3]:
				var p := profile[i - 1 + (corner & 1)]
				var t := 2.0 * (band + (corner >> 1)) / bands.size() - 1.0
				var y := p.y + p.z * t
				var z := (1 - absf(t)) * p.z * 0.32
				if parent == _mark:
					z = sqrt(ARM_RADIUS * ARM_RADIUS - y * y) + 1.6
				surface.set_uv(Vector2(p.x / 110.0, t * 0.36))
				surface.add_vertex(Vector3(p.x, y, z))
	return _part(parent, surface.commit(), Vector3.ZERO, Vector3.ONE, MINT if parent == _mark else Color.WHITE)

func _sabre(tint: Color) -> void:
	var hilt: Node3D = _camera
	_box(hilt, Vector3.ZERO, Vector3(182, 28, 29), OXBLOOD, 6)
	for x in range(-78, 81, 10):
		_round(hilt, Vector3(x,0,0), 35, 9.5, BAND if (x + 78) % 20 == 0 else OXBLOOD, true).rotation.z = 1.34
	_round(hilt, Vector3(-93,0,0), 39, 27, GOLD)
	_round(hilt, Vector3(-93,0,0), 29, 30, ENAMEL)
	_round(hilt, Vector3(-93,0,0), 11, 33, GOLD)
	var blade: Array[Vector3] = []
	for i in 29:
		var t := i / 28.0
		blade.append(Vector3(88 + 273*t, 80*pow(t,3.8), (13 + 4*t)*(1-smoothstep(0.82,1,t))))
	_ribbon(hilt, blade, [STEEL, SILVER, ENAMEL, STEEL, SILVER, SILVER, SILVER, Color.WHITE])
	for side in [-1, 1]:
		var quillon := _ribbon(hilt, [Vector3(0,0,16), Vector3(45,0,9), Vector3(69,14,6), Vector3(79,35,0)], [GOLD, PAPER, BRASS])
		quillon.position.x = 93
		quillon.rotation.z = side * PI / 2
	_round(hilt, Vector3(93,0,0), 50, 34, GOLD)
	_round(hilt, Vector3(93,0,0), 40, 37, ENAMEL)
	_box(hilt, Vector3(93,0,0), Vector3(21,21,40), GOLD, 2).rotation.z = PI / 4
	_part(hilt, _ball, Vector3(93,0,19), Vector3(13,13,9), tint)

func _bow(tint: Color) -> void:
	var frame: Node3D = _projector
	_box(frame, Vector3.ZERO, Vector3(162,29,31), OXBLOOD, 6)
	_box(frame, Vector3(0,0,-89), Vector3(42,35,207), ENAMEL, 6)
	for side in [-1, 1]:
		_box(frame, Vector3(18*side,13,-89), Vector3(6,10,212), STEEL, 2)
		_box(frame, Vector3(20*side,-2,-90), Vector3(9,24,188), OXBLOOD, 3)
		for z in [-28, -135, -172]:
			_round(frame, Vector3(18*side,18,z), 7, 3, GOLD, true)
		var wing := _ribbon(frame, [Vector3(0,0,23), Vector3(61,14,21), Vector3(101,2,18), Vector3(146,-35,12), Vector3(183,-44,8), Vector3(212,-27,0)], [STEEL, ENAMEL, OXBLOOD, GOLD, OXBLOOD, STEEL])
		wing.position.z = -157
		wing.basis = Basis(Vector3.RIGHT * side, Vector3.FORWARD, Vector3.UP * side)
		var end := Vector3(side*183, 0, -113)
		var line := _round(frame, end * 0.5, 2, end.length(), SILVER, true)
		line.quaternion = Quaternion(Vector3.UP, end.normalized())
		_round(frame, end, 17, 15, GOLD, true)
	_round(frame, Vector3.ZERO, 48, 38, GOLD)
	_round(frame, Vector3.ZERO, 43, 41, ENAMEL)
	_round(frame, Vector3.ZERO, 28, 43, GOLD)
	_round(frame, Vector3.ZERO, 21, 45, BAND)
	_part(frame, _ball, Vector3(0,0,22), Vector3(14,14,8), tint)
	_round(_slide, Vector3(0,25,-110), 8, 224, SILVER)
	var crystal := _ribbon(_slide, [Vector3(0,0,0), Vector3(21,0,14), Vector3(61,0,0)], [SILVER, STEEL, ENAMEL, SILVER])
	crystal.basis = Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
	crystal.position = Vector3(0,25,-195)

func _sign(tint: Color) -> void:
	var ink: Array[Color] = [ENAMEL, tint, MINT, tint, ENAMEL]
	_ribbon(_mark, [Vector3(-58,0,0), Vector3(-22,0,3), Vector3(-16,0,0)], ink)
	_ribbon(_mark, [Vector3(-12,0,0), Vector3(0,0,5), Vector3(12,0,0)], ink)
	_ribbon(_mark, [Vector3(16,0,0), Vector3(22,0,3), Vector3(58,0,0)], ink)
	for side in [-1, 1]:
		_ribbon(_mark, [Vector3(-26,0,0), Vector3(-11,side*12,3), Vector3(0,side*16,3), Vector3(11,side*12,3), Vector3(26,0,0)], ink)
		for tip in [-1, 1]:
			_ribbon(_mark, [Vector3(tip*15,side*19,0), Vector3(tip*31,side*9,3), Vector3(tip*46,side*4,0)], ink)
	_orbit.position = Vector3(0, 0, -62)
	var sliver := TorusMesh.new()
	sliver.inner_radius = 59.4
	sliver.outer_radius = 60.0
	_part(_orbit, sliver, Vector3.ZERO, Vector3.ONE, tint).rotation.x = PI / 2
	var glint := PrismMesh.new()
	for i in 12:
		var angle := TAU * i / 12
		var axis := Vector3.UP.rotated(Vector3.BACK, angle)
		_part(_orbit, glint, axis*62, Vector3(3.2,17 if i % 3 == 0 else 6,1), tint).rotation.z = angle

func _ring(parent: Node3D, radius: float, width: float, tint: Color) -> MeshInstance3D:
	var hoop := TorusMesh.new()
	hoop.rings = 40
	hoop.ring_segments = 8
	hoop.inner_radius = radius - width
	hoop.outer_radius = radius
	var ring := _part(parent, hoop, Vector3.ZERO, Vector3.ONE, tint)
	ring.rotation.x = PI / 2
	return ring

func _insignia() -> void:
	_rig.add_child(_seal)
	_seal.position.z = 30
	_seal.hide()
	_ring(_seal, 30, 2, GOLD)
	for i in 7:
		var angle := TAU*i/7
		var point := Vector3.UP.rotated(Vector3.BACK, angle)*30
		_box(_seal, point, Vector3(9,9,5), PAPER).rotation.z = angle + PI/4

func _relics() -> void:
	_rig.add_child(_handle)
	_handle.position = Vector3(0,-6,-13)
	_handle.hide()
	_box(_handle, Vector3.ZERO, Vector3(174,28,30), OXBLOOD, 6)
	for x in [-88,-31,31,88]:
		_round(_handle, Vector3(x,0,0), 35, 7, GOLD, true).rotation.z = PI/2
	_round(_handle, Vector3.ZERO, 48, 34, GOLD)
	_round(_handle, Vector3.ZERO, 39, 38, ENAMEL)
	for slot in range(3, Arsenal.ITEMS.size()):
		var model := Node3D.new()
		_models.append(model)
		_rig.add_child(model)
		model.position = _handle.position + Vector3.UP*100
		model.hide()
		var tint: Color = Arsenal.ITEMS[slot].tint
		match slot:
			3:
				model.position = _handle.position
				_sickle(model, tint)
			4: _bell(model, tint)
			5:
				model.position = _handle.position
				_thorn(model, tint)
			6:
				model.position = _handle.position + Vector3.UP*16
				_fan(model, tint)
			7: _comet(model, tint)
			8: _eye(model, tint)
			9: _moon(model, tint)
			10: _lantern(model, tint)
			11: _crown(model, tint)

func _sickle(model: Node3D, tint: Color) -> void:
	var arc: Array[Vector3] = []
	for i in 25:
		var t := i/24.0
		var a := PI*(t-0.5)
		var width := (13+17*sin(t*PI))*(1.0-smoothstep(0.75,1,t))
		arc.append(Vector3(86+86*sin(a), -117*cos(a), width))
	var hook := _ribbon(model, arc, [SILVER, STEEL, ENAMEL, tint, ENAMEL, tint, Color.WHITE])
	hook.position.x = 99
	hook.rotation.z = PI/2
	_round(model, Vector3(99,0,0), 48, 35, GOLD)
	_round(model, Vector3(99,0,0), 39, 37, ENAMEL)
	_box(model, Vector3(99,0,0), Vector3(20,20,40), tint, 2).rotation.z = PI/4

func _bell(model: Node3D, tint: Color) -> void:
	var skirt := CylinderMesh.new()
	skirt.top_radius = 36
	skirt.bottom_radius = 63
	skirt.height = 63
	_part(model, _ball, Vector3(0,24,0), Vector3(79,79,79), GOLD)
	_part(model, skirt, Vector3(0,-7,0), Vector3.ONE, GOLD)
	_round(model, Vector3(0,23,0), 82, 8, ENAMEL, true)
	_round(model, Vector3(0,-38,0), 137, 13, ENAMEL, true)
	_round(model, Vector3(0,-45,0), 141, 6, tint, true)
	_part(model, _ball, Vector3(0,-52,0), Vector3.ONE*33, tint)
	_ring(model, 16, 6, GOLD).position.y = 70
	for i in 12:
		var a := TAU*i/12
		var gem := _box(model, Vector3(sin(a)*49,-8,cos(a)*49), Vector3(14,14,7), tint)
		gem.rotation = Vector3(0.4,a,PI/4)

func _thorn(model: Node3D, tint: Color) -> void:
	var stem: Array[Vector3] = []
	for i in 7:
		var side := 1 if i%2 == 0 else -1
		var joint := Vector3(83+i*39, side*9, 0)
		stem.append(Vector3(joint.x, joint.y, 19-i*3))
		if i < 6:
			var leaf := _ribbon(model, [Vector3(0,0,14), Vector3(18,side*27,12), Vector3(53,side*44,0)], [GOLD, ENAMEL, tint, SILVER])
			leaf.position = joint
			_part(model, _ball, joint+Vector3.BACK*6, Vector3.ONE*(15-i), tint)
	_ribbon(model, stem, [GOLD, ENAMEL, tint, PAPER, tint, ENAMEL, GOLD])

func _fan(model: Node3D, tint: Color) -> void:
	for i in range(-4,5):
		var length := 175 if i%2 == 0 else 147
		var panel := _ribbon(model, [Vector3(0,0,0), Vector3(92,0,13), Vector3(142,0,19), Vector3(length,0,0)], [GOLD, OXBLOOD, tint, PAPER, tint, OXBLOOD, ENAMEL])
		panel.rotation.z = PI/2 + i*0.25
	_round(model, Vector3.ZERO, 51, 22, GOLD)
	_round(model, Vector3.ZERO, 42, 24, ENAMEL)
	_round(model, Vector3.ZERO, 32, 26, tint)

func _comet(model: Node3D, tint: Color) -> void:
	for i in range(-2,3):
		var plume := _ribbon(model, [Vector3(0,0,12), Vector3(55,0,18), Vector3(94,-13,9), Vector3(164-26*absi(i),8,0)], [OXBLOOD, tint, PAPER, tint, GOLD])
		plume.rotation.z = 0.87 + i*0.26
	_part(model, _ball, Vector3.ZERO, Vector3.ONE*94, tint)
	_part(model, _ball, Vector3(0,0,22), Vector3.ONE*69, PAPER)
	_ring(model, 65, 5, GOLD).rotation = Vector3(0.38,0,-0.69)

func _eye(model: Node3D, tint: Color) -> void:
	_ring(model, 76, 4, tint)
	_ring(model, 68, 3, GOLD)
	for side in [-1,1]:
		_ribbon(model, [Vector3(-79,0,0), Vector3(-35,side*30,7), Vector3(0,side*37,9), Vector3(35,side*30,7), Vector3(79,0,0)], [GOLD, tint, SILVER])
	for i in 8:
		var bolt := _ribbon(model, [Vector3(66,0,4), Vector3(83,8,7), Vector3(88,-4,6), Vector3(106,0,0)], [GOLD, tint, PAPER])
		bolt.rotation.z = i*PI/4
	_round(model, Vector3.ZERO, 62, 16, ENAMEL)
	_round(model, Vector3.ZERO, 52, 18, tint)
	_part(model, _ball, Vector3(0,0,9), Vector3(16,44,12), ENAMEL)
	_part(model, _ball, Vector3(-7,9,15), Vector3.ONE*9, PAPER)

func _moon(model: Node3D, tint: Color) -> void:
	var crescent: Array[Vector3] = []
	for i in 33:
		var angle := PI*(i-16)/32
		crescent.append(Vector3(108*sin(angle), 65-107*cos(angle), 28*cos(angle)))
	_ribbon(model, crescent, [SILVER, tint, STEEL, ENAMEL, GOLD, tint, Color.WHITE])
	for i in 4:
		var ray := _ribbon(model, [Vector3(0,0,9), Vector3(11,0,5), Vector3(34,0,0)], [GOLD, PAPER, tint])
		ray.position.y = 37
		ray.rotation.z = i*PI/2
	_round(model, Vector3(0,-42,0), 31, 24, GOLD)
	_round(model, Vector3(0,-42,0), 23, 26, tint)

func _lantern(model: Node3D, tint: Color) -> void:
	var roof := CylinderMesh.new()
	roof.top_radius = 15
	roof.bottom_radius = 64
	roof.radial_segments = 6
	roof.height = 31
	_part(model, roof, Vector3(0,61,0), Vector3.ONE, ENAMEL)
	_ring(model, 18, 5, GOLD).position.y = 87
	for side in [-1,1]:
		_round(model, Vector3(0,side*47,0), 114, 9, GOLD, true)
		_round(model, Vector3(0,side*54,0), 96, 7, ENAMEL, true)
	for i in 6:
		var a := TAU*i/6
		_round(model, Vector3(49*cos(a),0,49*sin(a)), 7, 91, GOLD, true)
	_part(model, _ball, Vector3.ZERO, Vector3(53,88,53), tint)
	_box(model, Vector3.ZERO, Vector3(28,78,28), PAPER, 7).rotation.y = PI/4

func _crown(model: Node3D, tint: Color) -> void:
	_round(model, Vector3(0,-27,0), 145, 33, ENAMEL, true)
	for y in [-43,-12]:
		_round(model, Vector3(0,y,0), 155, 7, GOLD, true)
	for i in 10:
		var a := TAU*i/10
		var height := 82 if i%2 == 0 else 48
		var axis := Vector3(sin(a),0,cos(a))
		var crest := _ribbon(model, [Vector3(0,0,23), Vector3(26,0,12), Vector3(height,0,0)], [GOLD, PAPER, GOLD, BRASS, GOLD])
		crest.position = axis*71 + Vector3.DOWN*12
		crest.rotation = Vector3(0.19,a,PI/2)
		_part(model, _ball, axis*(71+height*0.19)+Vector3.UP*(height-13), Vector3.ONE*15, tint)
		_box(model, axis*72+Vector3.DOWN*27, Vector3(14,14,8), tint).rotation = Vector3(0,a,PI/4)

func _finger(a: Vector3, b: Vector3, width: float, depth: float, tint: Color = SKIN) -> void:
	super(a, b, width, depth, GLOVE if tint == SKIN else tint)

func _grip(side: int) -> void:
	if side < 0:
		super(side)
		return
	for i in 4:
		var x := 36 + i * 13
		var knuckle := Vector3(x, 14 - absf(i - 1.5) * 2, -4)
		_finger(Vector3(x, -19, -25), Vector3(x, 6, -30), 14, 14)
		_finger(Vector3(x, 6, -30), knuckle, 14, 14)
		_finger(knuckle, Vector3(x - 3, 0, 7), 13, 14)

func _sleeve(wrist: Vector3, axis: Vector3, _arm: Vector3) -> void:
	var cuff := wrist - axis * 14
	var arm := Node3D.new()
	_arms[cuff] = arm
	_rig.add_child(arm)
	_round(arm, Vector3.ZERO, ARM_RADIUS * 2, 1, SKIN, true)
	_round(arm, Vector3.DOWN * 21, 56, 20, GLOVE, true)
	for y in [12, 29]:
		_round(arm, Vector3.DOWN * y, 57, 2, GOLD, true)
	for x in [-15, 0, 15]:
		_part(arm, _ball, Vector3(x,-21,sqrt(784-x*x)), Vector3(5,5,4), GOLD)
	var guard := CylinderMesh.new()
	guard.top_radius = 26
	guard.bottom_radius = 39
	guard.height = 151
	_part(arm, guard, Vector3.DOWN * 207, Vector3.ONE, BAND)
	for y in [134, 147]:
		_round(arm, Vector3.DOWN * y, 57, 9, OXBLOOD, true)
	if wrist.x > 0:
		arm.add_child(_mark)
		_mark.position.y = -78
		_mark.rotation.z = PI / 2

func hold(slot: int, step_phase: float, swing: float, elapsed: float, rank: int = 0) -> void:
	var model := _models[slot]
	if _slot != slot:
		_models[_slot].hide()
		model.show()
		_handle.visible = slot >= 3
	pose(slot, step_phase, swing, 0)
	_orbit.visible = swing > 0
	var tint: Color = Arsenal.ITEMS[slot].tint
	_fill.light_color = tint.lerp(Color.WHITE, 0.34)
	_fill.light_energy = 0.055 + swing * 0.095
	if rank != _rank:
		_rank = rank
		_seal.visible = rank > 0
		for i in range(1, _seal.get_child_count()):
			_seal.get_child(i).visible = i <= rank
	if rank > 0:
		var pulse := sin(elapsed*5)
		_seal.rotation.z = elapsed*0.85
		_seal.scale = Vector3.ONE*(1.0 + 0.08*pulse + swing*0.45)
		_fill.light_energy += (0.03 + 0.01*rank)*(1.0 + 0.25*pulse)
	match slot:
		0:
			_rig.rotation.z += 0.98 + swing * 1.35
			_rig.rotation.x -= 0.25 + swing * 0.31
			_rig.position += Vector3(-0.01 - swing*0.076, -0.005, -0.02 - swing*0.027)
		1:
			_rig.position += Vector3(-0.028, -0.006, -0.018 + swing*0.026)
			_rig.rotation.y += 0.24
			_slide.position.z = -swing * 210
		2:
			_rig.position += Vector3(-0.072, 0.008 + swing*0.014, -0.026 - swing*0.041)
			_rig.rotation.z += 0.48 - swing * 0.29
			_orbit.scale = Vector3.ONE * (0.6 + 2.1 * swing)
			_fill.light_energy += 0.032 + 0.012 * sin(elapsed * 5)
		3:
			_rig.rotation.z += 0.68 + swing*1.83
			_rig.rotation.y += swing*0.52
			_rig.position += Vector3(-0.094,-0.012,-0.046)*swing
		4:
			_rig.rotation.z += 0.15 + swing*0.41
			_rig.position.y += swing*0.024
			model.rotation.z = sin(elapsed*2.7)*0.08 - swing*1.2
		5:
			_rig.rotation.z += 1.12 + swing*0.48
			_rig.rotation.x -= 0.22 + swing*1.08
			_rig.rotation.y += 0.28
			_rig.position += Vector3(-0.046,0.009,-0.052)*swing
		6:
			_rig.rotation.z += -0.31 + swing*0.57
			_rig.position.z -= 0.047*swing
			model.scale.x = 0.64 + swing*0.48
		7:
			_rig.rotation.x -= swing*0.35
			_rig.position.z += swing*0.018
			model.position.z = -13 - swing*178
			model.scale = Vector3.ONE*(1.0 + sin(elapsed*7)*0.04 + swing*0.24)
		8:
			_rig.position += Vector3(-0.013,0.008,-0.028)*swing
			model.rotation.z = sin(elapsed*1.8)*0.13 + swing*PI
			model.scale = Vector3.ONE*(0.89 + swing*0.26)
		9:
			_rig.rotation.z += -0.4 + swing*1.42
			_rig.position += Vector3(-0.072,0.016,-0.032)*swing
			model.rotation.z = swing*PI
		10:
			_rig.rotation.x += swing*0.32
			_rig.position += Vector3(-0.036,0.021,-0.042)*swing
			model.rotation.y = sin(elapsed*1.5)*0.26
			_fill.light_energy += 0.04 + sin(elapsed*11)*0.008
		11:
			_rig.rotation.z += swing*0.23
			_rig.position.y += swing*0.017
			model.rotation.y = elapsed*0.76 + swing*PI
			model.position.y = 94 + sin(elapsed*2)*7 + swing*42
	var local: Transform3D = _rig.transform.affine_inverse()
	for cuff in _arms:
		var arm := _arms[cuff]
		var elbow: Vector3 = local * Vector3(signf(cuff.x)*0.18, -0.13, -0.064)
		var up := (cuff - elbow).normalized()
		var right := up.cross(local.origin - cuff).normalized()
		arm.transform = Transform3D(Basis(right, up, right.cross(up)), cuff)
		var skin: MeshInstance3D = arm.get_child(0)
		skin.scale.y = cuff.distance_to(elbow)
		skin.position.y = -skin.scale.y * 0.5

func pickup(slot: int) -> Node3D:
	var relic := Node3D.new()
	var glow := _part(relic, _aura, Vector3.ZERO, Vector3.ONE, Arsenal.ITEMS[slot].tint)
	glow.material_override = _glows[slot]
	var model := _models[slot].duplicate() as Node3D
	relic.add_child(model)
	model.transform = Transform3D.IDENTITY
	model.show()
	match slot:
		0:
			model.position = Vector3(-0.18, -0.23, 0)
			model.rotation.z = 0.75
			model.scale = Vector3.ONE * 0.0024
		1:
			model.get_child(_slide.get_index()).position = Vector3.ZERO
			model.position = Vector3(0, -0.27, 0)
			model.rotation.x = 1.19
			model.scale = Vector3.ONE * 0.0026
		2:
			model.rotation.z = PI/2
			model.scale = Vector3(0.008, 0.013, 0.003)
		3, 5:
			var handle := _handle.duplicate() as Node3D
			model.add_child(handle)
			handle.position = Vector3.ZERO
			handle.show()
			model.position = Vector3(-0.12,-0.21,0)
			model.rotation.z = 0.78
			model.scale = Vector3.ONE*0.0031
		6:
			model.position.y = -0.34
			model.scale = Vector3.ONE*0.0037
		7:
			model.position = Vector3(-0.11,-0.13,0)
			model.scale = Vector3.ONE*0.0042
		_:
			model.scale = Vector3.ONE*0.0047
	return relic
