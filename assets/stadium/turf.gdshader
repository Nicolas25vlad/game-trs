shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec2 half_pitch;
uniform bool synthetic_pitch = false;
uniform float goal_half_width;
uniform float penalty_spot;
varying vec2 pitch;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y) - 0.5;
}

void vertex() {
	pitch = VERTEX.xz;
}

void fragment() {
	vec2 p = abs(pitch);
	vec2 edge = half_pitch - p;
	float meadow = noise(pitch * 0.28) + 0.45 * noise(pitch * 1.7);
	float tufts = noise(pitch * 9.5);
	float footprint = length(fwidth(pitch));
	float blades = noise(pitch * vec2(95.0, 37.0)) * (1.0 - smoothstep(0.008, 0.07, footprint));
	float stripe = smoothstep(-0.04, 0.04, sin(pitch.x * (18.849556 / half_pitch.x)));
	float trim = smoothstep(-0.04, 0.04, sin(pitch.y * (12.566371 / half_pitch.y)));
	float cut = (stripe - 0.5) * 0.18 + (trim - 0.5) * 0.045;
	float runoff = 1.0 - smoothstep(-0.5, -0.4, min(edge.x, edge.y));
	vec3 grass = mix(vec3(0.043, 0.211, 0.048), vec3(0.089, 0.279, 0.046), meadow + 0.5);
	grass *= 1.0 + mix(cut, -0.22, runoff);
	float mouth = length(vec2((edge.x - 0.85) * 0.32, p.y / (goal_half_width * 1.3)));
	float spot = min(length(p), length(vec2(edge.x - penalty_spot, p.y)));
	float scuff = max(1.0 - smoothstep(0.0, 1.35, mouth), 1.0 - smoothstep(0.0, 1.1, spot));
	float wear = smoothstep(0.12, 1.0, scuff * (0.84 + tufts * 1.3 + meadow * 0.65));
	vec3 turf = mix(grass, vec3(0.245, 0.165, 0.068), wear * 0.8);
	turf *= 1.0 + 0.17 * tufts + 0.38 * blades;
	if (synthetic_pitch) {
		turf = vec3(0.105, 0.215, 0.045) * (1.0 + 0.21 * tufts + 0.12 * blades);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(turf, vec3(0.4545)) : turf;
	ROUGHNESS = synthetic_pitch ? 0.86 : mix(0.88, 0.98, wear);
	SPECULAR = synthetic_pitch ? 0.23 : 0.18;
}
