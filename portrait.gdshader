shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec2 expression;
instance uniform bool lowlight = false;
void vertex() {
	VERTEX.y += dot(expression,UV2);
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 base = COLOR.rgb;
	ROUGHNESS = 0.79;
	SPECULAR = 0.23;
	if (UV.x>2.5) {
		EMISSION=vec3(.69);
	} else if (UV.x>1.5) {
		ROUGHNESS=.23;
		METALLIC=.28;
	} else if (UV.x>.5) {
		float angle = UV.y;
		float detail = 1.0-smoothstep(.04,.31,fwidth(angle));
		float stripe = .5 + .5*sin(29.*angle+.7*sin(13.*angle));
		base *= 1.02+detail*(.075*stripe-.035);
		ROUGHNESS=.44;
		RIM=.18;
		RIM_TINT=.6;
	} else {
		EMISSION = base*vec3(.076,.056,.055);
	}
	if (lowlight) {
		float value = dot(base, vec3(.213,.715,.072));
		base = vec3(.55,.65,.76) * (.13 + value * .48);
		EMISSION = base * .29;
		METALLIC = 0.;
		ROUGHNESS = .92;
		SPECULAR = .08;
	}
	ALBEDO = base;
}
