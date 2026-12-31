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
	// Inlaid brass scales and a braided outer band.
	float aa = max(.001,fwidth(r));
	float wire = abs(r-.85+.038*sin(32.*angle));
	float braid = abs(r-.85-.038*sin(32.*angle));
	float band = 1.-smoothstep(.002,.003+aa,min(wire,braid));
	color = mix(color,brass,band*.69);
	float circle = min(abs(r-.61),abs(r-.32));
	color = mix(color,brass,(1.-smoothstep(.002,.003+aa,circle))*.56);
	float grain = sin(r*533.+sin(angle*23.+r*65.));
	color *= 1.+.042*grain*(1.-smoothstep(.001,.007,aa));
	vec3 ray = reflect(-VIEW,NORMAL);
	float gleam = pow(max(0.,dot(ray,normalize(vec3(.3,.4,.8)))),13.);
	color += vec3(.11,.072,.054)*gleam;
	ALBEDO = color;
	ROUGHNESS = .59;
}
