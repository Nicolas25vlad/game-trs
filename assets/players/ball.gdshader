shader_type spatial;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Pentagons and hexagons are the vertex and face directions of an icosahedron.
	vec3 p = abs(normalize(local));
	const float phi = 1.618034;
	vec3 corners = (p + phi * p.yzx) * 0.525731;
	vec3 facets = (p / phi + phi * p.zxy) * 0.577350;
	float pentagon = max(corners.x, max(corners.y, corners.z)) - 0.018;
	float hexagon = max(dot(p, vec3(0.577350)), max(facets.x, max(facets.y, facets.z)));
	float gap = hexagon - pentagon;
	float aa = max(0.001, fwidth(gap));
	vec3 leather = mix(vec3(0.012, 0.022, 0.043), vec3(0.97, 0.955, 0.91), smoothstep(-aa, aa, gap));
	float seam = 1.0 - smoothstep(0.0, aa + 0.006, abs(gap));
	ALBEDO = mix(leather * (1.0 - seam * 0.33), vec3(0.86), smoothstep(0.06, 0.2, aa));
	ROUGHNESS = 0.52;
}
