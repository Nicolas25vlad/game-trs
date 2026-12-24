shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D complexion : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 skin : source_color;
uniform vec4 eyes : source_color;
uniform vec4 lips : source_color;

void fragment() {
	vec3 ink = texture(complexion, UV).rgb;
	// Blender's V coordinate runs up the feature strip on the right of the atlas.
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	vec3 tint = skin.rgb / vec3(0.731, 0.338, 0.171);
	ROUGHNESS = 0.62;
	if (p.x > 0.75 && p.y < 0.62) {
		if (p.y < 0.2) {
			tint = mix(tint, lips.rgb / vec3(0.46, 0.14, 0.105), 0.46);
		} else if (p.y < 0.4) {
			tint = vec3(1.0);
		} else {
			float r = length((p - vec2(0.875, 0.51)) * vec2(190.0, 100.0));
			float iris = smoothstep(2.6, 3.0, r) * (1.0 - smoothstep(5.8, 6.6, r));
			tint = mix(vec3(1.0), eyes.rgb / vec3(0.10, 0.05, 0.022), iris * (1.0 - smoothstep(0.15, 0.4, ink.r)));
			ROUGHNESS = 0.27;
		}
	}
	ALBEDO = min(ink * tint, vec3(0.96));
}
