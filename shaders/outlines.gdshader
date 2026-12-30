shader_type canvas_item;
render_mode unshaded;

// Sample alpha only. The original lighting and skin materials stay untouched.
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE;
	float inside = texture(TEXTURE, UV).a;
	float rim = 0.0;
	float border = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.78539816;
		vec2 delta = vec2(cos(angle), sin(angle)) * step_uv;
		rim = max(rim, texture(TEXTURE, UV + delta * 1.65).a);
		border = max(border, texture(TEXTURE, UV + delta * 2.8).a);
	}
	vec3 ink = mix(vec3(0.055, 0.083, 0.13), vec3(1.0, 0.81, 0.38), rim);
	COLOR = vec4(ink, (1.0 - inside) * max(rim, border * 0.87));
}
