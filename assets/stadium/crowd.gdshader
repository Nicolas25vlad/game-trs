shader_type spatial;
render_mode specular_disabled;

void vertex() {
	// Clothing is the instance color; the face and trousers must not inherit it.
	float seed = fract(float(INSTANCE_ID) * 0.618034);
	float phase = TIME * (2.6 + 2.0 * seed) + seed * 31.0;
	float movement = sin(phase);
	if (UV.x == 3.0) {
		vec3 skin = mix(vec3(0.23, 0.087, 0.05), vec3(0.93, 0.61, 0.39), seed);
		COLOR.rgb = VERTEX.y > 1.23 || VERTEX.z > 0.0 ? vec3(0.041, 0.026, 0.018) : skin;
	} else if (UV.x == 1.0) {
		COLOR.rgb = vec3(0.028, 0.045, 0.074);
	} else if (UV.x == 2.0) {
		if (VERTEX.y < 0.65) {
			COLOR.rgb = mix(vec3(0.23, 0.087, 0.05), vec3(0.93, 0.61, 0.39), seed);
		}
		float cheer = smoothstep(0.49, 0.85, fract(seed * 17.2)) * (0.8 + 0.2 * movement);
		float arm = 0.99 - VERTEX.y;
		VERTEX.y += arm * (1.0 - cos(cheer * 2.85));
		VERTEX.z -= arm * sin(cheer * 2.85);
	}
	COLOR.rgb *= 0.33 + 0.44 * min(1.0, VERTEX.y);
	VERTEX.x *= 0.93 + 0.19 * fract(seed * 9.21);
	VERTEX.x += movement * 0.034 * VERTEX.y;
	VERTEX.y *= 1.0 + 0.024 * movement;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? pow(COLOR.rgb, vec3(0.4545)) : COLOR.rgb;
	ROUGHNESS = 1.0;
}
