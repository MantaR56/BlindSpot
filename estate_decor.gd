extends RefCounted

# Everything except the small number of local lights and room signs joins
# the estate's shared batches. Dimensions and anchors are in metres.
const BLACK := "111421"
const TEAL := "17534f"
const RUBY := "8b2945"
const GREEN := ["0b4942","378560","609c5c","207057"]

static func shade(h,x:float,z:float,w:float,d:float) -> void:
	h.instance(Vector3(x,.019,z),Vector3(w,1,d),"shade",Basis.IDENTITY,"shade")

static func drum(h,at:Vector3,w:float,y:float,dye:String,shape:="round") -> void:
	h.instance(at,Vector3(w,y,w),dye,Basis.IDENTITY,shape)

static func lamp(h,at:Vector3,tint:String,energy:float,radius:float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(tint)
	l.light_energy = energy
	l.omni_range = radius
	l.omni_attenuation = .85
	l.light_specular = .45
	l.shadow_enabled = false
	h.add_child(l)

static func panel(h,p:Vector3,w:float,angle:float,art:String) -> void:
	var f := Vector3.BACK.rotated(Vector3.UP,angle)
	var right := Vector3.RIGHT.rotated(Vector3.UP,angle)
	h.box(p,Vector3(w,3.15,.095),h.BRASS,angle)
	h.box(p+f*.054,Vector3(w-.065,3.085,.033),BLACK,angle)
	h.box(p+f*.078,Vector3(w-.18,2.978,.027),art,angle)
	if art=="sky":
		for dx in [-.28,0,.28]:
			h.box(p+f*.12+right*w*dx,Vector3(.034,3.03,.076),BLACK,angle)
		for y in [-.99,1.05]:
			h.box(p+f*.12+Vector3.UP*y,Vector3(w,.044,.068),BLACK,angle)
		h.box(p+f*.063-Vector3.UP*1.595,Vector3(w+.06,.106,.28),"stone",angle)
	else:
		h.box(p-Vector3.UP*1.73+f*.068,Vector3(.46,.104,.047),h.BRASS,angle)

static func pendant(h,x:float,z:float) -> void:
	for row in [[4.92,1.8,.12,h.WALNUT],[4.85,1.62,.036,h.BRASS],[4.66,.08,.56,h.BRASS],[4.52,1.17,.085,h.BRASS],[4.39,.96,.2,h.GLOW],[4.255,.82,.075,h.BRASS],[4.14,.64,.19,h.GLOW],[4.01,.44,.07,h.BRASS],[3.93,.19,.12,h.GLOW]]:
		drum(h,Vector3(x,row[0],z),row[1],row[2],row[3])
	for i in 12:
		var r := TAU*i/12
		h.box(Vector3(x+.49*sin(r),4.39,z+.49*cos(r)),Vector3(.04,.21,.046),h.BRASS,r)

static func palm(h,x:float,z:float,sz:=1.0) -> void:
	var base := Vector3(x,0,z)
	shade(h,x,z,1.66*sz,1.55*sz)
	h.solid(base+Vector3.UP*sz*.4,Vector3(.55,.8,.55)*sz)
	drum(h,base+Vector3.UP*.43*sz,.74*sz,.86*sz,"malachite","vase")
	for y in [.08,.66,.85]:
		drum(h,base+Vector3.UP*y*sz,(.55+y*.25)*sz,.059*sz,h.BRASS)
	for i in 15:
		var spin := i*2.4+x+z
		var tilt := .28+.2*(i%6)
		var length := (1.66-.13*(i%6))*sz
		var rot := Basis(Vector3.UP,spin)*Basis(Vector3.RIGHT,tilt)
		var p := base+Vector3.UP*.78*sz
		var axis := rot.y
		h.instance(p+axis*length*.52,Vector3(.023*sz,length,.02*sz),GREEN[i%4],rot)
		h.instance(p+axis*length*.74,Vector3(.30*sz,length*.85,.09*sz),GREEN[i%4],rot,"leaf")

static func portal(h,x:float,z:float,width:float,title:String,side:=false) -> void:
	var angle := PI*.5 if side else 0.
	var along := Vector3.RIGHT.rotated(Vector3.UP,angle)
	var p := Vector3(x,0,z)
	h.box(p+Vector3.UP*4,Vector3(width,2,.29),h.INK,angle)
	h.solid(p+Vector3.UP*4,Vector3(.29,2,width) if side else Vector3(width,2,.29),8)
	for s in [-1,1]:
		var edge:Vector3 = p+along*(width*.5*s)
		h.box(edge+Vector3.UP*2.5,Vector3(.24,5,.37),"mahogany",angle)
		h.box(edge+Vector3.UP*2.5,Vector3(.07,5,.414),h.BRASS,angle)
		for y in [.2,2.93,4.52]:
			h.box(edge+Vector3.UP*y,Vector3(.37,.105,.48),h.BRASS,angle)
	for y in [3.04,3.94,4.52]:
		h.box(p+Vector3.UP*y,Vector3(width,.05,.355),h.BRASS,angle)
	for i in 7:
		h.box(p+Vector3.UP*4.23+along*(i-3)*.131,Vector3(.055,.386-.09*absf(i-3),.32),h.BRASS,angle)
	if side:
		var s := signf(x)
		h.sign_at("САЛОН" if x<0 else "МУЗЫКА",p+Vector3.UP*3.49-Vector3.RIGHT*.166*s,-PI*.5*s)
		h.sign_at("ЗИМНИЙ САД",p+Vector3.UP*3.49+Vector3.RIGHT*.166*s,PI*.5*s)
	else:
		h.sign_at(title,p+Vector3(0,3.49,-.166),PI)
		h.sign_at("ГАЛЕРЕЯ" if absf(x)<6 else ("БАР" if x<0 else "БИБЛИОТЕКА"),p+Vector3(0,3.49,.166))

static func fountain(h) -> void:
	var center := Vector3(0,0,13)
	shade(h,0,13,4.53,4.53)
	h.solid(center+Vector3.UP*.35,Vector3(2.34,.7,2.34))
	h.solid(center+Vector3.UP*1.13,Vector3(1.05,1.58,1.05),8)
	for row in [[.08,2.69,.16,"stone"],[.192,2.54,.064,h.BRASS],[.345,2.36,.27,"malachite"],[.492,2.47,.05,h.BRASS],[.53,2.22,.048,"water"],[.77,.51,.51,"stone"],[.95,.73,.11,h.BRASS],[1.09,1.32,.22,"malachite"],[1.23,1.35,.052,h.BRASS],[1.263,1.21,.028,"water"],[1.49,.3,.45,"stone"],[1.72,.74,.15,h.BRASS],[1.805,.63,.03,"water"]]:
		drum(h,center+Vector3.UP*row[0],row[1],row[2],row[3])
	for i in 12:
		var r := TAU*i/12
		h.box(center+Vector3(.69*sin(r),.87,.69*cos(r)),Vector3(.046,.76,.045),"stream",r)
		h.box(center+Vector3(.38*sin(r),1.52,.38*cos(r)),Vector3(.027,.56,.025),"stream",r)
		h.box(center+Vector3(1.152*sin(r),.342,1.152*cos(r)),Vector3(.081,.28,.053),h.BRASS,r)
	drum(h,center+Vector3.UP*1.92,.25,.25,h.GLOW,"leaf")
	lamp(h,center+Vector3.UP*2.22,"82fff7",1.3,4.0)
	for i in 6:
		h.spot(Vector2(0,13)+Vector2.from_angle(i*TAU/6)*2.25,Vector2(0,13),"inspect")

static func music(h) -> void:
	shade(h,9.5,16.3,4.57,2.55)
	shade(h,9.5,15.2,2.22,1.5)
	# Upright piano, open keyboard, music stand and buttoned bench.
	h.solid(Vector3(9.5,.75,16.3),Vector3(2.75,1.50,1.06))
	h.solid(Vector3(9.5,.26,15.21),Vector3(1.19,.52,.52))
	for row in [[.83,16.48,2.6,1.6,.59,BLACK],[1.68,16.47,2.73,.085,.67,h.BRASS],[1.76,16.47,2.8,.098,.71,BLACK],[.83,16.,2.52,.17,.48,BLACK],[.8,15.78,2.55,.026,.067,h.BRASS],[1.186,16.155,1.22,.38,.085,"mahogany"],[.51,15.21,1.19,.13,.52,RUBY],[.42,15.21,1.18,.06,.5,h.BRASS]]:
		h.box(Vector3(9.5,row[0],row[1]),Vector3(row[2],row[3],row[4]),row[5])
	for i in 35:
		var x := 8.48+i*.06
		h.box(Vector3(x,.937,15.939),Vector3(.056,.05,.305),h.CREAM)
		if i%7 in [0,1,3,4,5]:
			h.box(Vector3(x+.03,.979,16.015),Vector3(.04,.045,.195),BLACK)
	for s in [-1,1]:
		h.box(Vector3(9.5+s*1.18,.516,15.938),Vector3(.151,.995,.32),BLACK)
		h.box(Vector3(9.5+s*1.18,.15,15.938),Vector3(.178,.061,.356),h.BRASS)
		h.box(Vector3(9.5+s*.22,1.223,16.1),Vector3(.431,.341,.036),h.CREAM)
		for j in 6:
			h.box(Vector3(9.5+s*.22,1.32-j*.045,16.072),Vector3(.32,.009,.012),BLACK)
		for sz in [-1,1]:
			h.box(Vector3(9.5+s*.497,.21,15.21+.171*sz),Vector3(.081,.42,.081),BLACK)
	h.spot(Vector2(9.5,14.4),Vector2(9.5,16.3),"inspect")
	h.salon(10,11.44)

static func lounge(h) -> void:
	shade(h,-9.5,16.15,6.20,2.47)
	shade(h,-9.5,14.32,2.29,2.19)
	h.solid(Vector3(-9.5,.59,16.15),Vector3(3.83,1.17,1.18))
	h.box(Vector3(-9.5,.365,16.15),Vector3(3.83,.52,1.18),"mahogany")
	h.box(Vector3(-9.5,.36,16.15),Vector3(3.85,.049,1.21),h.BRASS)
	h.box(Vector3(-9.5,.86,16.575),Vector3(3.8,.89,.31),RUBY)
	for i in 10:
		var x := -11.12+i*.36
		h.box(Vector3(x,.944,16.385),Vector3(.345,.689,.21),RUBY)
		drum(h,Vector3(x,.953,16.278),.063,.061,h.BRASS,"leaf")
	for x in [-10.58,-9.5,-8.42]:
		h.box(Vector3(x,.614,15.96),Vector3(1.062,.204,.809),RUBY)
	for x in [-11.27,-7.73]:
		h.box(Vector3(x,.807,16.095),Vector3(.27,.441,1.09),RUBY)
	var table := Vector3(-9.5,0,14.32)
	h.solid(table+Vector3.UP*.293,Vector3(1.24,.586,1.24))
	for row in [[.08,.82,.09,h.BRASS],[.28,.181,.512,h.BRASS],[.54,1.25,.1,"stone"]]:
		drum(h,table+Vector3.UP*row[0],row[1],row[2],row[3])
	for j in 3:
		drum(h,table+Vector3(.19*j-.17,.672,.05*(j%2)),.119,.174,h.GLOW,"vase")
	h.salon(-9.5,11.26)
	h.spot(Vector2(-10.92,14.11),Vector2(-9.5,14.32),"drink")
	h.spot(Vector2(-8.08,14.11),Vector2(-9.5,14.32),"drink")

static func cabinet(h,x:float,z:float,bottles:bool) -> void:
	var face := -signf(z)
	h.box(Vector3(x,2.77,z),Vector3(1.49,3.21,.075),"mahogany")
	h.solid(Vector3(x,2.77,z+face*.097),Vector3(1.49,3.21,.24),8)
	for dx in [-.73,.73]:
		h.box(Vector3(x+dx,2.77,z+.097*face),Vector3(.065,3.26,.24),h.BRASS)
	for row in 6:
		var y := 1.214+row*.622
		h.box(Vector3(x,y,z+.098*face),Vector3(1.49,.067,.25),"mahogany")
		h.box(Vector3(x,y,z+.222*face),Vector3(1.49,.028,.012),h.BRASS)
		if row==5: continue
		var palette := ["195255","ab4743",h.INK,"bf7747",RUBY]
		if bottles:
			for i in 5:
				var p := Vector3(x-.51+i*.253,y+.035,z+face*.132)
				var item:String = palette[(row*3+i*2)%palette.size()]
				drum(h,p+Vector3.UP*.15,.135,.30,item)
				drum(h,p+Vector3.UP*.374,.067,.15,item)
				drum(h,p+Vector3.UP*.45,.072,.036,h.BRASS)
				drum(h,p+Vector3.UP*.17,.14,.12,h.CREAM)
		else:
			for i in 8:
				var height := .38+float((i*3+row*2)%6)*.024
				var p := Vector3(x-.597+i*.17,y+.035,z+face*.13)
				h.box(p+Vector3.UP*height*.5,Vector3(.155,height,.167),palette[(row*row+i+int(x))%5])
				for sy in [.12,height-.07]:
					h.box(p+Vector3.UP*sy,Vector3(.158,.024,.174),h.BRASS)

static func setup(h) -> void:
	# Axes line up with the existing three wings. New openings leave both
	# social hubs and the original station approaches fully accessible.
	h.wall(0,9,4.2,.24)
	for s in [-1,1]:
		h.wall(s*6.55,9,2.9,.24)
		h.wall(s*12,9,2,.24)
		portal(h,s*3.6,9,3,"ЗИМНИЙ САД")
		portal(h,s*9.5,9,3,"САЛОН" if s<0 else "МУЗЫКА")
		var finish := "wine_silk" if s<0 else "blue_silk"
		h.wall(s*13,13,.24,8,finish)
		h.wall(s*9.5,17,7,.24,finish)
		for z in [10.25,15.75]:
			h.wall(s*6,z,.26,2.5,finish)
			panel(h,Vector3(s*5.82,2.77,z),1.91,-s*PI/2,"vista")
		portal(h,s*6,13,3,"",true)
		for z in [11,15]:
			panel(h,Vector3(s*12.83,2.77,z),3.49,-s*PI/2,"sky")
		panel(h,Vector3(s*9.5,2.77,16.82),4.16,PI,"vista")
		for x in [6.985,11.93]:
			palm(h,s*x,16.06,.98)
		palm(h,s*4.94,15.92,1.18)
		palm(h,s*1.45,16.07,.91)
		palm(h,s*5.11,9.86,.82)
		palm(h,s*5.12,-6.84,.85)
		palm(h,s*5.08,7.86,.79)
		h.salon(s*3.81,13.66)
		for i in 2:
			h.box(Vector3(s*9.5,.008+i*.005,13),Vector3(5.52-i*.083,.004,6.76-i*.083),h.BRASS if i==0 else "runner")
		pendant(h,9.5*s,13)
		pendant(h,3.47*s,13)
		for z in [-6,-2,2,6]:
			h.box(Vector3(s*12.748,.59,z),Vector3(.075,.57,3.6),"mahogany")
		for z in [-5.62,5.62]:
			panel(h,Vector3(s*5.765,2.77,z),3.53,-s*PI/2,"vista")
			panel(h,Vector3(s*6.235,2.77,z),3.53,s*PI/2,"vista")
	h.wall(0,17,12,.24,"blue_silk")
	for x in [-4,0,4]:
		panel(h,Vector3(x,2.77,16.825),3.95,PI,"sky")
	panel(h,Vector3(0,2.77,8.83),3.65,PI,"vista")
	panel(h,Vector3(0,2.77,9.17),3.65,0,"vista")
	for x in [-9.5,0,9.5]:
		for z in [-8.32,-2.61,2.61,8.32,9.7,16.34]:
			h.box(Vector3(x,4.925,z),Vector3(6.11 if x else 11.48,.135,.158),"mahogany")
			h.box(Vector3(x,4.85,z),Vector3(6.11 if x else 11.48,.045,.072),h.BRASS)
		for side in [-1,1]:
			var edge:float = x+side*(2.99 if x else 5.67)
			h.box(Vector3(edge,4.915,4),Vector3(.18,.15,24.76),"mahogany")
			h.box(Vector3(edge,4.828,4),Vector3(.044,.045,24.76),h.BRASS)
	for p in h.tables:
		var width := 1.29 if p.x==0 else 3.25
		shade(h,p.x,p.y,width*1.72,2.62)
		h.box(Vector3(p.x,1.145,p.y),Vector3(width,.059,1.244),"malachite")
		for side in [-1,1]:
			for s in [-1,1]:
				h.box(Vector3(p.x+side*(width*.5-.146),.59,p.y+s*.611),Vector3(.051,.87,.043),h.BRASS)
		lamp(h,Vector3(p.x,3.72,p.y),"ffdda4",.98,5.62)
	lamp(h,Vector3(-9.5,3.65,13.8),"ffa160",1.17,5.42)
	lamp(h,Vector3(9.5,3.65,13.8),"ffbe76",1.03,5.42)
	for x in [7.03,11.88]:
		cabinet(h,x,8.805,false)
		cabinet(h,-x,-8.805,true)
	fountain(h)
	music(h)
	lounge(h)
