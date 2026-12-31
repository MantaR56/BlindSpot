shader_type spatial;
render_mode unshaded;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz;
	float t=TIME*.75;
	float wave=sin(p.y*3.+t+sin(p.x*.9))+cos(p.y*6.-t+sin(.47*p.x))+sin(11.*p.y+t+.35*p.x);
	vec3 ray=normalize(world-CAMERA_POSITION_WORLD);
	float shine=pow(max(0.,dot(normalize(ray.xz+vec2(.0001)),normalize(vec2(.4,1.)))),50.);
	ALBEDO=mix(vec3(.04,.28,.37),vec3(.42,.34,.54),(1.-smoothstep(0.,.36,-ray.y))) + wave*.023 + vec3(1.,.56,.25)*shine*(.19+smoothstep(.6,2.,wave));
}
