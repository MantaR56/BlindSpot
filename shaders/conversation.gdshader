shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	vec2 p = UV*2.-1.;
	float d = length(p);
	float a = atan(p.y,p.x);
	float px = max(.001, fwidth(d)*.7);
	float dots = smoothstep(.91,1.,cos(a*24.));
	float edge = 1.-smoothstep(.009,.009+px,abs(d-.94));
	float dash = (1.-smoothstep(.006,.006+px,abs(d-.885))) * smoothstep(.08,.14,cos(a*6.));
	float pin = dots*(1.-smoothstep(.018,.018+px,abs(d-.94)));
	ALBEDO = mix(vec3(.32,1.,.85),vec3(1.,.81,.42),max(dash,pin));
	ALPHA = clamp(.09*(1.-smoothstep(.7,.94,d))+max(.79*edge,max(dash,pin)),0.,1.);
}
