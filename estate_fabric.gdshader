shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Fixed world scale keeps motifs continuous across differently sized panels.
uniform vec3 dye : source_color;
uniform int kind = 0;
varying vec3 world;
varying vec3 axis;

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p) {
	vec2 f = fract(p);
	p = floor(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(p),hash(p+vec2(1.,0.)),f.x),
	           mix(hash(p+vec2(0.,1.)),hash(p+1.),f.x),f.y);
}
float stroke(float t,float w) {
	float px = max(.0001,fwidth(t)*.55);
	return 1.0 - smoothstep(w-px,w+px,abs(t));
}
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = normalize((MODEL_NORMAL_MATRIX*NORMAL));
}
void fragment() {
	vec2 p = world.xz;
	vec3 c = dye;
	float r = .6;
	float shine = 0.;
	vec3 gold = vec3(.90,.64,.31);
	if (!OUTPUT_IS_SRGB) { gold = pow(gold,vec3(2.2)); }
	if (kind==0) {
		// Inlaid parquet squares with alternating grain and bevel seams.
		vec2 block = floor(p);
		vec2 st = fract(p);
		if (mod(block.x+block.y,2.)<.5) { st=st.yx; }
		vec2 board = vec2(st.x,st.y*5.);
		float offset = hash(block*7.+floor(board));
		float knots = noise2(st*vec2(4.,8.)+offset*11.);
		float grain = noise2(st*vec2(4.,122.)+knots*4.);
		vec2 edge = .5-abs(fract(board)-.5);
		c *= .70 + .33*offset + .19*grain + .10*knots;
		c *= 1.-.40*stroke(min(edge.x,edge.y*.2),.004);
		r=.35+grain*.16;
	} else if (kind==1) {
		// Woven runner with offset four-petal medallions and a braid.
		vec2 st=p*2.15;
		st = vec2(st.x+st.y,st.x-st.y)*.5;
		vec2 tile=fract(st)-.5;
		float dist=abs(tile.x)+abs(tile.y);
		float seams=stroke(dist-.5,.015);
		float petals=stroke(length(abs(tile)-vec2(.13))-.132,.014);
		float brocade=stroke(dist-.105,.035);
		c*= .94 + .075*hash(floor(p*320.));
		c=mix(c,gold,.12*seams+.17*petals+.23*brocade);
		vec2 edge=min(UV,vec2(1.)-UV);
		float border=min(edge.x*8.,edge.y*11.);
		float twist=.022*sin((p.x+p.y)*31.);
		float band=stroke(border-.12,.015)+stroke(abs(border-.23)-abs(twist),.011)+stroke(border-.33,.008);
		c=mix(c,gold,min(1.,band)*.73);
		r=.95;
	} else if (kind==2) {
		// Overlapping scalloped fans on silk wallpaper.
		float x=abs(axis.x)>.5 ? world.z:world.x;
		vec2 st=vec2(x,world.y)*1.62;
		vec2 a = fract(st)-.5;
		vec2 b = fract(st+.5)-.5;
		vec2 q = dot(a,a)<dot(b,b)?a:b;
		float radial = length(q);
		float rays = abs(sin(atan(q.y,q.x)*8.));
		float petal=stroke(radial-.328,.009)+stroke(radial-.29,.006);
		petal+=stroke(rays,.10)*smoothstep(.06,.12,radial)*(1.-smoothstep(.26,.28,radial));
		c*=.86+noise2(st*16.)*.08+smoothstep(.03,1.3,world.y)*.14;
		c=mix(c,gold,petal*.17+stroke(radial,.038)*.32);
		r=.7;
	} else if (kind==3) {
		// Green veined marble, with brass joints.
		float swirl = noise2(p*.57)+.45*noise2(p*1.6)+.14*noise2(p*5.)+.035*noise2(p*18.);
		float vein = abs(sin(p.x*.9+p.y+swirl*6.));
		c *= .79+.29*swirl;
		c=mix(c,gold,.29*(1.-smoothstep(.0,.13,vein))+.13*(1.-smoothstep(.05,.46,vein)));
		vec2 tile=.5-abs(fract(p*.68)-.5);
		c=mix(c,gold,stroke(min(tile.x,tile.y),.004)*.85);
		r=.27;
	} else if (kind==4) {
		// Quarter-sawn wood on fixtures.
		vec2 st=vec2(world.x+world.z,world.y);
		if(abs(axis.y)>.6){st=p;}
		float wave = noise2(st*vec2(2.,6.));
		c *= .75+.27*noise2(st*vec2(2.,47.)+vec2(0.,wave*2.5))+.17*wave;
		r=.4;
	} else if (kind==5) {
		// Water catches highlights in short circular ripples.
		vec2 delta = world.xz-vec2(0.,13.);
		float ring=sin(length(delta)*30.-TIME*3.+noise2(delta*12.));
		c+=vec3(.06,.15,.13)*ring;
		shine=.18;
		r=.16;
	} else {
		// Moving highlights run downward at staggered phases.
		float flow=(world.y+TIME*1.21)*7.;
		float glint=noise2(vec2((world.x-world.z)*26.,flow));
		c=mix(c,vec3(.74,1.,1.),smoothstep(.52,.96,glint));
		shine=.21;
		r=.13;
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = .31;
	EMISSION = c*shine;
}
