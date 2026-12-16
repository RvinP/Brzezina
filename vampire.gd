extends Node3D

const Regalia = preload("res://vampire_regalia.gd")
const Curses = preload("res://malediction.gd")
const HUNTER = preload("res://hero/student.glb")
const MATRON = preload("res://hero/cleaner.glb")
const FLESH = """
shader_type spatial;
uniform sampler2D hide_tex : source_color, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform mat4 to_face;
uniform vec4 vein : source_color;
uniform vec2 reaction;
varying vec3 face;
void vertex() {
    face = (to_face * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec3 dye = texture(hide_tex, UV).rgb;
    float grain = dot(dye, vec3(0.37, 0.48, 0.15));
    vec3 ash = mix(vec3(0.21, 0.19, 0.23), vein.rgb, 0.09);
    vec3 cloth = ash * (0.19 + 1.2 * grain) + 0.055 * dye;
    vec3 light = vec3(0.0);
    float wet = 0.0;
    float skin = 0.0;
    if (face.z > -0.095 && face.z < 0.058 && abs(face.x) < 0.12 && abs(face.y) < 0.15) {
        vec2 p = vec2(abs(face.x), face.y);
        float oval = length((p + vec2(0.0, 0.023)) / vec2(0.097, 0.119));
        skin = (1.0 - smoothstep(0.80, 1.12, oval)) * smoothstep(-0.095, -0.036, face.z);
        skin *= 1.0 - smoothstep(0.039, 0.058, face.z);
        vec2 eye = p - vec2(0.033, 0.0);
        eye.y -= 0.23 * eye.x;
        float pit = length(eye / vec2(0.038, 0.026));
        float cheek = length((p - vec2(0.061, -0.056)) / vec2(0.034, 0.028));
        float brow = abs(eye.y - 0.016 + 8.0 * eye.x * eye.x);
        float furrow = (1.0 - smoothstep(0.002, 0.010, brow)) * (1.0 - smoothstep(0.022, 0.036, abs(eye.x)));
        vec3 bone = vec3(0.92, 0.86, 0.81) * (0.30 + 0.83 * grain);
        bone *= mix(vec3(0.39, 0.31, 0.37), vec3(1.0), smoothstep(0.0, 1.20, cheek));
        bone *= (0.085 + 0.915 * smoothstep(0.44, 1.28, pit)) * (1.0 - 0.76 * furrow);
        float tear = abs(eye.x + 0.002 * sin(p.y * 159.0 + sign(face.x)) + 0.16 * p.y);
        float cut = (1.0 - smoothstep(0.0004, 0.003, tear)) * smoothstep(-0.075, -0.009, p.y);
        float jaw = length(vec2(p.x / 0.042, (p.y + 0.076 - p.x * p.x * 6.0) / 0.015));
        wet = skin * max(1.0 - smoothstep(0.80, 1.52, jaw), cut * step(p.y, 0.0));
        bone = mix(bone, vec3(0.29, 0.038, 0.061) * (0.33 + grain), wet);
        bone *= 0.04 + 0.96 * smoothstep(0.68, 0.96, jaw);
        cloth = mix(cloth, bone, skin);
        float slit = abs(eye.y) / 0.008 + pow(abs(eye.x) / 0.019, 1.55);
        float iris = 1.0 - smoothstep(0.004, 0.009, length(eye));
        float ember = 1.0 - smoothstep(0.55, 1.22, slit);
        light = vein.rgb * (ember * 1.15 + 0.28 * max(0.0, 1.0 - pit));
        light += vec3(1.0, 0.84, 0.54) * iris;
        light *= skin * (1.0 + 2.4 * reaction.x);
    }
    float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    ALBEDO = cloth;
    NORMAL_MAP = texture(relief, UV).rgb;
    NORMAL_MAP_DEPTH = 1.0 - 0.35 * skin;
    ROUGHNESS = 0.84 - 0.22 * skin - 0.33 * wet;
    EMISSION = light + cloth * (0.06 + 0.15 * skin) + vein.rgb * rim * rim * (0.035 + 0.39 * reaction.x);
    EMISSION += vec3(0.88, 0.18, 0.10) * reaction.y * (0.04 + 0.18 * grain + rim * rim);
}
"""

class Limb:
	var side: float
	var arm: int
	var elbow: int
	var hand: int
	var hip: int
	var knee: int
	var foot: int
	var thigh: float
	var shin: float
	var thigh_rest: float
	var shin_rest: float
	var reach: float

	func _init(rig: Skeleton3D, sign_x: float) -> void:
		side = sign_x
		var prefix := "Left" if side > 0 else "Right"
		arm = rig.find_bone(prefix + "UpperArm")
		elbow = rig.find_bone(prefix + "LowerArm")
		hand = rig.find_bone(prefix + "Hand")
		hip = rig.find_bone(prefix + "UpperLeg")
		knee = rig.find_bone(prefix + "LowerLeg")
		foot = rig.find_bone(prefix + "Foot")
		var upper := rig.get_bone_rest(knee).origin
		var lower := rig.get_bone_rest(foot).origin
		thigh = Vector2(upper.y, upper.z).length()
		shin = Vector2(lower.y, lower.z).length()
		thigh_rest = atan2(upper.z, -upper.y)
		shin_rest = atan2(lower.z, -lower.y)
		reach = -upper.y - lower.y

	func plant(rig: Skeleton3D, forward: float, lift: float, toe: float) -> void:
		var down := reach - lift
		var span := Vector2(forward, down).length()
		var bend := acos(clampf((span * span - shin * shin - thigh * thigh) / (2 * thigh * shin), -1, 1))
		var aim := atan2(forward, down) + atan2(shin * sin(bend), thigh + shin * cos(bend))
		rig.set_bone_pose_rotation(hip, Quaternion(Vector3.RIGHT, thigh_rest - aim))
		rig.set_bone_pose_rotation(knee, Quaternion(Vector3.RIGHT, bend + shin_rest - thigh_rest))
		rig.set_bone_pose_rotation(foot, Quaternion(Vector3.RIGHT, toe + aim - bend - shin_rest))

static var _shader: Shader
static var _bodies: Dictionary[Mesh, ArrayMesh] = {}
var _rig: Skeleton3D
var _hips: int
var _spine: int
var _neck: int
var _head: int
var _face: Transform3D
var _gaze: float
var _limbs: Array[Limb] = []
var _skin := ShaderMaterial.new()
var _robes := Regalia.new()
var _time := 0.0
var _phase := 0.0
var _run := 0.0
var _leap := 0.0
var _land := 0.0
var _raised := false
var _strike := 0.0

func _unsleeved(source: Mesh, skin: Skin) -> ArrayMesh:
	if _bodies.has(source):
		return _bodies[source]
	var sleeve := PackedByteArray()
	for i in skin.get_bind_count():
		var bone := skin.get_bind_name(i)
		sleeve.append(int(bone.ends_with("Arm") or bone.ends_with("Hand")))
	var arrays := source.surface_get_arrays(0)
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var remove := PackedByteArray()
	remove.resize(arrays[Mesh.ARRAY_VERTEX].size())
	var stride := joints.size() / remove.size()
	for v in remove.size():
		var start := v * stride
		var share := 0.0
		for j in range(start, start + stride):
			if sleeve[joints[j]]:
				share += weights[j]
				weights[j] = 0.0
		if share > 0.38:
			remove[v] = 1
		elif share > 0.0:
			for j in range(start, start + stride):
				weights[j] /= 1.0 - share
	var count := 0
	for i in range(0, indices.size(), 3):
		if remove[indices[i]] or remove[indices[i + 1]] or remove[indices[i + 2]]:
			continue
		indices[count] = indices[i]
		indices[count + 1] = indices[i + 1]
		indices[count + 2] = indices[i + 2]
		count += 3
	indices.resize(count)
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_bodies[source] = body
	return body

func setup(id: int) -> void:
	var matron := id in [1, 4, 7]
	var model: Node3D = (MATRON if matron else HUNTER).instantiate()
	model.rotation.y = PI
	var bulk := 1.19 if id in [2, 3] else (0.84 if id < 0 else 0.97)
	model.scale = Vector3(bulk, 1.13 if matron else 0.99, 0.88)
	add_child(model)
	_rig = model.find_children("*", "Skeleton3D")[0]
	_rig.reset_bone_poses()
	_hips = _rig.find_bone("Hips")
	_spine = _rig.find_bone("Spine")
	_neck = _rig.find_bone("Neck")
	_head = _rig.find_bone("Head")
	var eyes := Vector3(-0.016, 0.084, 0.133) if matron else Vector3(-0.031, 0.058, 0.222)
	var tilt := Vector3(-0.32, -0.17, 0.36) if matron else Vector3(0.06, -0.09, 0.30)
	_face = Transform3D(Basis.from_euler(tilt), eyes)
	if matron:
		_face = _face.translated_local(Vector3(-0.010, -0.004, 0))
	_gaze = (0.33 if matron else -0.045) + 0.015 * maxi(id, 0)
	var tint: Color = Curses.TINTS[id] if id >= 0 else Color("ff4428")
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D")[0]
	var original: BaseMaterial3D = mesh.get_active_material(0)
	mesh.mesh = _unsleeved(mesh.mesh, mesh.skin)
	if not _shader:
		_shader = Shader.new()
		_shader.code = FLESH
	_skin.shader = _shader
	_skin.set_shader_parameter("hide_tex", original.albedo_texture)
	_skin.set_shader_parameter("relief", original.normal_texture)
	_skin.set_shader_parameter("vein", tint)
	mesh.material_override = _skin
	for side: int in [-1, 1]:
		var limb := Limb.new(_rig, side)
		_limbs.append(limb)
		_rig.set_bone_pose_scale(limb.elbow, Vector3(0.94, 1.49 if id == 5 else 1.0, 0.96))
	_robes.fit(_rig, id, matron, tint, _face)
	pose(0.0, 0.0, false, 0.0, 0.0)

func pose(delta: float, speed: float, airborne: bool, windup: float, hurt: float) -> void:
	_time += delta
	_run = move_toward(_run, minf(speed / 5.2, 1.0), delta * 8.0)
	if airborne:
		_leap = move_toward(_leap, 1.0, delta * 7.0)
	else:
		_land = maxf(_leap, _land - delta * 5.5)
		_leap = 0.0
	if _raised and windup == 0.0:
		_strike = 1.0
	else:
		_strike = maxf(0.0, _strike - delta * 4.8)
	_raised = windup > 0.0
	var draw := smoothstep(0.0, 0.78, windup)
	var gait := _run * (1.0 - _leap)
	_phase += delta * minf(speed * 2.96 + 1.2, 17.0) * (1.0 - _leap)
	var stride := sin(_phase)
	var breath := sin(_time * 3.65)
	var drop := 0.033 + gait * (0.116 - 0.043 * stride * stride) + 0.09 * _leap + 0.095 * _land + draw * 0.047
	_rig.set_bone_pose_position(_hips, _rig.get_bone_rest(_hips).origin - Vector3.UP * drop)
	var lean := 0.14 + 0.36 * gait + 0.43 * _leap + 0.18 * _land + 0.025 * breath - 0.24 * draw + 0.42 * _strike - 0.48 * hurt
	var twist := stride * 0.22 * gait + draw * 0.34 - _strike * 0.26
	_rig.set_bone_pose_rotation(_spine, Quaternion.from_euler(Vector3(lean, twist, -twist * 0.28 + hurt * 0.14)))
	_rig.set_bone_pose_rotation(_neck, Quaternion.from_euler(Vector3(-0.8 * lean, -twist, 0.0)))
	var pitch := _gaze + 0.16 * _leap + 0.14 * draw - 0.23 * hurt
	_rig.set_bone_pose_rotation(_head, Quaternion.from_euler(Vector3(pitch, 0.08, -0.26 + 0.055 * breath - hurt * 0.36)))
	for limb in _limbs:
		var s := limb.side
		var swing := maxf(0.0, -s * cos(_phase)) * gait
		var front := -s * stride * gait * 0.325 + _leap * s * 0.34
		var lift := drop + swing * (0.235 - 0.067 * s * stride) + _leap * (0.23 + s * 0.09)
		limb.plant(_rig, front, lift, swing * 0.79 + _leap * (0.44 - s * 0.38))
		var pump := -s * stride * gait * 0.83
		var sweep := -0.26 + pump + _leap * (0.29 - s * 0.56) - 0.83 * draw - 1.42 * _strike + 0.57 * hurt
		var flare := 0.27 + 0.06 * breath + 0.12 * gait + 0.82 * _leap + 0.94 * draw
		_rig.set_bone_pose_rotation(limb.arm, Quaternion.from_euler(Vector3(sweep, -s * draw * 0.55, s * flare)))
		_rig.set_bone_pose_rotation(limb.elbow, Quaternion(Vector3.RIGHT, -0.39 - 0.77 * gait - 0.54 * draw + 0.28 * _strike))
		_rig.set_bone_pose_rotation(limb.hand, Quaternion.from_euler(Vector3(0.24 - draw * 0.7, s * 0.36, -s * 0.16)))
	_skin.set_shader_parameter("to_face", (_rig.get_bone_global_pose(_head) * _face).affine_inverse())
	_skin.set_shader_parameter("reaction", Vector2(windup, hurt))
	_robes.pose(_time, gait + _leap, windup, hurt)
