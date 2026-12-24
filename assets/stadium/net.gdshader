shader_type spatial;
render_mode cull_disabled, unshaded;

void fragment() {
	// Conserve strand coverage once several knots fit inside a pixel.
	vec2 footprint = max(fwidth(UV), vec2(0.001));
	vec2 line = abs(fract(UV + 0.5) - 0.5);
	vec2 strands = clamp((0.032 + 0.5 * footprint - line) / footprint, 0.0, 1.0);
	strands *= min(vec2(1.0), 0.13 / footprint);
	strands = mix(strands, vec2(0.064), smoothstep(vec2(0.45), vec2(1.0), footprint));
	ALBEDO = vec3(0.85, 0.93, 1.0);
	ALPHA = 1.0 - (1.0 - strands.x) * (1.0 - strands.y);
}
