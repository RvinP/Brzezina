extends "res://masonry.gd"

const START := Vector3(0, 0, 24)
const PORTAL := Vector3(0, 0, -27.65)
const DOOR_SIZE := Vector3(3.6, 3.2, 0.3)
const BOUNDS := Rect2(-29, -38.25, 58, 68.25)
const PERCHES := [
	[Vector3(5, 3.8, -6), Vector3(0, 0, -6)],
	[Vector3(-4.6, 4.35, 8), Vector3(0, 0, 8)],
	[Vector3(5.2, 3.7, 20), Vector3(0, 0, 20)],
	[Vector3(-5.8, 4.1, -21), Vector3(-1, 0, -21)],
	[Vector3(-23, 3.65, -7), Vector3(-19, 0, -7)],
	[Vector3(23, 4.5, 6), Vector3(19, 0, 6)],
	[Vector3(23, 3.8, -21), Vector3(19, 0, -21)],
	[Vector3(-23, 4.2, 21), Vector3(-19, 0, 21)]
]
const OAK := 0x43332e
const BARK := 0x302728
const ASH := 0x796151
const MARL := 0x817671
const LIME := 0xc3b29a
const CINDER := 0x26232a
const RIME := 0xc2ced0
const FLAME := 0xffb35d
const PLASTER := 7
const TIMBER := 8
const SLATE := 9
const ROAD := 10
const BIRCH := 11
const WINTER := """
shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D footprint : repeat_disable, filter_linear_mipmap;
varying vec3 world;
varying float kind;

void vertex() {
    kind = INSTANCE_CUSTOM.x;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 n = abs(MODEL_NORMAL_MATRIX * NORMAL);
    if (kind == 11.0) {
        UV = vec2(dot(world.xz, vec2(0.8, 0.6)), world.y);
    } else if (kind == 8.0) {
        vec3 span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
        vec3 p = VERTEX * span;
        UV = span.y > max(span.x, span.z) ? vec2(p.x + p.z, p.y) : vec2(p.y + min(span.x, span.z) * (VERTEX.x + VERTEX.z), p.x + p.z);
        UV += MODEL_MATRIX[3].xy;
    } else {
        UV = n.y > max(n.x, n.z) ? world.xz : (n.x > n.z ? world.zy : world.xy);
    }
}

float noise_at(vec2 p) {
    return texture(grain, p / 128.0).r;
}

float masonry(vec2 p, vec2 block, float wear) {
    vec2 grid = (p + 0.024 * wear) / block;
    grid.x += mod(floor(grid.y), 2.0) * 0.5;
    vec2 d = abs(fract(grid) - 0.5) * block;
    vec2 inset = max(d - block * 0.5 + 0.046, vec2(0.0));
    float aa = max(0.001, length(fwidth(p)) * 0.45);
    float joint = smoothstep(0.035 - aa, 0.035 + aa, length(inset));
    float value = textureLod(grain, (floor(grid) + 0.5) / 128.0, 0.0).r;
    return mix(0.94, (0.78 + value * 0.42) * (1.0 - 0.48 * joint), 1.0 - smoothstep(0.04, 0.15, aa));
}

vec3 relief_normal(vec3 p, vec3 n, float height) {
    vec3 dx = dFdx(p);
    vec3 dy = dFdy(p);
    vec3 u = cross(dy, n);
    vec3 v = cross(n, dx);
    float area = dot(dx, u);
    vec3 slope = u * dFdx(height) + v * dFdy(height);
    return normalize(max(abs(area), 0.00000001) * n - sign(area) * slope);
}

void fragment() {
    int k = int(kind + 0.5);
    vec3 c = COLOR.rgb;
    float fleck = noise_at(UV * 89.0) - 0.5;
    float coarse = noise_at(UV * 7.8) - 0.5;
    float stain = noise_at(UV * 1.35) - 0.5;
    float wear = stain + coarse * 0.55 + fleck * 0.3;
    float rough = 0.86;
    if (k == 10) {
        vec2 map = world.xz / 64.0 + 0.5;
        float shade = textureLod(footprint, map, 2.3).r + textureLod(footprint, map, 4.1).r;
        float along = min(abs(world.x), abs(abs(world.x) - 19.0));
        float across = abs(abs(world.z + 1.0) - 15.0);
        float lane = min(along, across);
        vec2 paving = along < across ? world.zx : world.xz;
        float rut = 1.0 - smoothstep(0.06, 0.19, abs(lane - 0.76 + 0.2 * (noise_at(paving * 0.55) - 0.5)));
        float wet = smoothstep(0.12, 0.38, stain - 0.23 * coarse + rut * 0.36);
        vec3 mud = mix(vec3(0.36, 0.30, 0.24), vec3(0.18, 0.16, 0.15), wet);
        float stones = 1.0 - smoothstep(0.9, 2.4, lane + wear * 1.7 + 0.66 * rut);
        paving += vec2(0.14 * stain, 0.065 * coarse) + 0.03 * wear;
        float cobble = masonry(paving, vec2(0.31, 0.22), wear);
        c = mix(mud, c * cobble * (1.0 - 0.21 * wet), stones);
        float drift = wear + min(lane, 4.0) * 0.09 + shade * 0.45;
        float snow = smoothstep(0.55, 0.82, drift);
        c = mix(c, vec3(0.72, 0.76, 0.77), snow);
        c *= 1.0 - min(0.68, shade * 0.49);
        float height = mix(0.024 * coarse - 0.022 * rut, 0.034 * (cobble - 0.9), stones);
        NORMAL = relief_normal(VERTEX, NORMAL, (height + 0.002 * fleck) * (1.0 - wet * 0.69) + snow * 0.019);
        rough = mix(0.91 - wet * 0.68, 0.86, snow);
    } else if (k == 5) {
        vec2 tile = vec2(UV.x + UV.y, UV.x - UV.y) * 0.7071;
        float slab = masonry(tile, vec2(0.76), wear);
        c *= slab * (1.0 - 0.48 * smoothstep(3.5, 5.5, abs(world.x)));
        NORMAL = relief_normal(VERTEX, NORMAL, slab * 0.023 + coarse * 0.003);
        rough = 0.43 + 0.24 * stain;
    } else if (k == 7 || k == 1) {
        float damp = 1.0 - smoothstep(0.0, 1.7, world.y);
        float runoff = noise_at(UV * vec2(18.0, 0.8));
        float peel = k == 1 ? 1.0 : smoothstep(0.18, 0.25, wear + 0.34 * damp + 0.12 * runoff);
        float block = masonry(UV, vec2(0.43, 0.18), wear);
        vec3 bricks = k == 1 ? c : vec3(0.49, 0.34, 0.28);
        c = mix(c, bricks * block, peel) * (1.04 - damp * 0.42 - 0.18 * runoff);
        float height = mix(0.014, (block - 0.9) * 0.02, peel);
        NORMAL = relief_normal(VERTEX, NORMAL, height + 0.0016 * fleck + 0.003 * coarse);
    } else if (k == 8) {
        float fibre = noise_at(UV * vec2(130.0, 2.5)) + noise_at(UV * vec2(25.0, 0.83));
        c *= 0.52 + 0.49 * fibre;
    } else if (k == 9) {
        c *= masonry(UV, vec2(0.24, 0.31), coarse);
        c = mix(c, vec3(0.74, 0.79, 0.82), smoothstep(0.22, 0.47, wear));
        rough = 0.54;
    } else if (k == 11) {
        float side = dot(world.xz, vec2(-0.6, 0.8));
        float slash = noise_at(vec2(UV.x * 5.0, world.y * 37.0 + coarse));
        float scab = noise_at(vec2(side * 7.0, world.y * 16.0 + stain));
        float split = noise_at(vec2((UV.x + side) * 22.0 + coarse, world.y * 3.2));
        float foot = 1.0 - smoothstep(0.15, 1.6, world.y + wear);
        float scar = smoothstep(0.63, 0.78, slash * 0.58 + scab * 0.42 + wear * 0.25);
        float crack = smoothstep(0.43, 0.67, split + 0.18 * coarse);
        c *= (1.0 - 0.39 * foot) * (1.0 - 0.78 * max(scar, crack * (0.18 + 0.82 * foot)));
    } else if (k == 3 || k == 4) {
        float glow = 1.48;
        if (k == 3) {
            vec2 diamond = vec2(UV.x * 4.9 + UV.y * 2.9, UV.x * 4.9 - UV.y * 2.9);
            vec2 edge = abs(fract(diamond) - 0.5);
            float aa = max(0.01, length(fwidth(diamond)) * 0.42);
            float lead = smoothstep(0.46 - aa, 0.46 + aa, max(edge.x, edge.y));
            float pane = textureLod(grain, (floor(diamond) + 0.5) / 128.0, 0.0).r;
            glow = 0.43 + 0.15 * stain + (0.26 * pane - 0.35 * lead) * (1.0 - smoothstep(0.12, 0.5, aa));
        }
        EMISSION = c * glow;
        c *= 0.15;
        rough = 0.19;
    } else if (k == 2) {
        METALLIC = 0.42;
        rough = 0.41;
    }
    ALBEDO = c * (1.0 + wear * 0.34 + fleck * 0.26);
    ROUGHNESS = rough;
}
"""

class Splinter extends Node3D:
	var velocity: Vector3

var door := StaticBody3D.new()
var _panel := CollisionShape3D.new()
var _leaves: Array[Node3D] = []
var _splinters: Array[Splinter] = []
var _opening := -1.0
var _body := StaticBody3D.new()
var _footprint := Image.create_empty(512, 512, false, Image.FORMAT_L8)
var _rng := RandomNumberGenerator.new()
var _grove := SurfaceTool.new()
var _vertex_count := 0

func _ready() -> void:
	_rng.seed = 1483
	_grove.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_child(_body)
	at(self)
	_block(Vector3(0, -0.2, 0), Vector3(80, 0.4, 80), 0x867b73, ROAD)
	_enclosure()
	_church()
	for i in PERCHES.size():
		_watch_house(i)
	_house(Vector3(-3.8, 0, 22), PI / 2, 7.8, 9.4, 6.3, 8)
	_house(Vector3(-23.6, 0, 6), PI / 2, 9, 7, 3.7, 9)
	_house(Vector3(23.3, 0, -6), -PI / 2, 8, 7, 5.9, 10)
	_house(Vector3(22.8, 0, 22), -PI / 2, 9, 8, 3.6, 11)
	_market()
	_churchyard()
	_ruins()
	for foot: Vector3 in [Vector3(-3.9, 0, 16.8), Vector3(4.5, 0, 11), Vector3(-5, 0, -11), Vector3(15, 0, -12), Vector3(-15, 0, 18), Vector3(16, 0, 24)]:
		_birch(foot, true)
	at(self)
	put(Vector3.ZERO, Vector3.ONE, 0xffffff, BIRCH, _meshes.size())
	_meshes.append(_grove.commit())
	_grove = null
	finish()
	_groups.clear()
	_batch.clear()
	_footprint.generate_mipmaps()
	for child in get_children():
		if child is MultiMeshInstance3D:
			var skin: ShaderMaterial = child.material_override
			skin.shader.code = WINTER
			skin.set_shader_parameter("footprint", ImageTexture.create_from_image(_footprint))
			break
	_footprint = null

func _solid(pos: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (_frame.basis * size).abs()
	collider.position = _frame * pos
	collider.shape = box
	_body.add_child(collider)
	if pos.y - size.y * 0.5 < 0.05 and pos.y + size.y * 0.5 > 0.05:
		var span := Vector2(box.size.x, box.size.z) * 8
		var center := Vector2(collider.position.x, collider.position.z) * 8 + Vector2(256, 256)
		_footprint.fill_rect(Rect2i(Vector2i((center - span * 0.5).floor()), Vector2i(span.ceil())), Color.WHITE)

func _block(pos: Vector3, size: Vector3, tint: int, surface := STONE) -> void:
	_solid(pos, size)
	put(pos, size, tint, surface)

func _enclosure() -> void:
	for side: int in [-1, 1]:
		at(self, Vector3(side * 29.4, 0, 0), -side * PI / 2)
		_rampart(61)
		if side < 0:
			for wing: int in [-1, 1]:
				at(self, Vector3(wing * 17.75, 0, -30.4))
				_rampart(23.5, 6)
		else:
			at(self, Vector3(0, 0, 30.4), PI)
			_rampart(59)
		for i in 9:
			_birch(Vector3(side * _rng.randf_range(31, 35), 0, -27 + i * 7), false)
			var foot := Vector3(-27 + i * 7, 0, side * _rng.randf_range(32, 36))
			if side < 0 and absf(foot.x) < 10:
				foot.z -= 12
			_birch(foot, false)
	at(self, Vector3(0, 0, 30), PI)
	_block(Vector3(0, 2.3, -0.5), Vector3(6, 4.6, 1), MARL, BRICK)
	_portal()

func _rampart(length: float, posts := 12) -> void:
	_block(Vector3(0, 1.42, 0), Vector3(length, 2.84, 0.8), 0x695a55, BRICK)
	put(Vector3(0, 2.8, 0), Vector3(length, 0.18, 0.97), MARL)
	for i in posts:
		var x := length * ((i + 0.5) / posts - 0.5)
		var h := _rng.randf_range(3.0, 3.8)
		put(Vector3(x, h / 2, 0), Vector3(0.64, h, 1.08), 0x665c5b)
		put(Vector3(x, h, 0), Vector3(0.81, 0.16, 1.17), RIME)
		put(Vector3(x + 1, 2.91, 0), Vector3(_rng.randf_range(1, 3), 0.06, 0.91), RIME)

func _watch_house(index: int) -> void:
	var perch: Vector3 = PERCHES[index][0]
	var landing: Vector3 = PERCHES[index][1]
	var outward := Vector3(signf(landing.x - perch.x), 0, 0)
	var front := Vector3(perch.x, 0, perch.z) - outward * 1.6
	var yaw := outward.x * PI / 2
	var width := 6.4 if perch.z < -17 else 7.6
	_house(front, yaw, width, 7.8, perch.y + 2.3, index)
	at(self, front, yaw)
	var h := perch.y
	_solid(Vector3(0, h / 2, 1), Vector3(3.6, h, 2))
	put(Vector3(0, (h - 0.12) / 2, 1), Vector3(3.6, h - 0.12, 2), 0xa69783, PLASTER)
	for side: int in [-1, 1]:
		put(Vector3(side * 1.71, h / 2, 2), Vector3(0.19, h, 0.19), OAK, TIMBER)
		beam(Vector3(side * 1.7, h - 1.24, 2.05), Vector3(side * 0.79, h - 0.18, 2.05), 0.13, OAK, TIMBER)
	put(Vector3(0, h - 0.17, 1), Vector3(3.74, 0.27, 2.13), MARL)
	put(Vector3(0, h - 0.03, 1), Vector3(3.68, 0.06, 2.08), RIME)
	put(Vector3(0, 0.24, 1), Vector3(3.71, 0.48, 2.17), 0x63544e, BRICK)
	_lantern(Vector3(1.35, 2.4, 2.1), index < 3)
	at(self, front + outward * 2, yaw)
	_door()
	_litter(Vector3(-1.51, 0, 0.18))
	if index % 3 == 1:
		_wheel(Vector3(1.19, 0.48, 0.24))

func _house(front: Vector3, yaw: float, width: float, depth: float, h: float, style: int) -> void:
	var chalk: int = [0xc1ab90, 0x938b7c, 0xb38c70, 0x9d8b81, 0xc6b89f][style % 5]
	var center := front + Vector3.FORWARD.rotated(Vector3.UP, yaw) * depth * 0.5
	at(self, center, yaw)
	_block(Vector3.UP * h * 0.5, Vector3(width, h, depth), chalk, PLASTER)
	put(Vector3.UP * 0.32, Vector3(width + 0.18, 0.64, depth + 0.18), 0x5d5351, BRICK)
	for face in 4:
		var turn := yaw + face * PI / 2
		var span := width if face % 2 == 0 else depth
		var offset := depth if face % 2 == 0 else width
		at(self, center + Vector3.BACK.rotated(Vector3.UP, turn) * offset * 0.5, turn)
		_facade(span, h, face, style)
	var crosswise := style % 3 == 1
	at(self, center, yaw + (PI / 2 if crosswise else 0.0))
	_roof(depth if crosswise else width, width if crosswise else depth, h, 2.5 + (style % 4) * 0.58, style)

func _facade(width: float, h: float, face: int, style: int) -> void:
	var floors := 2 if h > 5 else 1
	var pitch := width / 3
	for i in 4:
		put(Vector3((i - 1.5) * (width - 0.1) / 3, h / 2, 0.02), Vector3(0.17, h, 0.15), OAK, TIMBER)
	for level in floors:
		var sill := h * level / floors
		var top := h * (level + 1) / floors
		put(Vector3(0, top - 0.12, 0.03), Vector3(width + 0.22, 0.23, 0.24), BARK, TIMBER)
		for bay in range(-1, 2):
			var x := bay * pitch
			if face == 0 and bay == 0 and level == 0:
				if style >= PERCHES.size():
					_door()
				continue
			if level == 0 and face == 1 and bay == 0:
				_door()
			elif (bay + face + level + style) % 4 == 0:
				for side: int in [-1, 1]:
					beam(Vector3(x + side * pitch * 0.46, sill + 0.25, 0.04), Vector3(x - side * pitch * 0.46, top - 0.22, 0.04), 0.13, OAK, TIMBER)
			else:
				_casement(Vector3(x, sill + 1.58, 0.04))
	if face == 0 and style == 8:
		_lantern(Vector3(-1.28, 2.4, 0.13), true)
		_wheel(Vector3(pitch - 0.35, 0.48, 0.32))
		_litter(Vector3(pitch + 0.14, 0, 0.31))

func _door() -> void:
	var fan := Vector3(0, 2.27, 0.09)
	put(fan, Vector3(0.75, 0.71, 0.13), CINDER, STONE, FAN)
	put(fan, Vector3(0.86, 0.8, 0.24), MARL, STONE, ARCH)
	for i in range(-2, 3):
		var ray := Vector3.UP.rotated(Vector3.BACK, i * PI / 6)
		beam(fan + Vector3.BACK * 0.09, fan + Vector3.BACK * 0.09 + ray * 0.74, 0.04, ASH, TIMBER)
	put(fan + Vector3(0, 0.76, 0.05), Vector3(0.17, 0.24, 0.19), LIME)
	put(Vector3(0, 1.16, 0.07), Vector3(1.54, 2.32, 0.18), BARK, TIMBER)
	for i in 6:
		put(Vector3((i - 2.5) * 0.2, 1.06, 0.17), Vector3(0.19, 2.12, 0.07), ASH if i % 3 else 0x614d42, TIMBER)
	for y in [0.37, 1.82]:
		put(Vector3(0, y, 0.22), Vector3(1.32, 0.1, 0.05), CINDER, COPPER)
	disc(Vector3(0.38, 1.1, 0.24), 0.16, 0.06, 0x9f7756)
	_litter(Vector3(0.83, 0, 0.21))

func _wheel(hub: Vector3) -> void:
	var tilt := Basis(Vector3.RIGHT, -0.15)
	for half in 2:
		var turn := tilt * Basis(Vector3.BACK, half * PI)
		put(hub, Vector3(0.49, 0.49, 0.068), CINDER, COPPER, ARCH, turn)
		put(hub, Vector3(0.47, 0.47, 0.081), ASH, TIMBER, ARCH, turn)
	for i in 5:
		var spoke := tilt * Vector3.UP.rotated(Vector3.BACK, 0.21 + i * PI / 5) * 0.44
		beam(hub - spoke, hub + spoke, 0.04, OAK, TIMBER)
	disc(hub, 0.17, 0.22, ASH, TIMBER)
	disc(hub + Vector3.BACK * 0.12, 0.1, 0.04, CINDER)

func _litter(foot: Vector3) -> void:
	for i in 5:
		var p := foot + Vector3(_rng.randf_range(-0.54, 0.54), 0.012, _rng.randf_range(0, 0.47))
		var turn := Basis(Vector3.UP, _rng.randf_range(-PI, PI)) * Basis(Vector3.RIGHT, _rng.randf_range(-0.34, 0.34))
		put(p, Vector3(0.15, 0.062, 0.093) * _rng.randf_range(0.35, 1.34), MARL if i % 2 else 0x684d40, STONE, BOX, turn)
	for i in 13:
		var turn := Basis(Vector3.UP, _rng.randf_range(-PI, PI)) * Basis(Vector3.BACK, _rng.randf_range(-1.21, 1.21))
		var p := foot + Vector3(_rng.randf_range(-0.19, 0.19), -0.01, _rng.randf_range(0, 0.16))
		put(p, Vector3(0.018, _rng.randf_range(0.12, 0.39), 0.012), 0x837050 if i % 3 else 0x504736, STONE, GABLE, turn)

func _casement(p: Vector3) -> void:
	var fate := _rng.randi_range(0, 9)
	put(p, Vector3(1.12, 1.46, 0.11), BARK, TIMBER)
	put(p + Vector3.BACK * 0.06, Vector3(0.87, 1.23, 0.05), 0xff9a47 if fate < 2 else 0x24303a, GLASS)
	put(p + Vector3.BACK * 0.1, Vector3(0.06, 1.24, 0.06), OAK, TIMBER)
	put(p + Vector3(0, 0.17, 0.11), Vector3(0.94, 0.07, 0.06), OAK, TIMBER)
	put(p + Vector3(0, -0.73, 0.04), Vector3(1.28, 0.11, 0.26), MARL)
	put(p + Vector3(0, 0.75, 0.06), Vector3(1.29, 0.11, 0.28), ASH, TIMBER, BOX, Basis(Vector3.RIGHT, 0.16))
	if fate > 6:
		for i in 2:
			put(p + Vector3(0, i * 0.43 - 0.26, 0.15 + i * 0.03), Vector3(1.38, 0.21, 0.055), ASH, TIMBER, BOX, Basis(Vector3.BACK, _rng.randf_range(-0.4, 0.35)))
	elif fate < 4:
		var shutter := p + Vector3(0.78, 0, 0.03)
		put(shutter, Vector3(0.41, 1.3, 0.1), 0x56574c, TIMBER)
		for y in [-0.46, 0.46]:
			put(shutter + Vector3(0, y, 0.07), Vector3(0.46, 0.085, 0.05), OAK, TIMBER)

func _roof(width: float, depth: float, h: float, rise: float, style: int) -> void:
	var run := width * 0.5 + 0.42
	var slope := rise * 2 / width
	var ridge := h + rise
	var tile: int = [0x423e47, 0x65443e, 0x434d52][style % 3]
	put(Vector3.UP * h, Vector3(width / 2, rise, depth), 0x897765, PLASTER, GABLE)
	for step in 6:
		var section := (step + 0.5) / 6
		_solid(Vector3.UP * (h + rise * section), Vector3(width * (1 - section), rise / 6, depth))
	for side: int in [-1, 1]:
		var turn := Basis(Vector3.BACK, -side * atan(slope))
		var length := run * sqrt(1 + slope * slope)
		var mid := Vector3(side * run / 2, ridge - run * slope / 2, 0)
		put(mid, Vector3(length, 0.19, depth + 0.76), tile, SLATE, BOX, turn)
		put(Vector3(side * run, ridge - run * slope, 0), Vector3(0.15, 0.28, depth + 0.83), OAK, TIMBER)
		for i in 8:
			var p := Vector3(side * (run - 0.24), h - slope * 0.18 - 0.16, (i - 3.5) * depth / 8)
			put(p, Vector3(0.71, 0.17, 0.15), ASH, TIMBER, BOX, turn)
		for end: int in [-1, 1]:
			put(mid + Vector3.BACK * end * (depth / 2 + 0.38), Vector3(length + 0.29, 0.26, 0.14), ASH, TIMBER, BOX, turn)
		var verge := Vector3(0, h, side * (depth / 2 + 0.04))
		put(verge + Vector3.UP * rise / 2, Vector3(0.17, rise, 0.14), OAK, TIMBER)
		for x in [-1, 1]:
			beam(verge + Vector3(x * width * 0.31, 0, 0), verge + Vector3.UP * rise * 0.57, 0.14, OAK, TIMBER)
	put(Vector3.UP * (ridge + 0.03), Vector3(0.32, 0.23, depth + 0.94), tile)
	if style < 0:
		return
	var flue := Vector3(width * 0.21, ridge, -depth * 0.23)
	_block(flue, Vector3(0.67, rise + 0.48, 0.83), 0x795248, BRICK)
	put(flue + Vector3.UP * (rise / 2 + 0.2), Vector3(0.88, 0.24, 1.04), 0x4c4140)
	for side: int in [-1, 1]:
		var pot := flue + Vector3(0, rise / 2 + 0.51, side * 0.21)
		put(pot, Vector3(0.31, 0.4, 0.31), 0x724b3b, STONE, DRUM)
		put(pot + Vector3.UP * 0.19, Vector3(0.38, 0.1, 0.38), BARK, STONE, DRUM)

func _lantern(p: Vector3, lit: bool) -> void:
	var cage := p + Vector3.BACK * 0.42
	beam(p + Vector3.UP * 0.48, cage + Vector3.UP * 0.48, 0.06, CINDER)
	beam(p, cage + Vector3.UP * 0.48, 0.05, CINDER)
	put(cage, Vector3(0.25, 0.46, 0.25), FLAME, GLOW)
	for y in [-0.24, 0.24]:
		put(cage + Vector3.UP * y, Vector3(0.36, 0.065, 0.36), CINDER, COPPER)
	for side: int in [-1, 1]:
		put(cage + Vector3(side * 0.119, 0, 0.12), Vector3(0.031, 0.49, 0.031), CINDER, COPPER)
	put(cage + Vector3.UP * 0.36, Vector3(0.48, 0.23, 0.48), CINDER, COPPER, SPIRE)
	if lit:
		var light := OmniLight3D.new()
		light.position = _frame * (cage + Vector3.BACK * 0.19)
		light.light_color = Color("ff9649")
		light.light_energy = 2.3
		light.omni_range = 5.9
		add_child(light)

func _rose(rose: Vector3) -> void:
	disc(rose, 3.86, 0.32, MARL, STONE)
	disc(rose + Vector3.BACK * 0.18, 3.47, 0.13, CINDER)
	disc(rose + Vector3.BACK * 0.25, 3.08, 0.09, 0xb63028, GLASS)
	for i in 12:
		var turn := Basis(Vector3.BACK, i * PI / 6)
		disc(rose + turn * Vector3(0, 1.08, 0.31), 0.5, 0.05, 0xe48a49, GLOW)
		put(rose + turn * Vector3(0, 0.96, 0.35), Vector3(0.081, 1.49, 0.08), CINDER, COPPER, BOX, turn)
		put(rose + turn * Vector3(0, 1.83, 0.18), Vector3(0.23, 0.38, 0.17), LIME, STONE, BOX, turn)
	disc(rose + Vector3.BACK * 0.39, 1.16, 0.13, CINDER)
	disc(rose + Vector3.BACK * 0.48, 0.91, 0.08, 0xffb862, GLOW)

func _lancet(pane: Vector3, glass: int) -> void:
	put(pane, Vector3(1.09, 4.81, 0.21), CINDER)
	put(pane + Vector3.BACK * 0.12, Vector3(0.77, 4.42, 0.11), glass, GLASS)
	put(pane + Vector3.UP * 2.4, Vector3(0.55, 1.23, 0.21), CINDER, STONE, GABLE)
	put(pane + Vector3(0, 2.19, 0.12), Vector3(0.39, 1.06, 0.11), glass, GLASS, GABLE)
	put(pane + Vector3(0, 0.31, 0.2), Vector3(0.06, 5.3, 0.08), CINDER)
	for y in [-1.22, 0, 1.2, 2.3]:
		put(pane + Vector3(0, y, 0.21), Vector3(0.88, 0.09, 0.08), CINDER)

func _church() -> void:
	at(self, PORTAL + Vector3.FORWARD * 5.5)
	_roof(12, 11, 8.8, 5.2, -3)
	at(self, PORTAL)
	_block(Vector3(0, 4.4, -10.75), Vector3(12, 8.8, 0.5), 0x55474a, BRICK)
	_block(Vector3(0, 6, -0.2), Vector3(DOOR_SIZE.x, 5.6, 0.4), 0x9d8b7b, PLASTER)
	_rose(Vector3(0, 6.56, 0.14))
	for side: int in [-1, 1]:
		_block(Vector3(side * 5.75, 4.4, -5.45), Vector3(0.5, 8.8, 10.1), 0x625455, BRICK)
		_block(Vector3(side * 3.9, 4.4, -0.2), Vector3(4.2, 8.8, 0.4), 0x9d8b7b, PLASTER)
		for x in [2.41, 5.77]:
			var foot := Vector3(side * x, 0, 0.19)
			_block(foot + Vector3.UP * 4.5, Vector3(0.62, 9, 0.75), MARL, BRICK)
			for y in [0.45, 4.65, 8.96]:
				put(foot + Vector3.UP * y, Vector3(0.81, 0.28, 0.95), LIME)
			put(foot + Vector3.UP * 10, Vector3(1.13, 2, 1.13), CINDER, COPPER, SPIRE)
		for x in [3.48, 4.69]:
			_lancet(Vector3(side * x, 4.04, 0.12), 0xb25b36)
		_lantern(Vector3(side * 2.4, 2.55, 0.58), true)
	_nave()
	_church_door()
	for side: int in [-1, 1]:
		at(self, PORTAL + Vector3(side * 1.98, 0, -1.32))
		_belfry(14.1 if side > 0 else 13.3, 6.1 if side > 0 else 3.8)

func _nave() -> void:
	put(Vector3(0, 0, -5.25), Vector3(11, 0.012, 10.5), 0x706673, PAVING)
	put(Vector3(0, 0.009, -5.25), Vector3(3.1, 0.009, 10.5), 0x681e2c)
	for side: int in [-1, 1]:
		for x in [1.32, 1.46]:
			put(Vector3(side * x, 0.014, -5.25), Vector3(0.045, 0.006, 10.5), 0xb78a58)
	var seal := Vector3(0, 0.02, -6.35)
	put(seal, Vector3(4.36, 0.012, 4.36), 0xb78a58, COPPER, DRUM)
	put(seal + Vector3.UP * 0.006, Vector3(4.19, 0.012, 4.19), 0x401c29, STONE, DRUM)
	for i in 12:
		var turn := Basis(Vector3.UP, i * PI / 6)
		put(seal + turn * Vector3(0, 0.016, 0.48), Vector3(0.22, 1.45, 0.008), 0xb78a58, COPPER, GABLE, turn * Basis(Vector3.RIGHT, PI / 2))
	for z in [-3.75, -7.15]:
		put(Vector3(0, 4.6, z), Vector3(5.28, 4.18, 0.42), MARL, STONE, ARCH)
		put(Vector3(0, 4.6, z), Vector3(4.68, 3.68, 0.34), OAK, TIMBER, ARCH)
		for side: int in [-1, 1]:
			var foot := Vector3(side * 4.85, 0, z)
			column(foot, 4.6, 0.63)
			_solid(foot + Vector3.UP * 2.3, Vector3(0.9, 4.6, 0.9))
	for side: int in [-1, 1]:
		at(self, PORTAL + Vector3(side * 5.49, 0, -5.45), -side * PI / 2)
		put(Vector3(0, 0.71, 0), Vector3(10.1, 1.42, 0.18), BARK, TIMBER)
		put(Vector3(0, 1.41, 0), Vector3(10.1, 0.13, 0.36), ASH, TIMBER)
		for z in [-3.4, 0, 3.4]:
			for offset in [-0.62, 0.62]:
				_lancet(Vector3(z + offset, 4.04, 0.08), 0x608bb0 if z else 0xb64c35)
	at(self, PORTAL + Vector3.FORWARD * 10.5)
	_rose(Vector3(0, 4.83, 0.14))
	put(Vector3(0, 1.44, 0.08), Vector3(0.18, 2.88, 0.14), GOLD, COPPER)
	put(Vector3(0, 2.04, 0.08), Vector3(1.67, 0.17, 0.14), GOLD, COPPER)
	for side: int in [-1, 1]:
		_lancet(Vector3(side * 3.72, 4.04, 0.12), 0x668ebd)
		var altar := Vector3(side * 3.72, 0.51, 0.52)
		_block(altar, Vector3(2.16, 1.02, 1.04), BARK, TIMBER)
		put(altar + Vector3.UP * 0.53, Vector3(2.32, 0.12, 1.15), MARL)
		for i in 13:
			var h := 0.19 + (i * 7 % 11) * 0.041
			var wax := altar + Vector3((i - 6) * 0.16, 0.59 + h / 2, (i % 3 - 1) * 0.23)
			put(wax, Vector3(0.085, h, 0.085), CREAM, STONE, DRUM)
			put(wax + Vector3.UP * (h / 2 + 0.07), Vector3(0.073, 0.16, 0.073), FLAME, GLOW, SPIRE)
		var light := OmniLight3D.new()
		light.position = _frame * (altar + Vector3(0, 1.34, 0.47))
		light.light_color = Color("ff8646")
		light.light_energy = 3.6
		light.omni_range = 6.2
		add_child(light)

func _church_door() -> void:
	at(self, PORTAL)
	var spring := Vector3(0, DOOR_SIZE.y, 0.1)
	put(spring, Vector3(2.15, 1.3, 0.38), MARL, STONE, ARCH)
	put(spring, Vector3(1.86, 1.14, 0.24), 0x9b442c, GLASS, FAN)
	for i in range(-3, 4):
		var ray := Vector3(1.83 * sin(i * PI / 8), 1.1 * cos(i * PI / 8), 0)
		beam(spring + Vector3.BACK * 0.16, spring + ray + Vector3.BACK * 0.16, 0.07, CINDER)
	put(spring, Vector3(4.18, 0.15, 0.45), MARL)
	for side: int in [-1, 1]:
		at(self, PORTAL)
		put(Vector3(side * 1.96, 1.6, 0.06), Vector3(0.32, 3.2, 0.54), MARL)
		var leaf := Node3D.new()
		leaf.position = PORTAL + Vector3(side * 1.8, 0, -0.4)
		add_child(leaf)
		_leaves.append(leaf)
		at(leaf)
		var center := Vector3(-side * 0.9, 1.6, 0.4)
		put(center, Vector3(1.8, 3.2, 0.15), BARK, TIMBER)
		for i in 6:
			put(center + Vector3.RIGHT * (i - 2.5) * 0.3, Vector3(0.284, 3.18, 0.2), OAK if i % 2 else 0x694331, TIMBER)
		for y in [-1.11, 1.11]:
			var strap := center + Vector3(0, y, 0.13)
			put(strap, Vector3(1.72, 0.16, 0.07), CINDER, COPPER)
			for x in [-0.74, -0.31, 0.31, 0.74]:
				disc(strap + Vector3(x, 0, 0.04), 0.073, 0.035, 0xb79056)
		var boss := center + Vector3(-side * 0.61, 0.33, 0.13)
		disc(boss, 0.32, 0.08, 0xb98950)
		disc(boss + Vector3.BACK * 0.05, 0.17, 0.08, CINDER)
		put(center + Vector3(side * 0.22, -0.23, 0.2), Vector3(0.11, 0.48, 0.26), CINDER, COPPER)
	var box := BoxShape3D.new()
	box.size = DOOR_SIZE
	_panel.shape = box
	door.position = PORTAL + Vector3.UP * DOOR_SIZE.y * 0.5
	door.add_child(_panel)
	add_child(door)
	_crossbar()

func _crossbar() -> void:
	var wedge := _meshes.size()
	_meshes.append(_extrude(PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5)])))
	for row in 2:
		for col in 4:
			for half in 2:
				var chip := Splinter.new()
				chip.position = PORTAL + Vector3((col - 1.5) * 0.68, 1.31 + row * 0.12, 0.22)
				add_child(chip)
				_splinters.append(chip)
				at(chip)
				put(Vector3.ZERO, Vector3(0.67, 0.116, 0.1), 0xb57947 if half else 0x97633c, TIMBER, wedge, Basis(Vector3.BACK, PI * half))

func breach() -> AABB:
	_panel.disabled = true
	_opening = 0.0
	for chip in _splinters:
		chip.velocity = Vector3(chip.position.x * 2.2 + _rng.randf_range(-2, 2), _rng.randf_range(0.7, 4.1), _rng.randf_range(-5.4, -1.6))
	return _panel.global_transform * AABB(-DOOR_SIZE * 0.5, DOOR_SIZE)

func tick(delta: float) -> void:
	if _opening < 0:
		return
	_opening += delta
	var t := minf(1.0, _opening / 0.28)
	var angle := 2.96 * t * (2.0 - t)
	_leaves[0].rotation.y = angle
	_leaves[1].rotation.y = -angle
	for i in range(_splinters.size() - 1, -1, -1):
		var chip := _splinters[i]
		chip.velocity.y -= delta * 16
		chip.position += chip.velocity * delta
		chip.rotation.x += chip.velocity.z * delta * 3
		chip.rotation.y += chip.velocity.x * delta * 2
		if chip.position.y < 0.07:
			chip.position.y = 0.07
			chip.velocity *= Vector3(0.48, -0.21, 0.48)
			if chip.velocity.y < 0.8:
				_splinters.remove_at(i)
	if _splinters.is_empty():
		_opening = -1.0

func _portal() -> void:
	var spring := Vector3(0, 2.31, 0.15)
	put(spring, Vector3(2.17, 2.17, 0.47), MARL, STONE, ARCH)
	put(spring, Vector3(1.87, 1.87, 0.33), CINDER, STONE, FAN)
	for side: int in [-1, 1]:
		put(Vector3(side * 2, 1.16, 0.15), Vector3(0.36, 2.32, 0.47), MARL)
		for i in 6:
			var x := 0.15 + i * 0.3
			var h := 2.31 + sqrt(3.35 - x * x)
			put(Vector3(side * x, h / 2, 0.32), Vector3(0.286, h, 0.1), OAK if i % 2 else 0x523c31, TIMBER)
		for y in [0.47, 2.2]:
			put(Vector3(side * 0.94, y, 0.4), Vector3(1.71, 0.16, 0.08), CINDER, COPPER)
		disc(Vector3(side * 0.28, 1.41, 0.42), 0.24, 0.11, 0x9a6f42)
	put(Vector3(0, 3.14, 0.46), Vector3(0.1, 1.23, 0.09), 0xb98950, COPPER)
	put(Vector3(0, 3.39, 0.46), Vector3(0.72, 0.1, 0.09), 0xb98950, COPPER)

func _belfry(base: float, needle: float) -> void:
	_block(Vector3.UP * (base + 8.6) / 2, Vector3(3.29, base - 8.6, 3.4), 0xbda993, PLASTER)
	for y in [8.78, base - 0.2, base + 3.1]:
		put(Vector3.UP * y, Vector3(3.72, 0.39, 3.84), BARK, TIMBER)
		put(Vector3.UP * (y + 0.2), Vector3(3.83, 0.08, 3.92), RIME)
	for side: int in [-1, 1]:
		beam(Vector3(side * 1.49, 8.9, 1.76), Vector3(-side * 1.49, base - 0.34, 1.76), 0.23, OAK, TIMBER)
		for end: int in [-1, 1]:
			put(Vector3(side * 1.48, (base + 12) / 2, end * 1.67), Vector3(0.33, base - 5.6, 0.32), OAK, TIMBER)
			beam(Vector3(side * 1.45, base + 1.72, end * 1.65), Vector3(side * 0.46, base + 3, end * 1.65), 0.18, OAK, TIMBER)
	var bell := Vector3.UP * (base + 1.81)
	put(bell + Vector3.UP * 0.95, Vector3(0.21, 1.1, 0.21), BARK, TIMBER)
	put(bell, Vector3(1.36, 1.55, 1.36), 0x886141, COPPER, BALL)
	put(bell + Vector3.DOWN * 0.51, Vector3(2.14, 1.62, 2.14), 0x805939, COPPER, SPIRE)
	put(bell + Vector3.DOWN * 1.26, Vector3(2.17, 0.15, 2.17), 0xc28b47, COPPER, DRUM)
	put(bell + Vector3.DOWN * 1.42, Vector3.ONE * 0.36, CINDER, COPPER, BALL)
	var cap := Vector3.UP * (base + 3.26)
	put(cap + Vector3.UP * 1.04, Vector3(5.43, 2.18, 5.43), 0x354347, COPPER, SPIRE)
	put(cap + Vector3.UP * (1.1 + needle / 2), Vector3(3.16, needle, 3.16), CINDER, COPPER, SPIRE)
	var tip := cap + Vector3.UP * (1.1 + needle)
	put(tip, Vector3.ONE * 0.51, 0xba864e, COPPER, BALL)
	put(tip + Vector3.UP * 0.74, Vector3(0.099, 1.71, 0.099), CINDER, COPPER)
	put(tip + Vector3.UP, Vector3(1.01, 0.12, 0.12), CINDER, COPPER)

func _churchyard() -> void:
	at(self, Vector3(10, 0, -18.7))
	_breach(8)
	for row in 2:
		for col in 3:
			var foot := Vector3(5.8 + col * 4.33 + row * 0.61, 0, -21.6 - row * 4.61)
			at(self, foot)
			_block(Vector3.UP * 0.29, Vector3(1.24, 0.58, 2.46), 0x594f4d, BRICK)
			put(Vector3.UP * 0.59, Vector3(1.37, 0.16, 2.57), MARL)
			put(Vector3(0.11, 0.68, 0.15), Vector3(1.04, 0.06, 1.89), RIME)
			var head := Vector3(0, 1.21, -1)
			_block(head, Vector3(1.01, 1.27, 0.4), MARL)
			put(head + Vector3.UP * 0.62, Vector3(0.51, 0.46, 0.41), MARL, STONE, FAN)
			put(head + Vector3(0, 0.44, 0.21), Vector3(0.08, 0.81, 0.06), CINDER)
			put(head + Vector3(0, 0.62, 0.21), Vector3(0.52, 0.08, 0.06), CINDER)
			if (col + row) % 2 == 0:
				put(head + Vector3.UP * 1.42, Vector3(0.18, 1.51, 0.18), OAK, TIMBER)
				put(head + Vector3.UP * 1.72, Vector3(1.03, 0.16, 0.17), OAK, TIMBER)
	_birch(Vector3(16, 0, -25), true)

func _market() -> void:
	_stall(Vector3(7, 0, 6), -PI / 2, 0x88473f)
	_stall(Vector3(13.7, 0, 10), PI, 0x626a61)
	_stall(Vector3(-14.3, 0, -12.58), 0, 0x6a4e41)
	at(self, Vector3(12.7, 0, 0.35))
	_breach(5.5)

func _stall(center: Vector3, yaw: float, cloth: int) -> void:
	at(self, center, yaw)
	_block(Vector3.UP * 0.46, Vector3(3.7, 0.92, 1.7), OAK, TIMBER)
	_block(Vector3(0, 1.83, -0.75), Vector3(3.7, 1.82, 0.2), 0x684d3d, TIMBER)
	put(Vector3.UP * 0.87, Vector3(3.93, 0.1, 1.91), ASH, TIMBER)
	_solid(Vector3(0, 2.94, 0.18), Vector3(4.14, 0.2, 2.65))
	for side: int in [-1, 1]:
		_block(Vector3(side * 1.78, 1.45, 0.71), Vector3(0.14, 2.9, 0.14), OAK, TIMBER)
		beam(Vector3(side * 1.78, 2.08, 0.71), Vector3(side * 1.78, 3.16, -0.72), 0.11, ASH, TIMBER)
		beam(Vector3(side * 1.76, 0.11, 0.86), Vector3(0, 0.84, 0.86), 0.14, ASH, TIMBER)
	for i in 9:
		var x := (i - 4) * 0.46
		var tint := cloth if i % 2 else 0xb7a388
		put(Vector3(x, 2.95, 0.18), Vector3(0.46, 0.08, 2.65), tint, STONE, BOX, Basis(Vector3.RIGHT, 0.23))
		put(Vector3(x, 2.53, 1.46), Vector3(0.45, _rng.randf_range(0.17, 0.53), 0.05), tint)
	for i in 4:
		var box := Vector3(-1.32 + i * 0.83, 1.01, 0.07)
		for y in [0, 0.19]:
			put(box + Vector3.UP * y, Vector3(0.77, 0.15, 0.66), ASH, TIMBER)
		for x in [-0.31, 0.31]:
			put(box + Vector3(x, 0.07, 0.34), Vector3(0.075, 0.46, 0.06), OAK, TIMBER)

func _breach(length: float) -> void:
	_solid(Vector3.UP * 0.425, Vector3(length, 0.85, 0.4))
	put(Vector3.UP * 0.34, Vector3(length, 0.68, 0.4), 0x785951, BRICK)
	var count := ceili(length / 0.69)
	var pitch := length / count
	for i in count:
		var x := (i + 0.5) * pitch - length / 2
		var cap := 0.76 if i % 3 else 0.67
		put(Vector3(x, cap, 0), Vector3(pitch - 0.024, 0.18, 0.45), MARL if i % 3 else 0x554847)
		for side: int in [-1, 1]:
			put(Vector3(x, _rng.randf_range(0.08, 0.6), side * 0.2), Vector3(pitch * 0.76, 0.14, 0.068), 0x584b47, BRICK)

func _ruins() -> void:
	at(self, Vector3(0, 0, -2))
	_breach(6)
	at(self, Vector3(-13.7, 0, -6), PI / 2)
	_block(Vector3.UP * 2.51, Vector3(7, 5.02, 0.62), 0x867c6f, PLASTER)
	for side: int in [-1, 1]:
		var spring := Vector3(side * 1.65, 2.85, 0.33)
		put(spring, Vector3(1.24, 1.34, 0.19), MARL, STONE, ARCH)
		put(spring, Vector3(1.04, 1.16, 0.09), BARK, STONE, FAN)
		put(spring + Vector3.DOWN * 1.43, Vector3(2.08, 2.86, 0.09), OAK, TIMBER)
		beam(spring + Vector3(-1.13, -2.02, 0.09), spring + Vector3(1.15, -0.67, 0.09), 0.21, ASH, TIMBER)
	at(self, Vector3(-13.7, 0, -9.5))
	for i in 5:
		var h := 5.5 - i * 1.06
		_block(Vector3(0.76 + i * 1.52, h / 2, 0), Vector3(1.52, h, 0.6), 0x775f56, BRICK)
		beam(Vector3(1.12 + i * 1.52, h - 0.32, 0), Vector3(1.17 + i * 1.52, h + 0.38, 0.94), 0.19, OAK, TIMBER)
	at(self, Vector3(-10.2, 0, -2.5))
	_breach(7)
	_birch(Vector3(-10, 0, -5.8), true)

func _birch(foot: Vector3, inside: bool) -> void:
	at(self, foot)
	var lean := Vector3.RIGHT.rotated(Vector3.UP, _rng.randf_range(0, TAU))
	if inside:
		_solid(Vector3.UP * 1.49, Vector3(0.53, 2.98, 0.53))
		_litter(lean * 0.41)
		_litter(-lean * 0.47)
		for i in 7:
			var ray := lean.rotated(Vector3.UP, i * 0.898 + _rng.randf_range(-0.24, 0.24))
			var toe := ray.rotated(Vector3.UP, _rng.randf_range(-0.42, 0.42))
			var root := PackedVector3Array([foot + Vector3.UP * 0.59, foot + ray * 0.27 + Vector3.UP * 0.15,
				foot + toe * 0.53 + Vector3.UP * 0.034, foot + toe * _rng.randf_range(0.65, 1.2) - Vector3.UP * 0.06])
			_limb(root, PackedFloat32Array([0.14, 0.156, 0.074, 0.009]), 5)
	var stem := PackedVector3Array([foot - Vector3.UP * 0.09, foot + Vector3.UP * 0.44,
		foot + Vector3.UP * 1.18 + lean * 0.061, foot + Vector3.UP * 2.07 - lean * 0.047])
	var radii := PackedFloat32Array([0.38, 0.271, 0.228, 0.212])
	var count := 9 if inside else 6
	var height := _rng.randf_range(5.2, 7.2)
	var fork := foot + Vector3.UP * _rng.randf_range(2.61, 2.99)
	for i in count:
		var t := float(i) / count
		var ray := lean.rotated(Vector3.UP, 2.4 * i + _rng.randf_range(-0.55, 0.55))
		var radius := 0.195 * (1.0 - t) + 0.018
		stem.append(fork)
		radii.append(radius)
		var reach := _rng.randf_range(2.05, 3.28) * (1.0 - 0.5 * t)
		var lift := _rng.randf_range(1.38, 3.18)
		_spray(fork, ray, reach, lift, radius * 0.57, 2 if inside else 1)
		fork += (Vector3.UP * _rng.randf_range(0.74, 1.24) + lean * 0.14 - ray * 0.36) * height / count
	stem.append(fork + Vector3.UP * 0.71)
	radii.append(0.002)
	_limb(stem, radii, 10 if inside else 5)

func _spray(start: Vector3, ray: Vector3, reach: float, lift: float, width: float, depth: int) -> void:
	var path := PackedVector3Array([start])
	var radii := PackedFloat32Array([width])
	var steps := 2 if depth == 0 else depth + 3
	var side := 1 if _rng.randf() < 0.5 else -1
	for i in range(1, steps + 1):
		ray = ray.rotated(Vector3.UP, _rng.randf_range(-0.54, 0.54))
		var advance := ray * reach * _rng.randf_range(0.6, 1.32)
		advance.y = lift + reach * _rng.randf_range(-0.54, 0.54)
		var joint := path[-1] + advance / steps
		var radius := width * (1.0 - float(i) / steps) + 0.001
		path.append(joint)
		radii.append(radius)
		if depth > 0 and i < steps:
			var twig := ray.rotated(Vector3.UP, side * _rng.randf_range(0.61, 1.34))
			var span := reach * _rng.randf_range(0.28, 0.57)
			var rise := lift * _rng.randf_range(0.21, 0.56)
			if depth == 1 and _rng.randf() < 0.37:
				rise = -span * 1.23
				span *= 0.57
			_spray(joint, twig, span, rise, maxf(0.012, radius * 0.57), depth - 1)
			side = -side
	_limb(path, radii, 3 + depth)

func _limb(path: PackedVector3Array, radii: PackedFloat32Array, sides: int) -> void:
	var side := Vector3.RIGHT if absf((path[1] - path[0]).normalized().x) < 0.85 else Vector3.BACK
	for i in path.size():
		var axis := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := side.cross(axis).normalized()
		side = axis.cross(across)
		var pale := smoothstep(0.018, 0.138, radii[i])
		_grove.set_color(Color(0.2, 0.155, 0.14).lerp(Color(0.78, 0.745, 0.67), pale))
		for j in sides:
			var angle := TAU * j / sides
			var normal := side * cos(angle) + across * sin(angle)
			_grove.set_normal(normal)
			_grove.add_vertex(path[i] + normal * radii[i] * _rng.randf_range(0.89, 1.11))
		if i > 0:
			for j in sides:
				var a := _vertex_count + j
				var b := _vertex_count + (j + 1) % sides
				_grove.add_index(a - sides)
				_grove.add_index(b - sides)
				_grove.add_index(a)
				_grove.add_index(b - sides)
				_grove.add_index(b)
				_grove.add_index(a)
		_vertex_count += sides
