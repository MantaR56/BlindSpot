shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform int mode=0;
varying vec3 world;
varying vec3 norm;
varying vec3 center;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	center=MODEL_MATRIX[3].xyz;
}
void fragment(){
	vec3 dir=normalize(world-CAMERA_POSITION_WORLD);
	vec3 ref=reflect(dir,normalize(norm));
	float fr=clamp(1.+dot(dir,norm),0.,1.);
	vec3 base=vec3(.69,.425,.17);
	vec3 light=vec3(.0);
	float metal=.52;
	float gloss=.25;
	if(mode==0){
		// Highlights from brass mouldings and a broad reflection of the illuminated cove.
		float wave=ref.y+.13*ref.z+.07*ref.x;
		float horizon=1.-smoothstep(.0,.11,abs(wave+.11));
		float bevel=1.-smoothstep(.0,.045,abs(wave-.36));
		float sparkle=pow(.5+.5*cos(ref.x*35.+ref.z*37.),11.);
		float reflected=pow(.5+.5*sin(wave*23.+ref.z*3.),4.);
		light=vec3(1.,.693,.315)*(.114+.095*reflected+.27*horizon+.44*bevel+.114*fr);
		light+=vec3(.65,.5,.3)*sparkle*.42;
		base=mix(base,vec3(.99,.78,.49),reflected*.57);
	}else if(mode==1){
		// Milled crystal rods, with alternating prisms and amber endcaps.
		float u=UV.x*39.+center.x*5.+center.z*31.+dot(dir.xz,vec2(4.,7.));
		float g=pow(.5+.5*sin(u),4.);
		float v=abs(UV.y-.5);
		float edge=1.-smoothstep(.35,.52,v);
		light=mix(vec3(.497,.205,.066),vec3(1.09,.85,.475),edge*(.66+.34*g));
		light+=vec3(.45,.59,.63)*g*edge;
		light+=.31*pow(max(0.,cos(world.y*46.+u*.6)),8.);
		metal=.31;
		gloss=.12;
		base=vec3(.28,.18,.065);
	}else if(mode==2){
		light=vec3(1.18,.86,.54);
		base=vec3(.13,.063,.029);
	}else if(mode==3){
		float fold=.65+.35*sin(UV.x*31.41);
		base=vec3(.392,.068,.142)*fold*(.58+.42*UV.y);
		light=vec3(.27,.097,.075)*pow(fr,3.);
		gloss=.68;
		metal=.0;
	}else{
		// Frosted etched glass with brass finials.
		float line=pow(.5+.5*cos(150.*world.y),3.);
		float ripple=.5+.5*sin(dot(ref.xz,vec2(14.,21.)));
		base=vec3(.36,.6,.62);
		light=mix(vec3(.17,.37,.45),vec3(.76,.91,1.),ripple*.34+line*.27+fr*.39);
		metal=.41;
		gloss=.09;
	}
	ALBEDO=OUTPUT_IS_SRGB?base:pow(base,vec3(2.2));
	EMISSION=OUTPUT_IS_SRGB?light:pow(light,vec3(2.2));
	ROUGHNESS=gloss;
	METALLIC=metal;
}
