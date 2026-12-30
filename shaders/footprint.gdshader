shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV*2.0-1.0;
	float pad = max(0.0,1.0-dot(p,p));
	ALBEDO = vec3(.024,.012,.033);
	ALPHA = .47*pad*pad;
}
