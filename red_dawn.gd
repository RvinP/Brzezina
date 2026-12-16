extends Node3D

const SKY := """
shader_type sky;

uniform sampler2D panorama : source_color, repeat_enable, filter_linear;
uniform vec3 sun;
uniform float dawn;
uniform float seconds;

float vapor(float longitude, float height, float center, float spread) {
    float t = (height - center) / spread;
    float veil = texture(panorama, vec2(longitude, 11.0 / 12.0 + clamp(t, -1.0, 1.0) * 0.082)).r;
    return smoothstep(0.24, 0.78, veil) * (1.0 - smoothstep(0.15, 1.0, abs(t)));
}

void sky() {
    float x = 0.5 + atan(EYEDIR.x, -EYEDIR.z) / TAU;
    float y = clamp(SKY_COORDS.y * 1.5 - 1.0 / 12.0, 0.001, 0.832);
    vec4 paint = texture(panorama, vec2(x, y));
    vec3 color = paint.rgb * mix(vec3(0.82, 0.89, 0.985), vec3(1.04, 1.01, 1.0), dawn);
    color = mix(color, vec3(0.26, 0.28, 0.34), 0.88 * smoothstep(0.015, 0.25, -EYEDIR.y));
    if (!AT_CUBEMAP_PASS) {
        float open_sky = smoothstep(0.44, 0.5, paint.a);
        float stars = max(0.0, paint.a - 0.503) * (1.0 - dawn);
        color += vec3(1.1, 1.2, 1.3) * stars;
        float radius = length(EYEDIR - sun);
        float fire = 1.0 - smoothstep(0.02, 0.8, radius);
        color += vec3(0.17, 0.09, 0.03) * open_sky / (1.0 + 92.0 * radius * radius);
        color = mix(color, vec3(1.0, 0.99, 0.89), open_sky * (1.0 - smoothstep(0.032, 0.035, radius)));
        float high = vapor(x - seconds * 0.0011, EYEDIR.y, 0.24, 0.17);
        float low = vapor(x - seconds * 0.0032 + 0.31, EYEDIR.y, 0.085, 0.115);
        vec3 haze = mix(vec3(0.68, 0.68, 0.78), vec3(1.0, 0.69, 0.54), fire);
        float horizon = 1.0 - smoothstep(-0.15, 0.13, EYEDIR.y);
        float mist = high * 0.19 * smoothstep(0.18, 0.45, paint.a) + low * 0.32 + horizon * 0.52;
        color = mix(color, haze, mist * (1.0 - 0.26 * dawn));
    }
    COLOR = color;
}
"""

var _sky := ShaderMaterial.new()
var _sun := DirectionalLight3D.new()
var _air := Environment.new()
var _dawn := -1.0

func _ready() -> void:
	_sky.shader = Shader.new()
	_sky.shader.code = SKY
	_sky.set_shader_parameter("panorama", preload("res://art/brzezina.png"))
	_air.background_mode = Environment.BG_SKY
	_air.sky = Sky.new()
	_air.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_air.sky.sky_material = _sky
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.ambient_light_color = Color("b6cae3")
	_air.fog_enabled = true
	_air.fog_light_color = Color("8193aa")
	_air.fog_light_energy = 0.71
	_air.fog_sky_affect = 0.0
	_air.fog_sun_scatter = 0.23
	_air.fog_height = 0.65
	_air.fog_height_density = 0.27
	_air.adjustment_enabled = true
	_air.adjustment_contrast = 1.07
	_air.adjustment_saturation = 0.88
	var world := WorldEnvironment.new()
	world.environment = _air
	add_child(world)
	_sun.light_color = Color("ffbc8f")
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 66.0
	_sun.shadow_normal_bias = 0.66
	add_child(_sun)
	update_light(0.0)

func update_light(seconds: float) -> void:
	_sky.set_shader_parameter("seconds", seconds)
	var dawn := smoothstep(0.0, 12.0, seconds)
	if _dawn == dawn:
		return
	_dawn = dawn
	_sun.rotation_degrees = Vector3(-13.0 - dawn * 5.0, 162.0, 0.0)
	_sun.light_energy = lerpf(0.95, 1.25, dawn)
	_air.ambient_light_energy = lerpf(0.39, 0.49, dawn)
	_air.fog_density = lerpf(0.016, 0.011, dawn)
	_sky.set_shader_parameter("sun", _sun.basis.z)
	_sky.set_shader_parameter("dawn", dawn)
