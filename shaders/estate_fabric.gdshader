shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Fixed world scale keeps motifs continuous across differently sized panels.
uniform vec3 dye : source_color;
uniform int kind = 0;
uniform bool outdoor = false;
varying vec3 world;
varying vec3 axis;
varying vec2 span;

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
	span = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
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
		// The terrace uses long ship-deck planks instead of ballroom parquet.
		vec2 block = floor(p);
		vec2 st = fract(p);
		if (mod(block.x+block.y,2.)<.5) { st=st.yx; }
		vec2 board = vec2(st.x,st.y*5.);
		if(outdoor){
			board=vec2(p.y*.35+.5*mod(floor(p.x*4.),2.),p.x*4.);
			st=fract(board);
			block=floor(board);
		}
		float offset = hash(block*7.+floor(board));
		float knots = noise2(st*vec2(4.,8.)+offset*11.);
		float grain = noise2(st*vec2(4.,122.)+knots*4.);
		vec2 edge = .5-abs(fract(board)-.5);
		c *= .70 + .33*offset + .19*grain + .10*knots;
		c *= 1.-.40*stroke(min(edge.x,edge.y*.2),.004);
		if(outdoor){
			float pin=length(vec2(edge.x*2.85-.059,edge.y*.25-.041));
			c=mix(c,gold,.57*stroke(pin,.008));
			c*=vec3(.95,.94,1.01);
		}
		r=.35+grain*.16;
	} else if (kind==1) {
		// Tufted velvet medallions. Border widths use metres on all five carpets.
		vec2 local=(UV-.5)*span;
		vec2 edge=min(UV,vec2(1.)-UV)*span;
		float border=min(edge.x,edge.y);
		float u=edge.x<edge.y ? local.y:local.x;
		float thread=hash(floor(p*310.));
		float warp=noise2(p*vec2(8.,89.));
		vec2 tile=fract((local+.56)/1.12)-.5;
		float a=atan(tile.y,tile.x);
		float radial=length(tile);
		float petal=.123+.148*abs(sin(a*4.));
		float f=stroke(radial-petal,.006)+stroke(radial-petal*.79,.008)*.61;
		float braid=stroke(abs(tile.x)+abs(tile.y)-.5,.008);
		float loop=stroke(length(abs(tile)-.31)-.168,.008);
		float diamond=stroke(abs(abs(tile.x)+abs(tile.y)-.442),.004);
		float rosette=stroke(radial-.051,.007)+stroke(radial,.027);
		float i=step(.274,radial)*.12;
		c*=.77+i+.144*thread+.112*warp+.093*noise2(p*2.);
		c=mix(c,gold,.159*f+.131*braid+.074*loop+.207*rosette+.09*diamond);
		float guard=stroke(border-.07,.014)+stroke(border-.12,.006)+stroke(border-.403,.009)+stroke(border-.449,.019);
		float band=stroke(border-.262,.096);
		float inset=abs(fract(u*3.1)-.5)*.24+abs(border-.262);
		float knot=stroke(inset-.09,.009)+stroke(inset-.041,.014);
		float vine=stroke(abs(border-.262)-.082*abs(sin(u*9.739)),.009);
		c=mix(c,vec3(.11,.03,.095),.61*band);
		c=mix(c,gold,min(.86,.64*guard+(.48*knot+.42*vine)*band));
		float medallion=length(local);
		if(medallion<1.38){
			a=atan(local.y,local.x);
			float ray=abs(cos(a*8.));
			float peak=abs(sin(a*16.));
			float rings=stroke(medallion-1.22,.013)+stroke(medallion-1.18,.007)+stroke(medallion-.42,.018);
			float plume=stroke(medallion-.6-ray*.46,.014)+stroke(medallion-.543-ray*.43,.01);
			float crest=stroke(medallion-.176-peak*.15,.012)+stroke(medallion,.107);
			c=mix(c,gold,.42*rings+.4*plume+.39*crest);
		}
		r=.9;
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
		float gradient=clamp(min(world.y-1.03,4.58-world.y),0.,1.);
		c*=.58+noise2(st*16.)*.08+gradient*.39;
		shine=.14;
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
		vec3 reflection=reflect(normalize(world-CAMERA_POSITION_WORLD),axis);
		vec2 ceil=p+reflection.xz*4.3/max(.09,reflection.y);
		vec2 repeat_lights=fract(ceil/vec2(5.,5.42)+.5)-.5;
		float blur=1.-smoothstep(.0,.276,length(repeat_lights));
		c+=gold*.149*blur*pow(1.-abs(reflection.y),.56);
		c+=gold*.09*stroke(abs(reflection.x)-.76,.11);
		r=.231;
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
	} else if (kind==6) {
		// Moving highlights run downward at staggered phases.
		float flow=(world.y+TIME*1.21)*7.;
		float glint=noise2(vec2((world.x-world.z)*26.,flow));
		c=mix(c,vec3(.74,1.,1.),smoothstep(.52,.96,glint));
		shine=.21;
		r=.13;
	} else if(kind==7) {
		// Star-patterned painted ceiling in the recessed bays.
		vec2 tile=fract(p*.86)-.5;
		float t=length(tile);
		float d=abs(tile.x)+abs(tile.y);
		float a=atan(tile.y,tile.x);
		float rosette=stroke(t-.066-.074*abs(sin(a*4.)),.009)+stroke(t,.035);
		float braid=stroke(d-.5,.007)+stroke(d-.449,.003);
		c=mix(c,gold,.15*rosette+.073*braid);
		shine=.53;
		r=.83;
	} else {
		// Raised panel wainscoting. Strips remain aligned around door bays.
		float x=abs(axis.x)>.5 ? world.z:world.x;
		float y=world.y;
		float d=min((.5-abs(fract(x*.83)-.5))/.83,.408-abs(y-.58));
		float edge=smoothstep(.011,.02,d)-smoothstep(.039,.071,d);
		float bevel=smoothstep(.094,.103,d)-smoothstep(.104,.145,d);
		float warp=noise2(vec2(x*3.6,y*6.));
		float grain=noise2(vec2(x*109.+warp*2.7,y*2.7));
		c*=.45+.22*warp+.25*grain+.39*edge+.41*bevel;
		c=mix(c,gold,.46*stroke(d-.073,.007));
		shine=.091;
		r=.35;
	}
	if(axis.y>.8 && world.y<.03){
		if(outdoor) {
			vec3 reflected = reflect(normalize(world-CAMERA_POSITION_WORLD),axis);
			float beam=pow(max(0.,dot(reflected,normalize(vec3(.4,.16,1.)))),15.);
			// A soft path of sunlight, broken up by the deck grain.
			c+=gold*beam*(.09+.13*noise2(p*vec2(23.,3.)));
		} else {
			vec2 lamp=vec2(abs(p.x)-9.5,p.y-5.*round(p.y*.2));
			lamp.x=min(abs(lamp.x),abs(p.x));
			float pool=exp(-dot(lamp,lamp)*.19);
			float edge=min(abs(13.-abs(p.x)),min(abs(p.y+9.),abs(17.-p.y)));
			float inner=abs(abs(p.x)-6.);
			if((abs(p.y)>2.3 && p.y<11.5)||p.y>14.5) edge=min(edge,inner);
			c*=.77+.22*pool+.11*(1.-exp(-edge*3.));
			c*=1.-.44*exp(-edge*5.);
			float x=13.-abs(p.x);
			float pane=mod(p.y-.34*x,4.)-2.;
			float shafts=(1.-smoothstep(1.44,1.8,abs(pane)))*smoothstep(.0,.11,abs(pane))*exp(-x*.31);
			c+=vec3(.035,.09,.16)*shafts;
		}
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = .31;
	EMISSION = c*shine;
}
