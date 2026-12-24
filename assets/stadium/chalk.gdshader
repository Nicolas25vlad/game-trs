shader_type spatial;
render_mode specular_disabled;
uniform vec3 line_color = vec3(0.91, 0.94, 0.89);

varying float lateral;
varying float half_width;

void vertex() {
	// Expand the raster footprint, not the rules geometry: a far touchline
	// projects to much less than one pixel at broadcast camera angles.
	half_width = abs(UV2.x);
	float pad = min(0.7, length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * 0.007);
	VERTEX.xz += UV * pad;
	lateral = UV2.x + sign(UV2.x) * pad;
}

void fragment() {
	float pixel = max(fwidth(lateral), 0.001);
	float width = max(half_width, 0.44 * pixel);
	ALPHA = half_width == 0.0 ? 1.0 : clamp(0.5 + (width - abs(lateral)) / pixel, 0.0, 1.0);
	ALBEDO = line_color;
	ROUGHNESS = 1.0;
}
