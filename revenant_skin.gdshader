shader_type spatial;

uniform sampler2D costume : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 eyes;
uniform vec2 mouth;
varying vec4 condition;

void vertex() {
	condition = INSTANCE_CUSTOM;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 px = UV * 2048.0;
	float seed = condition.x;
	vec2 grain = px + 510.0 * seed;
	float rot = 0.48 * noise_at(grain / 58.0) + 0.34 * noise_at(grain / 13.0) + 0.18 * noise_at(grain / 3.0);
	if (condition.y > rot) {
		discard;
	}
	vec3 cloth = texture(costume, UV).rgb;
	float lightness = dot(cloth, vec3(0.32, 0.54, 0.14));
	vec3 dye = 0.88 + 0.48 * cos(seed * 6.283 + vec3(0.0, 2.1, 4.2));
	vec3 pigment = mix(cloth, lightness * dye, 0.57);
	float stain = 0.0;
	float glint = 0.0;
	bool face = px.x < 800.0 && px.y < 480.0;
	bool sleeve = px.x > 1100.0 && px.y < 960.0;
	bool coat = px.x < 1100.0 && px.y > 480.0;
	if (face || (sleeve && px.y > 740.0) || (coat && px.y < 720.0 && cloth.r > cloth.g)) {
		pigment = lightness * mix(vec3(0.59, 0.74, 0.71), vec3(0.79, 0.76, 0.60), seed);
		pigment += (cloth - lightness) * 0.24;
	}
	if (face) {
		vec2 eye = distance(px, eyes.xy) < distance(px, eyes.zw) ? eyes.xy : eyes.zw;
		vec2 d = px - eye;
		d.y += d.x * 0.36;
		float socket = length(d / vec2(44.0, 40.0));
		pigment *= 0.10 + 0.90 * smoothstep(0.45, 1.48, socket + rot * 0.25);
		glint = 1.0 - smoothstep(0.35, 1.1, length(d / vec2(13.0, 9.0)));
		vec2 jaw = px - mouth;
		jaw.y += jaw.x * 0.28;
		float teeth = length(jaw / vec2(64.0, 17.0));
		pigment *= 0.11 + 0.89 * smoothstep(0.40, 1.25, teeth + rot * 0.32);
		stain = 0.7 * (1.0 - smoothstep(0.36, 1.64, teeth));
		stain += smoothstep(0.0, 26.0, jaw.y) * (1.0 - smoothstep(4.0, 59.0, abs(jaw.x + (rot - 0.5) * 44.0)));
		stain += condition.w * smoothstep(410.0, 450.0, px.y);
	} else if (coat) {
		float bib = length((px - vec2(550.0, 600.0)) / vec2(142.0, 380.0));
		stain = 0.78 * (1.0 - smoothstep(0.14, 1.22, bib));
		stain += condition.w * (1.0 - smoothstep(555.0, 790.0, px.y));
		float arms = round(condition.z * 3.0);
		float cut = px.x > 550.0 ? mod(arms, 2.0) : floor(arms * 0.5);
		stain += cut * (1.0 - smoothstep(0.20, 1.15, length(vec2(abs(px.x - 548.0) - 262.0, px.y - 750.0) / vec2(145.0, 283.0))));
	} else if (sleeve) {
		stain = 0.72 * smoothstep(650.0, 923.0, px.y) + condition.z * (1.0 - smoothstep(80.0, 206.0, px.y));
	}
	float dirt = smoothstep(0.38, 0.75, rot);
	pigment *= 1.1 - 0.55 * dirt;
	float wet = smoothstep(0.76, 0.90, rot + stain * 0.65);
	vec3 blood = vec3(0.26, 0.009, 0.023) * (0.23 + rot + 0.48 * lightness);
	ALBEDO = mix(pigment, blood, wet);
	ROUGHNESS = mix(0.86, 0.32, wet);
	EMISSION = ALBEDO * 0.11 + glint * vec3(1.8, 0.54, 0.10);
}
