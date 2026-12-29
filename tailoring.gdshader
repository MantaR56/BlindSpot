shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The mesh packs a material selector in UV.x. Work in joint-local coordinates
// so stripes stay sewn to each sleeve as the figure turns.
varying vec3 local_point;
uniform vec2 seated;
instance uniform bool lowlight = false;
void vertex() {
	local_point = VERTEX;
	// Rotate the pleated hem over the thighs and compress its depth at the
	// seat. Only the chest instance receives this material parameter.
	if (seated.x>0. && VERTEX.y<1.047) {
		float drape = seated.x*(1.-smoothstep(.72,1.047,VERTEX.y));
		float a = drape*(1.55-seated.y);
		mat2 turn = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		vec2 yz = VERTEX.yz-vec2(.914,0.);
		yz.x -= min(.103,max(0.,.916-VERTEX.y)*.66)*drape;
		yz.y *= 1.-.39*drape;
		VERTEX.yz = turn*yz+vec2(.914,0.);
		VERTEX.y += max(0.,.811-VERTEX.y)*seated.x;
		NORMAL.yz = turn*NORMAL.yz;
	}
}

float silk_thread(float coord, float width) {
	float px = max(.001, fwidth(coord));
	float d = abs(fract(coord+.5)-.5);
	return (1.-smoothstep(width-px*.46,width+px*.46,d))*(1.-smoothstep(.15,.55,px));
}
void fragment() {
	vec3 base = COLOR.rgb;
	float m = UV.x;
	float fresnel = 1.-max(0.,dot(NORMAL,VIEW));
	float sheen = fresnel*fresnel;
	ROUGHNESS = .59;
	SPECULAR = .27;
	if (m < .5) {
		// Subtle warm bounce for exposed skin.
		EMISSION = base*vec3(.055,.032,.022);
	} else if (abs(m-3.)<.4) {
		ROUGHNESS = .24;
		METALLIC = .44;
		SPECULAR = .76;
		EMISSION = base*(.08 + sheen*.24);
	} else if (m>6.5) {
		// Pearl, glass and polished leather.
		ROUGHNESS = m>7.5 ? .31 : .19;
		SPECULAR = .7;
		base += sheen*(m>7.5 ? .045 : .13);
	} else {
		vec2 p = vec2(local_point.x+.39*local_point.z,local_point.y);
		float weave = silk_thread((p.x+p.y)*114.,.16);
		float glint = 0.;
		if (m<1.5) {
			glint = silk_thread(p.x*24.,.042)*.16;
		} else if (m<2.5) {
			// A gold-threaded diamond lattice over jewel-toned silk.
			float diagonal = silk_thread((p.x+p.y*.76)*9.,.028);
			float crossgrain = silk_thread((p.x-p.y*.76)*9.,.028);
			glint = (diagonal+crossgrain)*.16;
		} else if (m<4.5) {
			glint = silk_thread(p.x*14.,.041)*.14+silk_thread(p.y*14.,.04)*.115;
		} else if (m<5.5) {
			float ribs = abs(fract(p.x*8.+.5)-.5);
			glint = .24*silk_thread(p.y*11.+ribs,.045);
		}
		float dress = float(m==2. || m>4.5);
		base = mix(base,vec3(.97,.79,.53),glint*.65) + base*(weave*.052 + sheen*(.10+.26*dress));
		ROUGHNESS = .65 - .24*dress;
		SPECULAR = .28 + .11*dress;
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
