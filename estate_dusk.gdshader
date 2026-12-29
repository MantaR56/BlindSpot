shader_type sky;
render_mode disable_fog;
void sky() {
	vec3 d = EYEDIR;
	float h = max(0.,d.y);
	vec3 c = mix(vec3(.58,.29,.26), vec3(.16,.22,.4), smoothstep(.0,.24,h));
	c = mix(c,vec3(.015,.025,.095),smoothstep(.15,.83,h));
	float moon = length(d-normalize(vec3(.37,.33,1.)));
	c += vec3(.79,.85,.96)*(.22*exp(-moon*8.)+.22*exp(-moon*30.)+1.-smoothstep(.035,.037,moon));
	vec2 stars = SKY_COORDS * vec2(1200.,600.);
	vec3 v = fract(floor(stars).xyx * vec3(.127,.131,.163));
	v += dot(v,v.yzx+33.33);
	float k = fract((v.x+v.y)*v.z);
	c += smoothstep(.98,1.,k)*smoothstep(.1,.45,h)*(.019/(.033+dot(fract(stars)-.5,fract(stars)-.5)));
	COLOR = c;
}
