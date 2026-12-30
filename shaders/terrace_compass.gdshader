shader_type spatial;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) discard;
	vec3 brass = vec3(.82,.46,.13);
	vec3 teal = vec3(.012,.115,.116);
	vec3 color = r > .75 ? teal : vec3(.012,.029,.065);
	float angle = atan(p.y,p.x+.00001);
	float sector = mod(angle + PI/8., PI/4.) - PI/8.;
	float tip = mix(.49,.74,step(0.,cos(4.*angle)));
	float along = cos(sector)*r;
	float across = abs(sin(sector))*r;
	if (across < .115*(1.-along/tip)) {
		color = sector < 0. ? brass : vec3(.95,.8,.49);
	}
	if (r>.757 && r<.931 && abs(sin(angle*16.))<.08 && (r>.85 || cos(angle*8.)>.9)) color = brass;
	if (r>.976 || abs(r-.945)<.006 || abs(r-.75)<.007 || abs(r-.12)<.008) color = brass;
	if (r<.112) color = r<.077 ? brass : teal;
	ALBEDO = color;
	ROUGHNESS = .59;
}
