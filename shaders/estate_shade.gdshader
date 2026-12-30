shader_type spatial;
render_mode unshaded, depth_draw_never;
// One transparent batch grounds the furniture without another shadow caster.
void fragment() {
	vec2 p = (UV-.5)*2.;
	ALBEDO = vec3(.022,.007,.015);
	ALPHA = .61*(1.-smoothstep(.24,1.,length(p)));
}
