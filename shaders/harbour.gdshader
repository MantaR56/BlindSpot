shader_type sky;
render_mode disable_fog;
void sky(){
	vec3 d=EYEDIR;
	float h=max(d.y,0.);
	vec3 c=mix(vec3(1.,.53,.32),vec3(.48,.27,.48),smoothstep(.0,.28,h));
	c=mix(c,vec3(.043,.09,.26),smoothstep(.22,.74,h));
	float sun=distance(d,normalize(vec3(.4,.13,1.)));
	c+=vec3(1.,.72,.35)*(.44*exp(-5.*sun)+1.-smoothstep(.058,.06,sun));
	float cloud=sin(55.*d.y+2.*sin(7.*d.x))+sin(102.*d.y+5.*d.z)+.5*sin(37.*d.x);
	c+=vec3(.17,.089,.056)*smoothstep(1.,2.,cloud)*smoothstep(.04,.18,h);
	float moon=length(d-normalize(vec3(-.41,.32,-1.)));
	c+=vec3(.75,.85,1.)*(1.-smoothstep(.032,.034,moon));
	COLOR=c;
}
