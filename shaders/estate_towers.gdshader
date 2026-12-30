shader_type spatial;
render_mode unshaded, fog_disabled;
uniform bool beacon;
varying vec3 world;
varying vec3 axis;
varying vec3 span;
varying vec3 anchor;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	anchor = MODEL_MATRIX[3].xyz;
	span = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
}
float hash(vec2 p){
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment(){
	float seed = hash(floor(anchor.xz));
	bool side = abs(axis.x)>.5;
	float w = side?span.z:span.x;
	float x = side?world.z-anchor.z:world.x-anchor.x;
	vec2 size = vec2(w,span.y);
	vec2 rows = max(vec2(1.),round(size/vec2(1.48+seed*.58,2.85)));
	vec2 pos = UV*rows;
	vec2 cell = floor(pos);
	vec2 p = abs(fract(pos)-.5);
	vec2 aa = clamp(fwidth(pos)*.5,vec2(.01),vec2(.48));
	float k = hash(cell+floor(anchor.xz));
	float floor_id = hash(vec2(seed,cell.y));
	vec2 pane = 1.-smoothstep(vec2(.26,.285)-aa,vec2(.26,.285)+aa,p);
	float lamp = pane.x*pane.y*step(.38+floor_id*.32,k);
	vec3 gold = vec3(1.,.698,.356);
	vec3 tint = mix(vec3(.38,.72,1.),gold,step(.44,seed));
	vec3 c = mix(vec3(.033,.06,.142),vec3(.095,.17,.28),seed)*(side?.81:1.);
	float edge = w*.5-abs(x);
	float cornice = span.y*.5-world.y+anchor.y;
	c += tint*(.065*(1.-smoothstep(.0,.125,p.x))+.055*step(.9,floor_id));
	c += mix(tint,vec3(.96,.88,.68),floor_id*.7)*lamp*(.24+k*.65);
	if(abs(axis.y)>.5) c=vec3(.064,.102,.164);
	else {
		c += tint*.7*(1.-smoothstep(.025,.19,cornice));
		c += tint*(1.-smoothstep(.04,.185,edge))*(seed>.7?.64:.23);
	}
	float haze = smoothstep(25.,235.,length(CAMERA_POSITION_WORLD-world));
	c = mix(c,vec3(.34,.32,.49),haze*.81);
	c *= mix(.52,1.,smoothstep(-65.,-6.,world.y));
	if(beacon) c=vec3(1.,.18,.06)*(.78+.22*sin(TIME*3.+seed*20.));
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
