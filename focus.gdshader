shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float focus;
void vertex() {
	POSITION = vec4(VERTEX.xy,1.,1.);
}
void fragment(){
	float depth = texture(depth_map,SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1., mix(CLIP_SPACE_FAR,1.,depth), 1.);
	float defocus = smoothstep(.5,3.5,-view.z/view.w-focus);
	// Only the gallery camera uses this pass. Keep the model itself sharp.
	if (defocus < .002) { discard; }
	vec3 color = vec3(0.);
	vec2 radius = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*.012*defocus;
	for (int i=0; i<16; i++) {
		float angle = float(i)*2.399963;
		vec2 tap = vec2(cos(angle),sin(angle))*sqrt((float(i)+.5)/16.);
		color += textureLod(frame,SCREEN_UV+tap*radius,2.).rgb;
	}
	ALBEDO = color*(.53/16.);
	ALPHA = defocus;
}
