extends RefCounted

const IRON := Color("393341")
const BONE := Color("d8c6a5")
const BRASS := Color("cb995e")
const ASH := Color("66545e")
const HIDE := Color("39252a")
const PALE := Color("a3938b")
const THORN := Color("467d68")
const GORE := Color("991b32")
const BLOOD := Color("ff3824", 0.26)
const SIDES := [-1, 1]
const FINISH = """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 motion;
uniform vec4 vein : source_color;
uniform sampler2D fleck : repeat_enable, filter_linear_mipmap;
varying vec3 thread;
void vertex() {
    thread = VERTEX;
    float flap = sin(motion.x * 6.5 + VERTEX.y * 6.0 + abs(VERTEX.x) * 1.65);
    VERTEX.z -= UV.x * (0.32 * motion.y + 0.095 * flap);
    VERTEX.x += UV.x * 0.042 * cos(11.0 * VERTEX.z + motion.x * 5.0);
}
void fragment() {
    vec2 weave = thread.xy + thread.z * vec2(0.68, -0.46);
    float stain = texture(fleck, weave * 0.115).r;
    float grain = texture(fleck, weave * 0.83).r;
    float silk = max(-UV.y, 0.0);
    float metal = max(UV.y, 0.0);
    float wear = 0.58 * stain + 0.42 * grain;
    float hem = silk * smoothstep(0.69, 1.0, UV.x);
    if (hem * (1.0 - wear) > 0.63) { discard; }
    float rim = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
    float gleam = 1.0 - COLOR.a;
    float pit = metal * (1.0 - smoothstep(0.18, 0.45, wear));
    float edge = metal * smoothstep(0.45, 0.85, wear + rim * 0.32);
    vec3 dye = COLOR.rgb * (0.57 + 0.69 * wear + 0.18 * grain);
    dye = mix(dye, vec3(0.12, 0.16, 0.15), pit * 0.82);
    dye = mix(dye, vec3(0.99, 0.83, 0.61), edge * 0.24);
    dye *= 1.0 - hem * (0.55 - 0.44 * grain);
    ALBEDO = dye;
    METALLIC = metal * 0.68 - pit * 0.52;
    ROUGHNESS = clamp(0.63 + 0.22 * silk - 0.20 * metal + 0.28 * pit - 0.14 * edge + 0.25 * (0.5 - grain) - 0.31 * gleam, 0.21, 0.95);
    EMISSION = dye * (0.05 + gleam * gleam * (1.02 + 2.9 * motion.z));
    EMISSION += rim * rim * (dye * 0.23 + vein.rgb * (0.033 + 0.43 * motion.z));
    EMISSION += vec3(0.95, 0.19, 0.09) * motion.w * (0.032 + 0.12 * wear + rim * rim * (0.51 + wear));
}
"""

static var _shader: Shader
static var _hunter: Dictionary[String, ArrayMesh] = {}
var _finish := ShaderMaterial.new()
var _st := SurfaceTool.new()
var _count := 0
var _id: int
var _gem: Color
var _woman: bool
var _cloth: Color

func fit(rig: Skeleton3D, id: int, matron: bool, tint: Color, face: Transform3D) -> void:
	_id = id
	_woman = matron
	_gem = Color(tint, 0.24)
	_cloth = Color("352532").lerp(tint, 0.15)
	if not _shader:
		_shader = Shader.new()
		_shader.code = FINISH
		var rng := RandomNumberGenerator.new()
		rng.seed = 1904
		var pixels := PackedByteArray()
		pixels.resize(128 * 128)
		for i in pixels.size():
			pixels[i] = rng.randi() & 255
		var image := Image.create_from_data(128, 128, false, Image.FORMAT_L8, pixels)
		image.generate_mipmaps()
		_shader.set_default_texture_parameter("fleck", ImageTexture.create_from_image(image))
	_finish.shader = _shader
	_finish.set_shader_parameter("vein", tint)
	for bone: String in ["UpperChest", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]:
		var pin := BoneAttachment3D.new()
		rig.add_child(pin)
		pin.bone_idx = rig.find_bone(bone)
		var piece := MeshInstance3D.new()
		if id < 0 and _hunter.has(bone):
			piece.mesh = _hunter[bone]
		else:
			_count = 0
			_st.begin(Mesh.PRIMITIVE_TRIANGLES)
			match bone:
				"Head": _head()
				"UpperChest": _mantle()
				"LeftHand", "RightHand": _talons(1 if bone == "LeftHand" else -1)
				_:
					var child := bone.replace("UpperArm", "LowerArm") if bone.ends_with("UpperArm") else bone.replace("LowerArm", "Hand")
					_sleeve(rig.get_bone_rest(rig.find_bone(child)).origin, bone.ends_with("UpperArm"))
			_st.generate_normals()
			var geometry := _st.commit()
			piece.mesh = geometry
			if id < 0:
				_hunter[bone] = geometry
		if bone == "Head":
			piece.transform = face
		piece.material_override = _finish
		piece.extra_cull_margin = 0.4
		pin.add_child(piece)
	_st = null

func pose(time: float, speed: float, windup: float, hurt: float) -> void:
	_finish.set_shader_parameter("motion", Vector4(time, speed, windup, hurt))

func _point(p: Vector3, color: Color, flutter := 0.0, finish := 0.0) -> void:
	_st.set_color(color)
	_st.set_uv(Vector2(flutter, finish))
	_st.add_vertex(p)
	_count += 1

func _join(width: int) -> void:
	for i in range(_count - width, _count - 1):
		_st.add_index(i - width)
		_st.add_index(i + 1 - width)
		_st.add_index(i)
		_st.add_index(i)
		_st.add_index(i + 1 - width)
		_st.add_index(i + 1)

func _tine(path: Array[Vector3], radius: float, color: Color, tip := 0.001) -> void:
	var metal := 1.0 if color == BRASS or color == IRON else 0.0
	var sides := 12 if radius > 0.035 else 8
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
		var side := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.UP).normalized()
		var depth := side.cross(axis)
		var t := float(i) / (path.size() - 1)
		for j in sides + 1:
			var angle := (j % sides) * TAU / sides
			var radial := cos(angle) * side + sin(angle) * depth
			_point(path[i] + radial * lerpf(radius, tip, t), color.darkened(0.27 * (1.0 - t)), 0.0, metal)
		if i:
			_join(sides + 1)

func _hoop(center: Vector3, x: float, y: float, radius: float, tint: Color) -> void:
	var loop: Array[Vector3] = []
	for i in 33:
		var angle := i * TAU / 32.0
		loop.append(center + Vector3(x * cos(angle), y * sin(angle), 0))
	_tine(loop, radius, tint, radius)

func _pendant(center: Vector3, size: float, tint: Color) -> void:
	var belly := center - Vector3.UP * size * 0.24
	_tine([belly, center + Vector3.UP * size], size * 0.45, tint)
	_tine([belly, center - Vector3.UP * size * 0.77], size * 0.45, tint)

func _sleeve(end: Vector3, upper: bool) -> void:
	var axis := end.normalized()
	var across := axis.cross(Vector3.BACK).normalized()
	var depth := across.cross(axis)
	var profile := [0.025, 0.092, 0.096, 0.083, 0.086, 0.071, 0.067, 0.056, 0.022] if upper else [0.025, 0.061, 0.069, 0.064, 0.057, 0.051, 0.045, 0.049, 0.029]
	for j in profile.size():
		var t := j / 8.0
		var center := axis * lerpf(-0.066, end.length() + 0.042, t)
		var piping := j == 2 or j == 7
		var color := BRASS if piping and _id >= 0 else (_cloth if upper else HIDE)
		for i in 25:
			var a := (i % 24) * TAU / 24
			var fold := sin(8 * a + t * 1.8)
			var r := float(profile[j]) * (1.0 + (0.077 if upper else 0.027) * fold)
			var p := center + r * (across * cos(a) + depth * sin(a))
			_point(p, color.darkened(0.15 * (1.0 - fold)), 0.0, 1.0 if piping else (-1.0 if upper else 0.0))
		if j:
			_join(25)

func _talons(s: int) -> void:
	var wrist := Vector3(-s * 0.006, -0.018, 0.0)
	_tine([Vector3.UP * 0.022, wrist, wrist - Vector3.UP * 0.063], 0.035, HIDE, 0.032)
	var thumb := wrist + Vector3(-s * 0.034, -0.034, 0.060)
	_tine([wrist, thumb, thumb + Vector3(-s * 0.037, -0.028, -0.007)], 0.020, PALE, 0.007)
	for i in 4:
		var finger := float(i) - 1.5
		var root := wrist + Vector3(0, 0, finger * 0.021)
		var knuckle := root + Vector3(s * 0.012, -0.074, finger * 0.013)
		var nail := knuckle + Vector3(-s * 0.019, -0.066 + absf(finger) * 0.013, 0.011)
		_tine([root, knuckle], 0.017, HIDE, 0.016)
		_tine([knuckle, nail], 0.015, PALE, 0.010)
		var end := nail + Vector3(-s * 0.027, -0.038, 0.009)
		_tine([nail, end, end + Vector3(-s * 0.033, -0.014, 0.008)], 0.010, BONE)
		if _id == 5:
			_tine([knuckle, end, end + Vector3(-s * 0.095, -0.22, 0.17)], 0.017, _gem)

func _head() -> void:
	for side: int in SIDES:
		var fang := Vector3(0.020 * side, -0.062, -0.010)
		_tine([fang, fang + Vector3(0, -0.006, 0.020), fang + Vector3(0, -0.018, 0.022), fang + Vector3(-0.005 * side, -0.036, 0.012)], 0.0075, Color("fff3dc", 0.84))
		var ear := Vector3(side * 0.077, -0.028, -0.072)
		var tip := ear + Vector3(0.104 * side, 0.116, -0.101)
		var rim := ear + Vector3(0.047 * side, 0.056, -0.029)
		_tine([ear, rim, tip], 0.033, ASH)
		_tine([ear, rim + Vector3(0, 0.003, 0.016), tip], 0.013, PALE)
	match _id:
		0, 1: _veil()
		2, 3: _mitre()
		4, 5: _briars()
		6, 7: _antlers()
		8, 9: _diadem()

func _veil() -> void:
	var white := _id == 1
	var linen := Color("ded3c7") if white else Color("3b3033")
	for j in 16:
		var t := float(j) / 15.0
		var dome := sin(PI * 0.5 * minf(1, t * 3.2))
		var gap := smoothstep(0.15, 0.41, t) * 0.69
		for i in 49:
			var a := lerpf(gap, TAU - gap, i / 48.0)
			var fold := 0.013 * sin(13 * a + t * 2.2)
			var r := (0.21 + fold + t * t * (0.26 if white else 0.1)) * dome
			var hem := t * t * t
			var y := 0.295 - 0.61 * t - hem * (0.32 if white else 0.04) + hem * 4 * fold
			var trim := i < 2 or i > 46 or j == 14
			_point(Vector3(r * sin(a), y, r * cos(a) - 0.09 - 0.32 * hem), BRASS if trim else linen.darkened(0.32 * t), hem, 1.0 if trim else -1.0)
		if j:
			_join(49)
	var emblem := Vector3(0, 0.167, 0.139)
	_tine([emblem - Vector3.BACK * 0.086, emblem], 0.084, IRON, 0.048)
	_eye(emblem, 0.086)

func _eye(p: Vector3, size: float) -> void:
	_hoop(p, size, size * 0.51, size * 0.11, BRASS)
	_pendant(p, size * 0.48, _gem)

func _mitre() -> void:
	var tall := _id == 3
	for j in 6:
		var t := j * 0.2
		for i in 33:
			var a := i * TAU / 32.0
			var y := 0.084 + t * (0.31 + 0.19 * absf(cos(a)) if tall else 0.16 + 0.064 * cos(a * 8))
			var r := 0.186 + 0.025 * sin(t * PI) - 0.046 * t
			_point(Vector3(r * sin(a), y, r * cos(a) - 0.086), BRASS if j in [0, 1, 5] else IRON, 0, 1.0)
		if j:
			_join(33)
	_cross(Vector3(0, 0.325 if tall else 0.156, 0.129), 0.151 if tall else 0.073)

func _cross(p: Vector3, size: float) -> void:
	var bar := Vector3.RIGHT * size * 0.65
	_tine([p - bar, p + bar], size * 0.15, BRASS, size * 0.15)
	_tine([p + Vector3.UP * size * 0.77, p - Vector3.UP * size], size * 0.17, BRASS, size * 0.12)
	_pendant(p + Vector3.BACK * size * 0.17, size * 0.26, _gem)

func _briars() -> void:
	for j in 2:
		var loop: Array[Vector3] = []
		for i in 33:
			var a := TAU * i / 32.0
			var outward := Vector3(sin(a), 0, cos(a))
			var p := Vector3(0, 0.12 + j * 0.09 + sin(5 * a + j * PI) * 0.036, -0.095) + outward * (0.215 + 0.075 * j)
			loop.append(p)
			if i % 2 == 1:
				var length := 0.147 + 0.075 * cos(7 * a) + 0.045 * j
				_tine([p, p + (outward + Vector3.UP) * length * 0.55, p + (0.57 * outward + Vector3.UP) * length], 0.03, THORN)
				_pendant(p, 0.032, _gem)
		_tine(loop, 0.026, THORN, 0.026)

func _antlers() -> void:
	for s: int in SIDES:
		var scale := 1.0 if _id == 6 else 0.62
		var base := Vector3(s * 0.088, 0.141, -0.093)
		var branch: Array[Vector3] = [base]
		for i in 6:
			var t := float(i + 1) / 6.0
			var p := base + Vector3(s * (0.88 * t - 0.25 * t * t * t), 0.14 * t + 0.57 * pow(t, 3), -0.18 * t) * scale
			branch.append(p)
			var spur := p + Vector3(-s * 0.051, 0.16 + 0.06 * sin(5 * t + s), 0.11) * scale
			_tine([p, spur], 0.042 * scale, BONE, 0.019 * scale)
			_tine([spur, spur + Vector3(s * 0.057, 0.148, 0.015) * scale], 0.02 * scale, BRASS)
		_tine(branch, 0.071 * scale, BONE, 0.018)

func _diadem() -> void:
	for i in 14:
		var a := TAU * i / 14.0
		var ray := Vector3(sin(a), 0, cos(a))
		var root := Vector3(0, 0.105, -0.097) + ray * 0.172
		var height := 0.23 + 0.23 * absf(sin(a * 2))
		var tip := root + ray * 0.086 + Vector3.UP * height
		_tine([root, root + ray * 0.097 + Vector3.UP * 0.19, tip], 0.077, IRON)
		_pendant(root + ray * 0.081, 0.037, BLOOD)

func _doublet() -> void:
	var waist := 0.31 if _woman else 0.42
	for j in 17:
		var t := j / 16.0
		var y := 0.104 - t * (waist + 0.31)
		var belt := j == 11 or j == 12
		var width := 0.242 - 0.048 * sin(PI * t) + 0.018 * sin(2 * PI * t)
		var depth := (0.185 if _woman else 0.210) - 0.023 * smoothstep(0.42, 0.72, t)
		for i in 49:
			var a := (i % 48) * TAU / 48
			var fold := 0.009 * sin(11 * a + t * 2.0) + 0.005 * sin(24 * t - a * 2.0)
			var seam := i == 1 or i == 47
			var tuck := 0.008 if belt else fold
			var p := Vector3((width + tuck) * sin(a), y, (depth + tuck) * cos(a) + 0.008)
			var color := HIDE if belt else _cloth.darkened(0.20 - 19.0 * fold)
			_point(p, BRASS if seam else color, 0, 1.0 if seam else (0.0 if belt else -1.0))
		if j:
			_join(49)
	for i in 5:
		var button := Vector3(0, -i * waist * 0.21, 0.192 if _woman else 0.217)
		_tine([button - Vector3.BACK * 0.015, button + Vector3.BACK * 0.013], 0.013, BRASS, 0.006)

func _mantle() -> void:
	_doublet()
	var hunter := _id < 0
	for j in 15:
		var t := j / 14.0
		var trail := t * t
		var gap := 0.29 + smoothstep(0.08, 0.75, t) * 0.98
		var spread := 0.18 + 0.158 * smoothstep(0.0, 0.15, t) + trail * (0.14 if hunter else 0.33)
		for i in 97:
			var a := lerpf(gap, TAU - gap, i / 96.0)
			var fold := sin(14 * a + t * 2.0) + 0.42 * cos(27 * a)
			var tear := 0.10 * sin(5.1 * i) + 0.077 * sin(1.63 * i) - 0.096 * pow(absf(sin(i * 19.7)), 12)
			var r := spread + fold * (0.017 + trail * 0.037)
			var y := 0.154 - t * (1.04 if hunter else 1.27) + trail * trail * tear
			var z := (r * 0.89 + 0.038) * cos(a) - trail * 0.24 - 0.045
			var trim := i == 1 or i == 95
			var thread := (GORE if hunter else BRASS) if trim else _cloth.lightened(0.069 * fold)
			_point(Vector3(r * sin(a), y, z), thread.darkened(0.33 * trail), trail, 1.0 if trim else -1.0)
		if j:
			_join(97)
	var brooch := Vector3(0, 0.017, 0.206 if _woman else 0.237)
	_pendant(brooch, 0.061, _gem)
	for s: int in SIDES:
		_tine([brooch, Vector3(0.112 * s, 0.046, 0.206), Vector3(0.24 * s, 0.116, 0.061)], 0.024, ASH if hunter else BRASS, 0.013)
		if _id in [2, 3]:
			var anvil := Vector3(0.31 * s, 0.121, 0.02)
			_tine([anvil - Vector3.UP * 0.19, anvil], 0.125, IRON, 0.095)
			_tine([anvil, anvil + Vector3(s * 0.27, 0.055, 0)], 0.125, BRASS, 0.035)
			_cross(anvil + Vector3.BACK * 0.134, 0.091)
		if _id in [4, 5] or _id == 2:
			_ribs(s)
		if _id in [6, 7]:
			for j in 8:
				var quill := Vector3(s * (0.135 + j * 0.026), 0.11 - j * 0.011, 0.093)
				_tine([quill, quill + Vector3(0.15 * s, 0.072, 0), quill + Vector3(0.21 * s, 0.144 - 0.052 * j, -0.081)], 0.067, ASH)
		if _id >= 8:
			for j in 4:
				var bead := Vector3(s * (0.042 + j * 0.042), -0.12 - 0.051 * j, 0.211)
				_tine([brooch, bead], 0.008, BRASS, 0.004)
				_pendant(bead, 0.044, BLOOD)
		if _id == 8:
			_banner(s)
		if _id in [7, 9]:
			_wing(s)
	match _id:
		0:
			var bow := brooch - Vector3.UP * 0.13
			_hoop(bow, 0.084, 0.084, 0.019, BRASS)
			_tine([bow - Vector3.UP * 0.075, bow - Vector3.UP * 0.398], 0.023, BRASS, 0.023)
			for j in 3:
				var tooth := bow - Vector3.UP * (0.275 + 0.052 * j)
				_tine([tooth, tooth + Vector3.RIGHT * (0.117 - 0.021 * j)], 0.019, BRASS, 0.019)
		1: _eye(brooch - Vector3.UP * 0.148, 0.123)
		3: _cross(brooch - Vector3.UP * 0.178, 0.262)
		9: _eclipse()

func _ribs(s: int) -> void:
	var color := BONE if _id == 2 else THORN
	for j in 6:
		var y := 0.04 - j * 0.091
		var root := Vector3(s * (0.18 + 0.042 * sin(j * 0.93)), y, 0.072)
		var bend := root + Vector3(0.011 * s, -0.078, 0.096)
		var tip := Vector3(0.02 * s, y - 0.065, 0.241)
		_tine([root, bend, tip + Vector3(s * 0.089, -0.025, -0.019), tip], 0.044, color, 0.012)
		if _id != 2:
			_tine([bend, bend + Vector3(0.135 * s, 0.03, 0.058), bend + Vector3(0.21 * s, 0.13, 0.02)], 0.03, color)
			_pendant(tip, 0.031, _gem)

func _banner(s: int) -> void:
	var staff := Vector3(s * 0.47, 0.64, -0.31)
	_tine([Vector3.ZERO, staff], 0.053, IRON, 0.024)
	_tine([staff, staff + Vector3(s * 0.55, 0.11, 0.0)], 0.036, BRASS, 0.012)
	for j in 12:
		var t := j / 11.0
		for i in 17:
			var x := i / 16.0
			var length := 1.31 + 0.36 * sin(i * 5.33)
			var p := staff + Vector3(s * (x * 0.53 + 0.21 * t), 0.11 * x - lerpf(1.31, length, t * t * t) * t, 0.071 * sin(i * 1.26 + 3 * t) - t * 0.53)
			_point(p, GORE if i in [0, 1, 15, 16] or j == 1 else IRON, t, -1.0)
		if j:
			_join(17)
	_pendant(staff + Vector3(0.26 * s, -0.22, 0.095), 0.132, BLOOD)

func _wing(s: int) -> void:
	var moth := _id == 7
	var root := Vector3(s * 0.097, 0.035, -0.235)
	for j in 13:
		var t := j / 12.0
		for i in 49:
			var u := i / 48.0
			var a := lerpf(0.87, -1.05, u)
			var scallop := absf(sin(u * 6.0 * PI))
			var r := 1.26 - 0.39 * u + 0.22 * absf(sin(2.0 * PI * u)) if moth else 1.83 - 0.72 * u - 0.31 * scallop
			var p := Vector3(s * cos(a) * r, sin(a) * r, -0.38 + 0.19 * scallop) * t
			p.y += 0.31 * sin(PI * t) * (1.0 - u)
			var pigment := Color("86628e") if moth else Color("711f31")
			var vein := i % 8 == 0 or j == 12
			if vein:
				pigment = BRASS if moth else IRON
				p.z += t * 0.028
			elif j == 11 or i % 8 == 1:
				pigment = Color(_gem, 0.43)
			else:
				pigment = pigment.darkened(0.18 * cos(39.0 * u + 2.0 * t))
			if moth:
				var spot := Vector2((t - 0.65) * 5.2, (u - (0.275 if u < 0.5 else 0.705)) * 11.0).length()
				if spot < 1.25:
					pigment = BRASS if spot > 0.86 else (IRON if spot > 0.42 else _gem)
			_point(root + p, pigment.darkened(0.47 * (1.0 - t)), t * t, 0.64 if vein else 0.0)
		if j:
			_join(49)

func _eclipse() -> void:
	var sun := Vector3(0, 0.39, -0.57)
	_point(sun, Color("100d17"))
	var center := _count - 1
	for i in 33:
		_point(sun + Vector3.UP.rotated(Vector3.BACK, -TAU * i / 32.0) * 0.54, Color("100d17"))
		if i:
			_st.add_index(center)
			_st.add_index(center + i)
			_st.add_index(center + i + 1)
	_hoop(sun, 0.544, 0.544, 0.041, BLOOD)
	_hoop(sun, 0.608, 0.608, 0.012, Color("ffae52", 0.13))
	for i in 43:
		var radial := Vector3.UP.rotated(Vector3.BACK, TAU * i / 43.0)
		var edge := sun + radial * 0.561
		var flame := sun + radial.rotated(Vector3.BACK, 0.12) * (0.762 + 0.094 * sin(2.36 * i))
		_tine([edge, edge + radial * 0.092, flame], 0.036, BLOOD)
