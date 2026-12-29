shader_type spatial;
render_mode unshaded;
uniform bool window = false;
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
// Each layer has its own apparent depth, roof profile and scales.
// The angle term is shared by adjacent panes so no seams move at the frames.
vec3 city(vec2 p,vec2 eye) {
	vec2 sky=p+eye*vec2(3.2,.35);
	float t=smoothstep(.22,1.,sky.y);
	vec3 c=mix(vec3(.58,.27,.25),vec3(.025,.055,.145),t);
	c=mix(c,vec3(.127,.22,.41),.76*(1.-abs(t-.46)*2.));
	vec2 dust=sky*vec2(1.7,13.);
	c+=.079*(noise2(dust)+noise2(dust*2.)*.43-.6);
	vec2 stars=sky*vec2(14.,42.);
	float sp=hash(floor(stars));
	c+=smoothstep(.94,1.,sp)*(.012/(.016+dot(fract(stars)-.5,fract(stars)-.5)));
	float halo=length((sky-vec2(-1.92,.817))*vec2(.325,1.));
	c+=vec3(.76,.88,1.)*(.28*exp(-halo*7.)+.39*exp(-halo*21.)+1.-smoothstep(.055,.058,halo));
	for(int i=0;i<4;i++){
		float f=float(i);
		vec2 layer=p+eye*vec2(2.42-.58*f,.28-.069*f);
		float y=layer.y;
		float tower=layer.x*(3.25-.82*f)+f*14.61;
		float id=floor(tower);
		float k=hash(vec2(id,3.+f));
		float seed=hash(vec2(id,1.+f));
		float x=fract(tower)-.5;
		float width=.372+.118*seed;
		float base=.36-.093*f+(k-.22)*(.287+.048*f);
		float needle=step(.73,seed);
		float tip=base+needle*.113;
		float terrace=floor(max(0.,y-base+.077)*36.);
		float edge=width-abs(x)-min(terrace,6.)*(.045+.03*seed);
		float windows=8.+floor((1.-k)*6.);
		float period=(73.-12.*f);
		if(needle>.5 && y>base) {
			float d=length(vec2(x*.26,y-tip));
			c+=vec3(1.,.165,.08)*(.000036/(.00004+d*d))*(.8+.2*sin(TIME*3.+id));
		}
		if(y<base&&edge>.0){
			vec3 tint=mix(vec3(.66,.88,1.),vec3(1.,.61,.29),step(.49,seed));
			float side=step(seed*.43-.12,x);
			vec3 front=mix(vec3(.13,.21,.34),vec3(.024,.043,.115),f*.31)*(.68+.42*side);
			vec2 cells=vec2((x+.5)*windows,y*period);
			float lamp=hash(floor(cells)+vec2(id*16.,f*33.));
			float floor_light=hash(vec2(id,floor(cells.y)));
			vec2 w=abs(fract(cells)-.5);
			float sill=1.-smoothstep(.17,.335,max(w.x*.94,w.y*1.14));
			float lit=step(.44+.26*floor_light,lamp);
			front+=lit*(.14+.79*lamp)*(.6+.31*side)*mix(tint,vec3(1.,.88,.59),floor_light)*(.095+sill);
			front+=vec3(.053,.081,.142)*(1.-smoothstep(.0,.13,w.x));
			float outline=1.-smoothstep(.003,.022,edge);
			float rim=1.-smoothstep(.001,.008,base-y);
			front+=tint*(rim*.43+outline*.29+step(.42,k)*(.08+.17*step(.91,floor_light))*(1.-smoothstep(.02,.09,w.y)));
			c=mix(front,vec3(.43,.34,.51),.32*(1.-f/3.));
		} else if(y>=base&&y<tip&&abs(x)<.012) {
			c=vec3(.79,.74,.53);
		}
	}
	// Narrow vertical reflections and a soft warm wash inside the glass.
	c+=vec3(.92,.56,.25)*(.028*pow(abs(cos(eye.x*12.+.8)),12.)+.037*pow(abs(cos(eye.x*12.)),23.));
	return c;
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
	if(window){
		vec3 eye=normalize(world-CAMERA_POSITION_WORLD);
		c=city(p,vec2(side?eye.z:eye.x,eye.y));
		// A repeated double flash over the garden skyline, visible to all roles.
		if (!side && anchor.z>16. && abs(anchor.x)<1.) {
			float t = mod(TIME,2.4);
			float signal_light = exp(-85.*(t-.38)*(t-.38))+exp(-85.*(t-.85)*(t-.85));
			vec2 d = vec2(p.x+.32*eye.x-.58,world.y-2.32+.15*eye.y);
			float bulb = .0013/(dot(d,d)+.00074);
			float flare = exp(-abs(d.y)*225.-abs(d.x)*12.);
			c += vec3(.38,1.,.84)*(.13+signal_light)*(bulb+flare);
		}
		vec2 edge=min(UV,vec2(1.)-UV);
		c*=.79+.21*smoothstep(.0,.035,min(edge.x,edge.y));
	} else {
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
	}
	ALBEDO=OUTPUT_IS_SRGB?c:pow(c,vec3(2.2));
}
