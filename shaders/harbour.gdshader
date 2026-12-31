shader_type sky;
render_mode disable_fog;

float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p){
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
	           mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void sky(){
	vec3 d=EYEDIR;
	float h=max(d.y,0.);
	vec3 c=mix(vec3(1.,.51,.29),vec3(.53,.26,.45),smoothstep(.0,.28,h));
	c=mix(c,vec3(.038,.062,.21),smoothstep(.18,.70,h));
	float sun=distance(d,normalize(vec3(.4,.13,1.)));
	c+=vec3(1.,.72,.35)*(.44*exp(-5.*sun)+1.-smoothstep(.058,.06,sun));
	// Horizontally sheared cirrus, with narrow apricot edges and clear horizons.
	vec2 p=d.xz*vec2(1.8,4.2)/max(.04,h+.12);
	float cloud=.58*noise2(p)+.27*noise2(p*2.7)+.15*noise2(p*6.66);
	float visible=smoothstep(.03,.16,h)*(1.-smoothstep(.68,.95,h));
	float edges=smoothstep(.47,.59,cloud);
	float core=smoothstep(.53,.69,cloud);
	vec3 cirrus=mix(vec3(1.,.62,.38),vec3(.29,.215,.44),smoothstep(.09,.63,h));
	c=mix(c,cirrus,.31*visible*core);
	c+=visible*(edges-core)*vec3(.24,.119,.052);
	float moon=length(d-normalize(vec3(-.41,.32,-1.)));
	c+=vec3(.75,.85,1.)*(1.-smoothstep(.032,.034,moon)+.15*exp(-16.*moon));
	COLOR=c;
}
