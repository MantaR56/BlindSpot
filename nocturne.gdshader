shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;

vec3 halo(vec3 col) {
	return col * smoothstep(.62, .99, dot(col,vec3(.39,.5,.11)));
}
void fragment(){
	vec2 uv = SCREEN_UV;
	vec3 c = textureLod(frame,uv,0.0).rgb;
	vec3 bloom = halo(textureLod(frame,uv,2.2).rgb) * .19 + halo(textureLod(frame,uv,4.3).rgb) * .31;
	vec2 d = uv - .5;
	// Gentle toe and shoulder for the compatibility renderer's sRGB buffer.
	c += c*(1.0-c)*(c-.41)*.53;
	c = mix(vec3(.021,.029,.057),vec3(.991,.974,.96),c);
	c += (1.0-c)*bloom*vec3(1.0,.90,.76);
	c *= 1.0-smoothstep(.04,.53,dot(d,d))*.22;
	COLOR = vec4(c,1.0);
}
