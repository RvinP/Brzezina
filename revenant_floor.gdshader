shader_type spatial;

varying float age;

void vertex() {
	age = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float wave = sin(9.0 * a + 1.2) + 0.6 * sin(15.0 * a) + 0.3 * cos(37.0 * a);
	float spike = pow(max(0.0, sin(13.0 * a + wave)), 12.0);
	float edge = r - 0.48 - wave * 0.09 - spike * 0.34;
	vec2 fleck = fract(p * 8.0) - 0.5;
	float size = fract(sin(dot(floor(p * 8.0), vec2(64.1, 23.7))) * 415.7);
	if (edge > 0.0 && (r > 0.97 || length(fleck) > 0.16 - size * 0.5)) {
		discard;
	}
	float rim = smoothstep(-0.09, 0.0, edge);
	ALBEDO = vec3(0.52, 0.008, 0.025) * (1.0 - 0.58 * age - 0.29 * rim);
	EMISSION = ALBEDO * 0.19;
	ROUGHNESS = 0.13 + age * 0.46;
	SPECULAR = 0.76;
	NORMAL_MAP = vec3(0.5 + 0.13 * p * rim, 1.0);
}
