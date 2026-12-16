extends "res://masonry.gd"

const House = preload("res://bloodlines.gd")
const WALLS := [Vector2(-3.8,22),Vector2(4.8,20),Vector2(-4.2,8),Vector2(4.6,-6),Vector2(-5.4,-21)]

const BROCADE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 dye : source_color;
uniform vec2 crest[%d];
uniform int count;

void vertex() {
    float x = 17.0 * UV.x + 2.0 * UV.y;
    VERTEX.z += UV.y * (0.068 * sin(x) + 0.03 * sin(2.1 * x));
    VERTEX.x += 0.11 * UV.y * UV.y;
}
void fragment() {
    float edge = 0.5 - abs(UV.x - 0.5);
    float hem = 0.755 + edge * 0.5 - UV.y;
    float fray = fract(sin(floor(UV.x * 171.0) * 81.51) * 5843.19);
    if (hem < 0.025 * fray + 0.1 * pow(fray, 17.0)) discard;
    vec2 p = (UV - vec2(0.5, 0.42)) * vec2(23.0, 37.0);
    float d = 12.0;
    for (int i = 1; i < count; i++) {
        vec2 a = p - crest[i-1];
        vec2 b = crest[i] - crest[i-1];
        d = min(d, length(a - b * clamp(dot(a,b) / dot(b,b), 0.0, 1.0)));
    }
    float seam = min(edge, hem * 1.65);
    float aa = max(fwidth(UV.x), 0.001);
    float border = 1.0 - smoothstep(0.004, 0.011 + aa, abs(seam - 0.046));
    float gold = max(border * 0.6, 1.0 - smoothstep(0.37, 0.45 + aa * 16.0, d));
    float nap = 0.92 + 0.08 * sin(UV.y * 990.0) + 0.04 * sin(UV.x * 700.0);
    float fold = 0.73 + 0.27 * cos(17.0 * UV.x + 2.0 * UV.y);
    vec3 silk = mix(vec3(0.14, 0.062, 0.075) + 0.1 * dye.rgb, dye.rgb, gold);
    ALBEDO = silk * fold * nap;
    ROUGHNESS = 0.89 - gold * 0.54;
    EMISSION = silk * gold * (0.24 + 0.38 * fold);
}
"""

func _ready() -> void:
	var cloth := QuadMesh.new()
	cloth.size = Vector2(1,1.92)
	cloth.subdivide_width = 28
	cloth.subdivide_depth = 8
	var capacity := 0
	for mark in House.MARKS:
		capacity = maxi(capacity, mark.size())
	var weave := Shader.new()
	weave.code = BROCADE % capacity
	for family in WALLS.size():
		var wall: Vector2 = WALLS[family]
		var side := signf(wall.x)
		at(self,Vector3(wall.x-side*0.8,3,wall.y))
		var silk := ShaderMaterial.new()
		silk.shader = weave
		silk.set_shader_parameter("dye", House.COLORS[family])
		silk.set_shader_parameter("crest", PackedVector2Array(House.MARKS[family]))
		silk.set_shader_parameter("count", House.MARKS[family].size())
		var flag := MeshInstance3D.new()
		flag.mesh = cloth
		flag.material_override = silk
		flag.position = _frame.origin + Vector3.DOWN * 0.96
		add_child(flag)
		beam(Vector3(side*0.8,0,0),Vector3(-side*0.67,0,0),0.065,IRON)
		beam(Vector3(side*0.8,-0.5,0),Vector3(side*0.26,0,0),0.05,IRON)
		put(Vector3(-side*0.67,0,0),Vector3.ONE*0.115,GOLD,COPPER,BALL)
	finish()
