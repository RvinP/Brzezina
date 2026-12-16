extends Node3D

enum { STONE, BRICK, COPPER, GLASS, GLOW, PAVING, INLAY }
enum { BOX, DRUM, BALL, SPIRE, ARCH, FAN, GABLE }

const CREAM = 0xffe6b7
const SAND = 0xd8ae7f
const PATINA = 0x428e83
const IRON = 0x203545
const GOLD = 0xefae4e
const RED = 0xb9593e
const LAMP = 0xffcf76

const SURFACE = """
shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying float surface_kind;

void vertex() {
    surface_kind = INSTANCE_CUSTOM.x;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 n = abs(MODEL_NORMAL_MATRIX * NORMAL);
    UV = n.y > max(n.x, n.z) ? world.xz : (n.x > n.z ? world.zy : world.xy);
}

float stripe(float d, float half_width, float aa) {
    return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

vec3 mosaic(vec2 p, float aa) {
    vec3 jade = vec3(0.13, 0.31, 0.34);
    vec3 honey = vec3(0.99, 0.72, 0.32);
    vec3 stone = vec3(0.83, 0.75, 0.64);
    float r = length(p);
    float edge = max(abs(p.x), abs(p.y) - 1.0);
    float band = abs(edge - 5.5);
    vec3 c = mix(stone, jade, smoothstep(5.15, 5.18, edge));
    c = mix(c, stone * 0.82, smoothstep(5.8, 5.83, edge));
    c = mix(c, honey, stripe(band - 0.23, 0.025, aa));
    float a = atan(p.y, p.x);
    float petals = abs(sin(a * 4.0));
    float star = r * (1.0 + 1.5 * petals) - 2.84;
    c = mix(c, jade, 1.0 - smoothstep(3.21, 3.24, r));
    c = mix(c, stone, 1.0 - smoothstep(2.93, 2.96, r));
    c = mix(c, jade, 1.0 - smoothstep(-aa, aa, star));
    c = mix(c, honey, stripe(star, 0.065, aa * 2.0));
    c = mix(c, honey, stripe(r - 3.08, 0.04, aa) + stripe(r - 0.67, 0.06, aa));
    c = mix(c, honey, stripe(r - 2.48, 0.11, aa) * smoothstep(0.95, 0.99, petals));
    return c * (1.0 - 0.37 * smoothstep(5.8, 10.1, edge));
}

void fragment() {
    int finish = int(surface_kind + 0.5);
    vec3 c = COLOR.rgb;
    float aa = max(length(fwidth(UV)) * 0.46, 0.0001);
    float speck = texture(grain, UV * 0.75).r - 0.5;
    float wash = texture(grain, UV * 0.019).r - 0.5;
    float rough = 0.72;
    if (finish == 1 || finish >= 5) {
        vec2 tile = finish == 1 ? vec2(0.39, 0.158) : vec2(0.55, 0.31);
        vec2 p = UV;
        if (finish == 6) {
            c = mosaic(world.xz + vec2(0.0, 5.0), aa);
            tile = vec2(0.68);
            p = vec2(p.x - p.y, p.x + p.y) * 0.7071;
            rough = 0.32;
        } else {
            p.x += mod(floor(p.y / tile.y), 2.0) * tile.x * 0.5;
        }
        vec2 grid = p / tile;
        vec2 d = abs(fract(grid + 0.5) - 0.5) * tile;
        float id = textureLod(grain, (floor(grid) + 0.5) / 128.0, 0.0).r;
        c *= 0.85 + id * 0.28;
        float seam = stripe(min(d.x, d.y), 0.008, aa) * (1.0 - smoothstep(0.02, 0.09, aa));
        c = mix(c, finish == 1 ? vec3(0.75, 0.53, 0.39) : c * 0.52, seam);
    } else if (finish == 2) {
        METALLIC = 0.36;
        c *= 1.0 + 0.34 * wash;
        rough = 0.36;
    } else if (finish == 3) {
        vec3 ray = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
        float sky = smoothstep(-0.15, 0.46, -ray.y + 0.14 * sin(UV.x * 5.0) + wash * 0.07);
        EMISSION = c * (0.33 + 0.57 * sky);
        c *= 0.17;
        rough = 0.17;
    } else if (finish == 4) {
        EMISSION = c * 1.35;
        c = vec3(0.0);
    }
    ALBEDO = c * (1.0 + 0.17 * wash + 0.21 * speck);
    ROUGHNESS = rough;
}
"""

var _meshes: Array[Mesh] = []
var _groups: Dictionary[Node3D, Dictionary] = {}
var _batch: Dictionary
var _frame: Transform3D

func _init() -> void:
	var drum := CylinderMesh.new()
	drum.height = 1.0
	drum.rings = 0
	drum.radial_segments = 20
	var spire := drum.duplicate() as CylinderMesh
	spire.top_radius = 0.0
	spire.radial_segments = 8
	var ball := SphereMesh.new()
	ball.radial_segments = 10
	ball.rings = 5
	var fan := PackedVector2Array()
	for i in 25:
		fan.append(Vector2.from_angle(PI * i / 24.0))
	var ring := fan.duplicate()
	for i in 25:
		ring.append(fan[24 - i] * 0.86)
	_meshes = [BoxMesh.new(), drum, ball, spire, _extrude(ring), _extrude(fan), _extrude(PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]))]

func _extrude(outline: PackedVector2Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var front := PackedVector3Array()
	for p in outline:
		front.append(Vector3(p.x, p.y, 0.5))
	var triangles := Geometry2D.triangulate_polygon(outline)
	assert(not triangles.is_empty(), "Invalid architectural profile")
	for i in triangles:
		st.add_vertex(front[i] + Vector3.FORWARD)
	triangles.reverse()
	for i in triangles:
		st.add_vertex(front[i])
	for i in front.size():
		var a := front[i - 1]
		var b := front[i]
		for p in [a + Vector3.FORWARD, a, b, b, b + Vector3.FORWARD, a + Vector3.FORWARD]:
			st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func at(host: Node3D, origin := Vector3.ZERO, yaw := 0.0) -> void:
	_frame = Transform3D(Basis(Vector3.UP, yaw), origin)
	_batch = _groups.get_or_add(host, {})

func put(pos: Vector3, size: Vector3, tint: int, finish := STONE, shape := BOX, turn := Basis.IDENTITY) -> void:
	var parts: Array = _batch.get_or_add(shape, [])
	parts.append([_frame * Transform3D(turn, pos).scaled_local(size), Color.hex((tint << 8) | 255), Color(finish, 0, 0)])

func beam(a: Vector3, b: Vector3, width: float, tint: int, finish := COPPER) -> void:
	var axis := b - a
	put((a + b) * 0.5, Vector3(width, axis.length(), width), tint, finish, BOX, Basis(Quaternion(Vector3.UP, axis.normalized())))

func disc(pos: Vector3, diameter: float, depth: float, tint: int, finish := COPPER) -> void:
	put(pos, Vector3(diameter, depth, diameter), tint, finish, DRUM, Basis(Vector3.RIGHT, PI / 2))

func window(pos: Vector3, radius: float, height: float, glass: int) -> void:
	var spring := pos + Vector3.UP * height
	var pane := pos + Vector3.UP * height * 0.5
	put(pane, Vector3(radius * 2, height, 0.09), glass, GLASS)
	put(spring, Vector3(radius, radius, 0.09), glass, GLASS, FAN)
	put(spring, Vector3(radius, radius, 0.23), CREAM, STONE, ARCH)
	for side in [-1, 1]:
		put(pane + Vector3(side * radius * 0.93, 0, 0), Vector3(radius * 0.14, height, 0.23), SAND)
		put(pane + Vector3(side * radius * 0.33, 0, 0.064), Vector3(0.06, height, 0.065), IRON)
		beam(spring + Vector3.BACK * 0.06, spring + Vector3(side * radius * 0.61, radius * 0.61, 0.06), 0.05, IRON)
	for y in [0.0, -height * 0.46]:
		put(spring + Vector3(0, y, 0.069), Vector3(radius * 1.8, 0.085, 0.08), IRON)
	put(pos, Vector3(radius * 2.23, 0.15, 0.39), CREAM)
	put(spring + Vector3.UP * radius * 0.96, Vector3(0.22, 0.33, 0.32), CREAM)

func column(pos: Vector3, height: float, width: float) -> void:
	put(pos + Vector3.UP * height * 0.5, Vector3(width, height * 0.93, width), CREAM, STONE, DRUM)
	for y in [0.11, height - 0.11]:
		put(pos + Vector3.UP * y, Vector3(width * 1.48, 0.22, width * 1.48), SAND)
		put(pos + Vector3.UP * (0.25 if y < 1 else y - 0.14), Vector3(width * 1.24, 0.1, width * 1.24), GOLD, COPPER, DRUM)

func finish() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1904
	var pixels := PackedByteArray()
	pixels.resize(128 * 128)
	for i in pixels.size():
		pixels[i] = rng.randi() & 255
	var image := Image.create_from_data(128, 128, false, Image.FORMAT_L8, pixels)
	image.generate_mipmaps()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SURFACE
	material.set_shader_parameter("grain", ImageTexture.create_from_image(image))
	for host in _groups:
		for shape in _groups[host]:
			var parts: Array = _groups[host][shape]
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.use_colors = true
			mesh.use_custom_data = true
			mesh.mesh = _meshes[shape]
			mesh.instance_count = parts.size()
			for i in parts.size():
				mesh.set_instance_transform(i, parts[i][0])
				mesh.set_instance_color(i, parts[i][1])
				mesh.set_instance_custom_data(i, parts[i][2])
			var visual := MultiMeshInstance3D.new()
			visual.multimesh = mesh
			visual.material_override = material
			host.add_child(visual)
