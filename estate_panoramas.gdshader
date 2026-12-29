shader_type spatial;
render_mode unshaded;
uniform bool window = false;
varying vec3 world;
varying vec3 axis;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
// Three skyline layers use independent window grids and rooflines.
vec3 city(vec2 p) {
	vec3 c=mix(vec3(.39,.34,.47),vec3(.04,.08,.2),smoothstep(.22,1.,p.y));
	vec2 stars=vec2(p.x*7.,p.y*24.);
	c+=step(.92,hash(floor(stars)))*(1.-smoothstep(.015,.09,length(fract(stars)-.5)))*.63;
	float halo=length((p-vec2(.55,.75))*vec2(.3,1.));
	c+=vec3(.8,.87,1.)*(.28*exp(-halo*12.)+1.-smoothstep(.067,.07,halo));
	for(int i=0;i<3;i++){
		float f=float(i);
		float tower=p.x*(4.4-1.42*f)+f*16.;
		float height=.24-.092*f+hash(vec2(floor(tower),f))*.46;
		if(p.y<height){
			float k=hash(vec2(floor(tower),5.+f));
			c=vec3(.065,.098,.175)*(.79+(2.-f)*.51+k*.42);
			vec2 windows=vec2(fract(tower)*5.,p.y*(39.-f*9.));
			vec2 w=abs(fract(windows)-.5);
			float lamp=hash(floor(windows)+floor(tower)*7.);
			if(w.x<.24&&w.y<.27&&lamp>.7) {
				c=mix(c,lamp>.79?vec3(1.,.79,.44):vec3(.54,.77,.94),.34+f*.23);
			}
			if(abs(fract(tower)-.5)>.466){c*=.6;}
		}
	}
	return c;
}
// A continuous stylised mountain panorama across a run of framed panels.
vec3 vista(vec2 p) {
	float x=p.x;
	float h=p.y;
	vec3 c=mix(vec3(.92,.56,.31),vec3(.96,.81,.56),smoothstep(.45,1.,h));
	float sun=length((p-vec2(-.5,.65))*vec2(.31,1.));
	if(sun<.19){c=vec3(.86,.31,.16);}
	for(int j=0;j<4;j++){
		float i=float(j);
		float t=x*.86+2.55*i;
		float ridge=.57-.105*i+.077*sin(t*2.)+.06*abs(sin(t*4.2))+.023*sin(t*8.6);
		if(h<ridge){
			c=mix(vec3(.25,.50,.53),vec3(.06,.14,.24),i/3.);
			c+=.063*sin(t*4.+h*5.);
			if(ridge-h<.008){c=vec3(.87,.64,.37);}
		}
	}
	if(h<.19) {
		c=mix(vec3(.079,.176,.24),vec3(.09,.31,.32),h/.19);
		if(hash(vec2(floor(x*3.+sin(h*87.)),floor(h*96.)))>.8 && fract(h*96.)<.18) {
			c=vec3(.89,.64,.33);
		}
	}
	return c*(.945+.086*hash(floor(p*340.)));
}
void fragment() {
	bool side=abs(axis.x)>.5;
	float x=side?world.z:world.x;
	vec2 p=vec2(x,(world.y-1.25)/3.0);
	vec3 c=window?city(p):vista(p);
	if(!window && side){c=mix(c,c.bgr,.86);c.rgb*=vec3(.87,.86,.96);}
	if(!window && world.z>15.0){c=mix(c,c.grb,.23);}
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
