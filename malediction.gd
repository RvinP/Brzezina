extends Node3D

const Routes = preload("res://swarm_routes.gd")
const NAMES := [
	"Stróż Popiołu", "Żałobnica", "Kostnik", "Głodny Opat", "Cierniowa",
	"Rzeźbiarz Mgieł", "Nocny Jeleń", "Matka Ćmy", "Rozdarty Książę", "Słońcożerca"
]
const TINTS := [
	Color("ef745a"), Color("bd8afa"), Color("fff0cd"), Color("ffcf5c"), Color("55e694"),
	Color("59dfdc"), Color("ffa43c"), Color("e0bcff"), Color("ed4056"), Color("ff5537")
]
const HINTS := [
	"Wyjdź z kręgu popiołu", "Cofnij się z obu kręgów", "Zejdź z linii kości",
	"Uskocz po skosie", "Przeskocz pierścień", "Stań między smugami",
	"Szukaj luk między torami", "Omiń wirujące księżyce", "Biegnij za ramieniem wiru",
	"Między promienie i obręcz"
]
const REACH := 18.0
const FADE := 0.24
const VEIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 tint : source_color;
uniform vec2 caster;
uniform float reach;
uniform float charge;
uniform float fade;
uniform float age;
uniform bool crush;
varying vec3 p;
varying vec2 world;
void vertex() {
    p = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    VERTEX.y = 0.055 + p.y * (0.72 + charge * 0.9) + fade * 0.44;
    if (crush) {
        float lift = smoothstep(0.55, 0.9, charge) * (1.0 - smoothstep(0.9, 1.0, charge));
        VERTEX.y += p.y * (lift * 1.8 - step(1.0, charge) * 1.15);
    }
}
void fragment() {
    if (distance(world, caster) > reach) { discard; }
    float wave = cos(length(p.xz) * 7.0 - age * 15.0);
    float rib = abs(sin(6.0 * p.x + age * 2.0) * sin(6.0 * p.z - age * 3.0));
    float hot = step(1.0, charge);
    float fire = 1.0 - smoothstep(0.0, 0.14 + rib * rib * 0.82, p.y);
    float rim = 1.0 - smoothstep(0.018, 0.065, p.y);
    float glint = max(rim, fire * rib) + hot * 0.42;
    float alpha = fire * 0.58 + rim * 0.38;
    if (p.y == 0.0) {
        glint = smoothstep(0.76, 1.0, wave) * 0.65 + hot * (crush ? 0.85 : 0.35);
        alpha = 0.2 + charge * 0.16 + glint * 0.38;
    }
    ALBEDO = mix(tint, vec3(1.0, 0.85, 0.6), glint * 0.58);
    if (UV.x > 0.5) {
        ALBEDO = vec3(0.44, 0.85, 1.0);
        alpha = 0.16 + wave * 0.04;
    }
    ALPHA = alpha * (1.0 - fade);
}
"""

var _routes: Routes
var _seal := MeshInstance3D.new()
var _glyph := ImmediateMesh.new()
var _glow := ShaderMaterial.new()
var _areas: Array[PackedVector2Array] = []
var _pattern := -1
var _origin: Vector3
var _bearing := 0.0
var _age := 0.0
var _spent := false

static func tooltip(id: int) -> String:
	return HINTS[id]

func setup(routes: Routes) -> void:
	_routes = routes
	_glow.shader = Shader.new()
	_glow.shader.code = VEIL
	_glow.set_shader_parameter("reach", REACH)
	_seal.mesh = _glyph
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal.extra_cull_margin = 2.5
	add_child(_seal)
	cancel()

func preview(at: Vector3) -> void:
	_cast(0, at, at)
	_seal.position = at

func cancel() -> void:
	hide()
	_age = 0.0
	_spent = false

func _clear(source: Vector3, target: Vector3) -> bool:
	return source.distance_squared_to(target) <= REACH * REACH and _routes.clear(source + Vector3.UP, target + Vector3.UP)

func advance(delta: float, id: int, source: Vector3, target: Vector3) -> int:
	if delta <= 0.0:
		return 0
	if _age == 0.0:
		if not _clear(source, target):
			return 0
		_cast(id, source, target)
	var windup := 1.18 - 0.045 * id
	var duration := 0.4 if id == 3 or id == 7 or id == 8 else 0.0
	var previous := _age
	_age += delta
	var strike := _age - windup
	var harm := 0
	if visible:
		_animate(id, minf(_age / windup, 1.0), strike, clampf((strike - duration) / FADE, 0.0, 1.0))
		if strike >= 0.0 and previous < windup + duration and not _spent:
			if _inside(target) and _clear(source, target) and (_origin == source or _clear(_origin, target)):
				_spent = true
				harm = 7 + id
		if strike >= duration + FADE:
			hide()
	if _age >= 2.58 - 0.12 * id:
		cancel()
	return harm

func _inside(target: Vector3) -> bool:
	if _pattern == 4 and target.y > 0.48:
		return false
	var local := _seal.to_local(target)
	var point := Vector2(local.x, local.z)
	for area in _areas:
		if Geometry2D.is_point_in_polygon(point, area):
			return true
	return false

func _cast(id: int, source: Vector3, target: Vector3) -> void:
	_origin = source
	var offset := Vector2(target.x - source.x, target.z - source.z)
	_bearing = -offset.angle()
	_seal.position = Vector3(target.x, 0, target.z)
	if id == 2 or id == 5:
		_seal.position = Vector3(source.x, 0, source.z)
	var radius := maxf(2.5, offset.length())
	if id == 4:
		_seal.position -= Vector3.RIGHT.rotated(Vector3.UP, _bearing) * radius
	if _pattern != id or id == 4:
		_pattern = id
		_inscribe(id, radius)
	_glow.set_shader_parameter("tint", TINTS[id])
	_glow.set_shader_parameter("crush", id == 2 or id == 3)
	_glow.set_shader_parameter("caster", Vector2(source.x, source.z))
	show()

func _animate(id: int, charge: float, strike: float, fade: float) -> void:
	var zoom := 1.0
	var turn := _bearing
	match id:
		3: zoom = 0.15 + charge * 0.45 + clampf(strike, 0.0, 0.4)
		4: zoom = 0.24 + charge * 0.76
		7: turn -= strike * 1.6
		8: turn += strike * 2.2
	_seal.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(zoom, 1, zoom)), _seal.position)
	_glow.set_shader_parameter("charge", charge)
	_glow.set_shader_parameter("age", _age)
	_glow.set_shader_parameter("fade", fade)

func _inscribe(id: int, radius: float) -> void:
	_areas.clear()
	_glyph.clear_surfaces()
	_glyph.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _glow)
	match id:
		0:
			_circle(Vector2.ZERO, 2.05)
			_circle(Vector2(-2.2, 4), 2.05, 1.95, true)
		1:
			_circle(Vector2.UP * 1.45, 1.85)
			_circle(Vector2.DOWN * 1.45, 1.85)
			_circle(Vector2(-2, 5), 1.85, 1.75, true)
			_circle(Vector2(-2, -5), 1.85, 1.75, true)
		2:
			_lane(0.0, REACH, 0.84)
		3:
			_lane(-7.5, 7.5, 0.94)
			_lane(-7.5, 7.5, 0.94, PI / 2)
		4:
			_circle(Vector2.ZERO, radius + 1.12, radius - 1.12)
		5:
			for i in range(-2, 3):
				_lane(0.0, REACH, 0.62, i * 0.3)
		6:
			for side in [-1, 1]:
				for i in range(-1, 2):
					_lane(-8.0, 8.0, 0.74, side * PI / 4, i * 3.6)
		7:
			_circle(Vector2.ZERO, 1.38)
			for i in 4:
				_circle(Vector2.from_angle(i * PI / 2) * 3.85, 1.25)
		8:
			_circle(Vector2.ZERO, 1.22)
			for i in 2:
				var outer := PackedVector2Array()
				var inner := PackedVector2Array()
				for j in 49:
					var t := j / 48.0
					var ray := Vector2.from_angle(i * PI + t * PI * 1.45)
					inner.append(ray * (t * 5.5))
					outer.append(ray * (t * 5.5 + 1.35))
				_band(outer, inner)
		9:
			_circle(Vector2.ZERO, 1.95)
			_circle(Vector2.ZERO, 5.8, 4.1)
			for i in 3:
				_lane(-7.3, 7.3, 0.57, i * PI / 3)
	_glyph.surface_end()

func _lane(start: float, end: float, width: float, angle := 0.0, shift := 0.0) -> void:
	var a := Vector2(start, shift).rotated(angle)
	var b := Vector2(end, shift).rotated(angle)
	var side := Vector2(0, width).rotated(angle)
	_band(PackedVector2Array([a - side, b - side]), PackedVector2Array([a + side, b + side]))

func _circle(center: Vector2, radius: float, hole := 0.0, mirage := false) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 65:
		var ray := Vector2.from_angle(PI + (i % 64) * TAU / 64)
		outer.append(center + ray * radius)
		inner.append(center + ray * hole)
	_band(outer, inner, mirage)

func _band(outer: PackedVector2Array, inner: PackedVector2Array, mirage := false) -> void:
	_glyph.surface_set_uv(Vector2.RIGHT if mirage else Vector2.ZERO)
	for i in range(1, outer.size()):
		_quad(_floor(outer[i - 1]), _floor(outer[i]), _floor(inner[i]), _floor(inner[i - 1]))
	if mirage:
		return
	var closed := outer[0] == outer[-1]
	if inner[0] != inner[1]:
		inner.reverse()
		outer.append_array(inner)
	_areas.append(outer)
	for i in outer.size():
		if closed and (i == 0 or i == inner.size()):
			continue
		var a := _floor(outer[i - 1])
		var b := _floor(outer[i])
		_quad(a, b, b + Vector3.UP, a + Vector3.UP)

func _floor(point: Vector2) -> Vector3:
	return Vector3(point.x, 0, point.y)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_glyph.surface_add_vertex(a)
	_glyph.surface_add_vertex(b)
	_glyph.surface_add_vertex(c)
	_glyph.surface_add_vertex(a)
	_glyph.surface_add_vertex(c)
	_glyph.surface_add_vertex(d)
