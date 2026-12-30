shader_type spatial;
render_mode unshaded;
varying vec3 world;
varying vec3 axis;
varying vec3 anchor;
varying vec2 span;
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	anchor=MODEL_MATRIX[3].xyz;
	span=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
}
float hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
float line(float d,float w) {
	float px=max(.00001,fwidth(d)*.52);
	return 1.-smoothstep(w-px,w+px,abs(d));
}
vec3 landscape(vec2 p) {
	float x=p.x;
	float h=p.y;
	float sun=length((p-vec2(-.18,.68))*vec2(.326,1.));
	vec3 c=mix(vec3(.99,.48,.24),vec3(.11,.12,.32),smoothstep(.47,1.18,h));
	c+=vec3(.37,.17,.04)*exp(-sun*4.);
	float rays=sin(atan(h-.68,(x+.18)*.326)*43.);
	c+=.093*line(rays,.04);
	float cloud=noise2(p*vec2(.81,21.))+.55*noise2(p*vec2(2.6,42.));
	c+=vec3(.21,.12,.097)*smoothstep(.77,1.12,cloud);
	if(sun<.144){c=mix(vec3(1.,.57,.14),vec3(1.,.97,.77),smoothstep(.6,.81,h));}
	c+=vec3(.63,.48,.16)*(line(sun-.162,.0023)+line(sun-.187,.001));
	for(int j=0;j<5;j++){
		float i=float(j);
		float t=x*.86+2.55*i;
		float ridge=.546-.08*i+.08*sin(t*2.)+.07*abs(sin(t*4.2))+.018*sin(t*9.3)+noise2(vec2(t*6.,i))*.036;
		float d=ridge-h;
		if(d>0.){
			c=mix(vec3(.34,.28,.46),vec3(.036,.078,.152),i*.25);
			c+=.084*sin(t*4.+h*5.);
			c+=vec3(.51,.28,.15)*exp(-d*44.);
			c+=vec3(.15,.16,.13)*smoothstep(.024,.145,d);
			c+=vec3(.39,.23,.09)*line(d,.002);
		}
	}
	if(h<.255) {
		float wave=hash(vec2(floor(x*7.+sin(h*87.)),floor(h*149.)));
		c=mix(vec3(.05,.101,.21),vec3(.18,.37,.45),h/.255);
		c+=vec3(.96,.43,.09)*exp(-abs(x+.18)*2.)*(.35+.64*wave);
		c+=vec3(.87,.64,.31)*line(fract(h*149.)-.5,.094)*step(.81,wave);
	}
	float banks=.035+.06*pow(abs(x)*.25,2.)+.08*noise2(vec2(x*1.7,4.));
	vec2 trees=vec2(x*16.,0.);
	float tree=hash(floor(trees));
	float ht=(h-banks)/(tree*.087+.042);
	if(h<banks|| (ht<1.&&abs(fract(trees.x)-.5)<(1.-ht)*(.42+.24*fract(ht*4.)))) c=vec3(.021,.071,.121);
	return c;
}
vec3 astrolabe(vec2 p,float seed){
	vec3 gold=vec3(1.,.73,.34);
	float r=length(p);
	float a=atan(p.y,p.x);
	vec2 stars=p*57.;
	float star=hash(floor(stars));
	vec3 c=mix(vec3(.085,.132,.195),vec3(.015,.038,.105),smoothstep(.1,.55,r));
	c+=pow(star,16.)*(1.-smoothstep(.016,.131,length(fract(stars)-.5)))*gold;
	float ring=line(r-.369,.003)+line(r-.376,.001)+line(r-.334,.001)+line(r-.247,.0014);
	float ticks=line(sin(a*60.),.132)*line(r-.354,.011)+line(sin(a*12.),.08)*line(r-.35,.018);
	vec2 arc=vec2(cos(a*8.),sin(a*8.));
	float rays=line(sin(a*36.),.067)*(1.-smoothstep(.27,.34,r));
	float rose=r/(.74+.26*abs(cos(a*4.)));
	float crown=line(rose-.294,.002)+line(rose-.303,.0013);
	float gleam=line(r-.156,.003)+line(r-.143,.001)+line(r-.13,.002);
	float mark=line(r-.21,.009)*line(arc.y,.118);
	c+=gold*(ring*.76+ticks+gleam+rays*.45+crown+mark);
	vec2 q=vec2(cos(a+seed),sin(a+seed))*r;
	if(length(q)<.102) c=gold*(.92+q.y*2.);
	if(length(q-vec2(.045,.038))<.083) c=vec3(.093,.131,.21);
	float chain=line(p.x,.0012)*step(.38,abs(p.y));
	c+=gold*(chain+line(abs(p.x)+abs(abs(p.y)-.433)-.027,.0017));
	return c;
}
// Inlaid fan pattern on the salon, bar and music room canvases.
vec3 fan(vec2 p,float seed){
	vec3 foil=vec3(1.,.726,.29);
	vec3 c=vec3(.055,.081,.175);
	vec2 st=vec2(p.x*3.,p.y*4.2);
	for(int j=0;j<2;j++){
		vec2 cell=st+float(j)*.5;
		vec2 q=vec2(fract(cell.x)-.5,fract(cell.y));
		float t=hash(floor(cell)+seed);
		float r=length(q);
		if(r>.52)continue;
		float a=atan(q.y,q.x);
		float rib=sin(a*12.);
		c=mix(vec3(.053,.142,.209),vec3(.114,.384,.372),t);
		if(seed<.5)c=mix(vec3(.21,.052,.13),vec3(.44,.101,.201),t);
		c*=.77+.22*rib;
		c+=foil*(line(r-.489,.006)+line(r-.43,.003)+line(rib,.071)*.68);
	}
	vec2 q=p-vec2(0.,.04);
	float r=length(q);
	if(r<.288){
		c=vec3(.031,.092,.153);
		float a=atan(q.y,q.x);
		float petal=abs(sin(5.*a));
		c+=foil*(.62*line(r-.265,.003)+line(r-.101-petal*.112,.0039)+line(r-.071-petal*.094,.0022));
		c+=foil*(1.-smoothstep(.028,.03,r));
	}
	c+=foil*line(r-.288,.007);
	return c;
}
void fragment() {
	bool side=abs(axis.x)>.5;
	float x=side?world.z:world.x;
	vec2 p=vec2(x,(world.y-1.25)/3.);
	vec3 c;
	vec2 q=vec2((x-(side?anchor.z:anchor.x))/3.,p.y-.5);
	if(side||(!side&&abs(anchor.z-9.)<.6)) {
		c=astrolabe(q,anchor.z);
	} else if(abs(anchor.x)>5.) {
		c=fan(q,step(0.,anchor.x));
	} else {
		c=landscape(p);
	}
	vec2 edge=min(UV,vec2(1.)-UV);
	vec2 e=edge*span;
	float f=min(e.x,e.y);
	c*=.67+.34*smoothstep(-.01,.26,f);
	c+=vec3(.91,.67,.29)*(line(f-.064,.004)+.62*line(f-.091,.002));
	c*=.88+.09*hash(floor(p*310.));
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
