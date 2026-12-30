shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
varying vec3 world;
varying vec3 axis;
varying vec3 anchor;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	anchor = MODEL_MATRIX[3].xyz;
}
void fragment(){
	bool side = abs(axis.x)>.5;
	vec3 eye = normalize(world-CAMERA_POSITION_WORLD);
	float incidence=abs(dot(eye,axis));
	float grazing=pow(1.-incidence,3.);
	// Reflected brass fittings and pendant lights travel across the glass.
	vec3 room=world+reflect(eye,axis)*min(15.,3.7/max(.18,incidence));
	float strip = abs(mod((side?room.z:room.x)+3.,6.)-3.);
	float highlight = exp(-strip*14.)*.34;
	highlight += exp(-abs(room.y-4.1)*12.)*.36;
	highlight += exp(-length(vec2(strip,room.y-3.85))*2.2);
	vec2 edge=min(UV,vec2(1.)-UV);
	float rim = 1.-smoothstep(.0,.038,min(edge.x,edge.y));
	vec3 c = mix(vec3(.24,.45,.69),vec3(.98,.68,.37),min(1.,highlight*1.6));
	float a = .095+grazing*.29+highlight*.48+rim*.16;
	// Keep the garden objective's two green flashes anchored to its centre pane.
	if (!side && anchor.z>16. && abs(anchor.x)<1.) {
		float t = mod(TIME,2.4);
		float blink = exp(-85.*(t-.38)*(t-.38))+exp(-85.*(t-.85)*(t-.85));
		vec2 d = vec2(world.x+.32*eye.x-.58,world.y-2.32+.15*eye.y);
		float bulb = .0013/(dot(d,d)+.00074);
		float flare = exp(-abs(d.y)*225.-abs(d.x)*12.);
		float signal_light = clamp((blink+.14)*(bulb+flare),0.,1.);
		c = mix(c,vec3(.46,1.3,1.),signal_light);
		a += signal_light;
	}
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
	ALPHA=min(1.,a);
}
