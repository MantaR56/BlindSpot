extends RefCounted

# Architectural ornaments. Repeated elements use shared meshes and materials.
const MIDNIGHT := "101726"
const AMBER := "f7bc6c"
const BRONZE := "694121"
const TRIM = preload("res://shaders/estate_trim.gdshader")
const GLASS := ["crystal","cove","curtain","ice"]

static func trim(mode:int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TRIM
	mat.set_shader_parameter("mode",mode)
	return mat

static func cylinder(h,base:Vector3,w:float,tall:float,color:String) -> void:
	h.instance(base,Vector3(w,tall,w),color,Basis.IDENTITY,"round")

static func pendant(h,x:float,z:float) -> void:
	# The crown and faceted tiers stop above the maximum playing camera height.
	var p := Vector3(x,0,z)
	for row in [[4.94,2.46,.092,"mahogany"],[4.88,2.21,.04,h.BRASS],[4.834,1.97,.048,MIDNIGHT],[4.795,1.84,.021,"cove"],[4.766,1.74,.06,MIDNIGHT],[4.69,.13,.21,h.BRASS],[4.61,.38,.087,h.BRASS],[4.49,1.43,.052,h.BRASS],[4.424,1.25,.103,"cove"],[4.31,1.02,.051,h.BRASS],[4.23,.83,.132,"cove"],[4.12,.55,.055,h.BRASS],[4.07,.42,.061,"crystal"],[3.99,.18,.097,h.BRASS]]:
		cylinder(h,p+Vector3.UP*row[0],row[1],row[2],row[3])
	# Crown chains and a graduated fringe of cut glass, suspended above the field of view.
	for i in 12:
		var a := i*TAU/12
		var out := Vector3(sin(a),0,cos(a))
		for j in 7:
			var k := j/6.
			var pos := p+out*(.29+k*.64)+Vector3.UP*(4.68-.24*sin(k*PI*.72))
			h.instance(pos,Vector3(.061,.081,.061),h.BRASS if j%2==0 else "ice",Basis.IDENTITY,"leaf")
		var end := p+out*.93
		cylinder(h,end+Vector3.UP*4.39,.084,.144,h.BRASS)
		h.instance(end+Vector3.UP*4.205,Vector3(.079,.287,.079),"crystal",Basis(Vector3.UP,a+PI*.25))
		h.instance(end+Vector3.UP*4.02,Vector3(.097,.126,.097),"ice",Basis.IDENTITY,"leaf")
	for tier in 3:
		var radius := .69-tier*.214
		var rings := 24-tier*6
		for i in rings:
			var a := i*TAU/rings
			var edge := p+Vector3(sin(a),0,cos(a))*radius
			var top := 4.494-tier*.164
			var height := .231-tier*.044+.065*(i%2)
			if tier==0 and i%3==0:
				h.instance(p+Vector3(sin(a)*.35,4.564,cos(a)*.35),Vector3(.026,.029,.714),h.BRASS,Basis(Vector3.UP,a)*Basis(Vector3.RIGHT,.192))
			h.box(edge+Vector3.UP*(top-height*.5),Vector3(.093,height,.092),"crystal",a)
			h.box(edge+Vector3.UP*(top-height),Vector3(.099,.022,.097),h.BRASS,a)
			if i%2:
				h.instance(edge+Vector3.UP*(top-height-.044),Vector3(.065,.106,.065),"ice",Basis.IDENTITY,"leaf")

# A leaf has a curved stem, a folded rib, pointed tip and a two-sided blade.
static func blade() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var t:=i/8.0
		var w:=pow(maxf(0.,sin(t*PI)),.72)*(.25+.32*t)
		var arc:=.47*t*t
		for j in 3:
			st.set_uv(Vector2(j*.5,t))
			st.add_vertex(Vector3((j-1)*w,t-.21*t*t,arc+(.164*w if j==1 else 0.)))
		if i==0: continue
		var idx:=i*3
		for j in 2:
			for k in [0,-3,-2,0,-2,1,-2,-3,0,1,-2,0]:
				st.add_index(idx+j+k)
	st.generate_normals()
	return st.commit()

# A pleated velvet curtain falls in curves from a brass rail.
static func drape() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var t:=i/17.0
		var a:=.93-1.6*pow(maxf(0.,t-.32),2.)
		for j in 26:
			var u:=j/25.0
			var pinch:=smoothstep(.30,.99,t)
			var width:=.28+.51*pinch+.12*cos(t*TAU*1.6)
			var z:=sin(u*31.41)*(.118+.06*cos(t*TAU))+.04*a
			st.set_uv(Vector2(u,t))
			st.add_vertex(Vector3((u-.5)*width+.06*t,t,z))
			if i>0 and j>0:
				var idx:=i*26+j
				for k in [-27,0,-26,0,-27,-1]:
					st.add_index(idx+k)
	st.generate_normals()
	return st.commit()

static func frame(h,p:Vector3,w:float,angle:float,window:bool) -> void:
	var right:=Vector3.RIGHT.rotated(Vector3.UP,angle)
	var f:=Vector3.BACK.rotated(Vector3.UP,angle)
	for s in [-1,1]:
		var edge:Vector3=p+f*.115+right*(w*.5-.035)*s
		h.box(edge,Vector3(.075,3.16,.101),"mahogany",angle)
		h.box(edge+f*.054,Vector3(.029,3.19,.014),h.BRASS,angle)
		h.box(p+f*.14+Vector3.UP*(1.564*s),Vector3(w+.065,.041,.045),h.BRASS,angle)
		if window:
			for y in [-.94,.97]:
				h.instance(edge-right*s*.187+Vector3.UP*y,Vector3(.024,.55,.035),h.BRASS,Basis(Vector3.UP,angle)*Basis(Vector3.BACK,-signf(y)*s*.79))
			if absf(p.x)>10:
				h.instance(edge+f*.136-right*s*.038-Vector3.UP*2.52,Vector3(.65,4.235,.451),"curtain",Basis(Vector3.UP,angle),"drape")
				h.box(edge+f*.217-Vector3.UP*1.16,Vector3(.178,.072,.036),h.BRASS,angle)
		else:
			for y in [-1.492,1.492]:
				h.instance(edge+Vector3.UP*y+f*.064,Vector3(.14,.14,.04),h.BRASS,Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI/4))
	if window:
		h.box(p+f*.154+Vector3.UP*1.659,Vector3(w+.081,.089,.148),"mahogany",angle)
		h.box(p+f*.236+Vector3.UP*1.637,Vector3(w+.115,.023,.028),h.BRASS,angle)
	else:
		h.box(p+f*.144+Vector3.UP*1.587,Vector3(w*.49,.072,.182),"mahogany",angle)
		h.box(p+f*.19+Vector3.UP*1.543,Vector3(w*.47,.019,.082),"cove",angle)

static func sconce(h,x:float,z:float,angle:float) -> void:
	h.building_side = h.exterior(Vector3(x,0,z))
	var right:=Vector3.RIGHT.rotated(Vector3.UP,angle)
	var f:=Vector3.BACK.rotated(Vector3.UP,angle)
	var p:=Vector3(x,2.65,z)
	h.box(p,Vector3(.24,1.033,.057),MIDNIGHT,angle)
	for i in 5:
		var a:=p+f*.074+right*(i-2)*.079
		var ht:=.781-.17*absf(i-2)
		h.box(a,Vector3(.066,ht,.112),"crystal",angle)
		h.box(a+Vector3.UP*ht*.5,Vector3(.072,.041,.126),h.BRASS,angle)
		h.box(a-Vector3.UP*ht*.5,Vector3(.072,.041,.126),h.BRASS,angle)
	for y in [-.49,.49]:
		h.instance(p+Vector3.UP*y+f*.061,Vector3(.152,.152,.073),h.BRASS,Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI/4))
	h.building_side = 1

static func pilaster(h,x:float,z:float,angle:float) -> void:
	var f:=Vector3.BACK.rotated(Vector3.UP,angle)
	var right:=Vector3.RIGHT.rotated(Vector3.UP,angle)
	var p:=Vector3(x,0,z)
	h.box(p+Vector3.UP*2.43,Vector3(.398,4.86,.194),"mahogany",angle)
	for i in 5:
		h.box(p+Vector3.UP*2.42+right*(i-2)*.076+f*.103,Vector3(.041,3.76,.04),BRONZE if i%2==1 else h.BRASS,angle)
	for r in [[.183,.493,.366,.248,MIDNIGHT],[.366,.53,.066,.274,h.BRASS],[.461,.445,.13,.235,BRONZE],[4.241,.45,.048,.221,h.BRASS],[4.343,.535,.169,.287,MIDNIGHT],[4.437,.6,.056,.346,h.BRASS],[4.551,.648,.176,.369,"mahogany"]]:
		h.box(p+Vector3.UP*r[0],Vector3(r[1],r[2],r[3]),r[4],angle)

static func arch(h,p:Vector3,width:float,angle:float) -> void:
	var frame_turn:=Basis(Vector3.UP,angle)
	for s in [-1,1]:
		for i in 3:
			var corner:Vector3=p+frame_turn*Vector3(s*(width*.5-.19),2.785+i*.065,0)
			h.instance(corner,Vector3(.594,.055,.292),"mahogany" if i%2==1 else h.BRASS,frame_turn*Basis(Vector3.BACK,s*PI*.25))
		var panel:Vector3=p+frame_turn*Vector3(s*(width*.5-.335),3.49,0)
		for j in 3:
			h.instance(panel+Vector3.UP*(j-1)*.142,Vector3(.079,.079,.322),h.BRASS,frame_turn*Basis(Vector3.BACK,PI*.25))
	h.box(p+Vector3.UP*2.988,Vector3(width-.38,.025,.21),"cove",angle)

static func setup(h) -> void:
	for side in [-1,1]:
		var angle:float=-side*PI*.5
		for z in [-7.87,-3.3,3.3,7.87]:
			pilaster(h,5.83*side,z,angle)
		for z in [-7.21,-4.03,4.03,7.21]:
			sconce(h,5.822*side,z,angle)
		for x in [1.50,4.59]:
			sconce(h,x*side,-8.818,0.)
		sconce(h,6.51*side,9.197,0.)
		sconce(h,12.215*side,9.197,0.)
		for x in [7.026,11.947]:
			sconce(h,x*side,16.79,PI)
		arch(h,Vector3(side*6,0,0),4.4,angle)
		for z in [-2.27,2.27]:
			pilaster(h,side*6,z,angle)
	for x in [-9.5,0,9.5]:
		var w:=6.0 if x else 11.35
		for z in [-8.32,-2.61,2.61,8.32,9.7,16.34]:
			h.box(Vector3(x,4.736,z),Vector3(w,.156,.23),MIDNIGHT)
			h.box(Vector3(x,4.649,z),Vector3(w,.03,.254),h.BRASS)
			h.box(Vector3(x,4.801,z),Vector3(w,.026,.267),"cove")
		for side in [-1,1]:
			var edge:float=x+side*w*.5
			h.box(Vector3(edge,4.735,4),Vector3(.243,.15,24.76),MIDNIGHT)
			h.box(Vector3(edge,4.638,4),Vector3(.274,.027,24.76),h.BRASS)
			h.box(Vector3(edge,4.811,4),Vector3(.298,.033,24.76),"cove")
		for z in [-5.47,0,5.47,13.02]:
			var d:=2.46 if z==0 else (3.15 if z>10 else 2.71)
			var center:=Vector3(x,4.89,z)
			for s in [-1,1]:
				var e:float=w*.5-.257
				for step in [0,.16]:
					var col:String=h.BRASS if step==0 else BRONZE
					h.box(center+Vector3.RIGHT*(e-step)*s,Vector3(.038,.03,(d-step)*2),col)
					h.box(center+Vector3.BACK*(d-step)*s,Vector3((e-step)*2,.03,.038),col)
				for k in [-1,1]:
					h.instance(center+Vector3(s*(e-.274),0,k*(d-.274)),Vector3(.53,.047,.53),BRONZE,Basis(Vector3.UP,PI/4))
					h.instance(center+Vector3(s*(e-.274),-.019,k*(d-.274)),Vector3(.42,.053,.42),MIDNIGHT,Basis(Vector3.UP,PI/4))
					h.instance(center+Vector3(s*(e-.274),-.037,k*(d-.274)),Vector3(.128,.061,.128),h.BRASS,Basis(Vector3.UP,PI/4))
