extends RefCounted

# A single indexed mesh per portrait. All sculpting dimensions below are mm.
# UV2 stores eyelid and lip travel. The physical silhouette and its shadow
# therefore follow the animation, without a second mesh or bone hierarchy.
const FOIL := Color("f5bd61")
const PEARL := Color("fff1d2")
const INK := Color("241b24")
const FACE_SHADER = preload("res://shaders/portrait.gdshader")
static var cache := {}
var points := PackedVector3Array()
var normals := PackedVector3Array()
var palette := PackedColorArray()
var channels := PackedVector2Array()
var motions := PackedVector2Array()
var indices := PackedInt32Array()
var skin: Color
var hair: Color
var dress: bool
var k: int
var eyes_y := 104.
var elder := false

static func create(torso:Node3D, number:int, role:String, gown:bool, complexion:Color, tint:Color) -> Node3D:
	var key := "%d:%s:%s:%s:%s" % [number,role,gown,complexion.to_html(),tint.to_html()]
	if not cache.has(key):
		var sculptor = new()
		cache[key] = sculptor.build(number,role,gown,complexion,tint)
		if cache.size()>192: cache.erase(cache.keys()[0])
	var head := MeshInstance3D.new()
	head.mesh = cache[key]
	var finish := ShaderMaterial.new()
	finish.shader = FACE_SHADER
	head.material_override = finish
	head.position.y = 1.49
	torso.add_child(head)
	return head

static func pose(head:Node3D,blink:float,speech:float) -> void:
	var finish := (head as MeshInstance3D).material_override as ShaderMaterial
	finish.set_shader_parameter("expression",Vector2(blink,speech))

func build(number:int,role:String,gown:bool,complexion:Color,tint:Color) -> ArrayMesh:
	k = number
	skin = complexion
	hair = tint
	dress = gown
	elder = (k*5+1)%13<2 or tint==Color("9d9792")
	if elder: hair = tint.lerp(Color("ada0a0"),.55)
	eyes_y = 103.+float(k%5)-2.
	skull()
	for side in [-1,1]:
		eye(side)
		ear(side)
	features()
	if not dress and k%7 in [1,2,5]: whiskers()
	if role=="guard" or k%9==4 or (elder and k%2==0): specs(role=="guard")
	coiffure()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = palette
	data[Mesh.ARRAY_TEX_UV] = channels
	data[Mesh.ARRAY_TEX_UV2] = motions
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func v(at:Vector3,n:Vector3,c:Color,material:=0.,flow:=0.,blink:=0.,speech:=0.) -> void:
	points.append(at*.001)
	normals.append(n.normalized())
	palette.append(c)
	channels.append(Vector2(material,flow))
	motions.append(.001*Vector2(blink,speech))

func quad(a:int,b:int,c:int,d:int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)
	indices.append(a)
	indices.append(c)
	indices.append(d)

func strip(start:int,width:int) -> void:
	for i in width-1:
		var j := start+i
		quad(j,j+1,j+1+width,j+width)

func bead(center:Vector3,r:Vector3,c:Color,mat:=0.,sides:=8,rings:=5) -> void:
	for j in rings+1:
		var phi := (float(j)/rings-.5)*PI
		var base := points.size()
		for i in sides+1:
			var a := TAU*i/sides
			var u := Vector3(sin(a)*cos(phi),sin(phi),-cos(a)*cos(phi))
			v(center+u*r,u/r,c,mat,a)
		if j==rings or j==1:
			for i in sides:
				var p := base+i
				if j==1: indices.append_array(PackedInt32Array([p-sides-1,p+1,p]))
				else: indices.append_array(PackedInt32Array([p-sides-1,p-sides,p]))
		elif j: strip(base-sides-1,sides+1)

# Cross-sections are wider behind the cheekbones. The chin and jaw vary
# separately from the eye sockets, keeping brows and lids fitted to the skin.
func skull() -> void:
	var jaw := (k%5)*3.3+(-5.0 if dress else 6.)
	var face := [
		[-33.,12.,16.,-83.],[-29.,39.,42.,-69.],[-18.,61.+jaw,73.,-48.],
		[1.,79.+jaw,93.,-31.],[23.,92.+jaw,111.,-17.],[49.,110.+jaw*.35,127.,-6.],
		[76.,120.,136.,-1.],[100.,121.,136.,4.],[119.,122.,137.,5.],
		[140.,125.,143.,7.],[166.,126.,144.,8.],[200.,121.,138.,11.],
		[230.,102.,118.,12.],[255.,69.,80.,13.],[268.,31.,37.,15.],[270.,1.,1.,15.]]
	var sides := 28
	for j in face.size():
		var p = face[j]
		var dy:float = face[mini(j+1,face.size()-1)][0]-face[maxi(0,j-1)][0]
		var dx:float = face[mini(j+1,face.size()-1)][1]-face[maxi(0,j-1)][1]
		var dz:float = face[mini(j+1,face.size()-1)][2]-face[maxi(0,j-1)][2]
		var dc:float = face[mini(j+1,face.size()-1)][3]-face[maxi(0,j-1)][3]
		var base := points.size()
		for i in sides+1:
			var a := TAU*i/sides
			var b := cos(a)
			var x:float = p[1]*sin(a)
			var z:float = p[3]-p[2]*b
			var t := Vector3(p[1]*b,0,p[2]*sin(a))
			var up := Vector3(dx*sin(a),dy,dc-dz*b)
			var c := skin
			if b>0:
				if j in [5,6]: c = c.lerp(Color("c24d42"),(.30 if dress else .19)*exp(-pow((absf(x)-72.)/31.,2.)))
				if j in [7,8]: c = c.darkened(.13*exp(-pow((absf(x)-53.)/31.,2.)))
			if j<=2: c = c.darkened(.1)
			v(Vector3(x,p[0],z),up.cross(t),c)
		if j: strip(base-sides-1,sides+1)

# Parallel transport the section frame along a tapered spline. For hair
# locks the second UV follows the comb, independent of world orientation.
func stroke(path:Array,radii:Array,c:Color,mat:=0.,sides:=6,sub:=1) -> void:
	var axis := Vector3.ZERO
	var steps := (path.size()-1)*sub
	for i in steps+1:
		var index := mini(i/sub,path.size()-2)
		var t := float(i-index*sub)/sub
		var a:Vector3 = path[maxi(0,index-1)]
		var b:Vector3 = path[index]
		var d:Vector3 = path[index+1]
		var e:Vector3 = path[mini(index+2,path.size()-1)]
		var p := b.cubic_interpolate(d,a,e,t)
		var tangent := (b.cubic_interpolate(d,a,e,t+.01)-b.cubic_interpolate(d,a,e,t-.01)).normalized()
		if i==0:
			axis = tangent.cross(Vector3.FORWARD if absf(tangent.z)<.87 else Vector3.RIGHT).normalized()
		else: axis = axis.slide(tangent).normalized()
		var second := axis.cross(tangent)
		var rad := lerpf(radii[index],radii[index+1],t)
		var base := points.size()
		var slope:float = (float(radii[index])-radii[index+1])/maxf(1.,b.distance_to(d))
		var cc := c
		if mat==1.: cc = cc.darkened(.07+.14*absf(2.*i/steps-1.))
		for j in sides+1:
			var theta := TAU*j/sides
			var n := axis*cos(theta)+second*sin(theta)
			v(p+n*rad,n+tangent*slope,cc,mat,theta)
		if i: strip(base-sides-1,sides+1)

func eye_surface(x:float) -> float:
	var u := absf(x)
	return 3.-136.*sqrt(maxf(.12,1.-pow(u/121.,2.)))-9.*maxf(0.,1.-pow((u-53.)/35.,2.))

func iris_disc(s:int,mid:float,cy:float,rx:float,ry:float,push:float,c:Color,mat:=0.,shine:=false) -> void:
	var start := points.size()
	var edges := 8 if shine else 16
	for j in edges+1:
		var t := TAU*j/edges
		var x := mid+rx*sin(t)
		var y := cy+ry*cos(t)
		if j==edges: x=mid; y=cy
		v(Vector3(x*s,y,eye_surface(x)-push),Vector3((x-47.)*s*.017,(y-eyes_y)*.032,-1.),c,mat,0,eyes_y-6.-y)
		if j<edges:
			indices.append(start+edges)
			indices.append(start+j)
			indices.append(start+(j+1)%edges)

func eye(s:int) -> void:
	var iris := Color(["855539","638b90","576d51","986d3b","497890"][(k*7)%5])
	var height := (13.5 if dress else 11.2)+float(k%3)-.7
	var brow := hair.darkened(.34)
	var lid := skin.lerp(Color("65313b"),.27)
	var browline := []
	var width := 28.+k%4
	for i in 13:
		var a := float(i)/6.-1.
		var curve := 1.-a*a
		var x := 53.+a*width
		var z := eye_surface(x)
		var y := eyes_y+a*((2. if dress else -1.)+k%4)
		var closed := y-6.*curve
		var top := y+height*curve
		var bot := y-height*.71*curve
		var base := points.size()
		var slope := Vector3((x-46.)*s*.017,0,-1.)
		v(Vector3(s*x,bot-2,z+.15),slope,lid,0,0,closed-bot)
		v(Vector3(s*x,bot,z-.6),slope,lid,0,0,closed-bot)
		v(Vector3(s*x,bot,z-.65),slope,Color("d9cac0"),0,0,closed-bot)
		v(Vector3(s*x,top,z-.65),slope,Color("9d8f8b"),0,0,closed-top)
		v(Vector3(s*x,top-.4,z-1.3),slope,INK,0,0,closed-top)
		v(Vector3(s*x,top+2.6+float(dress)*2.1,z-1.25),slope,INK,0,0,closed-top)
		v(Vector3(s*x,top+2.5+float(dress)*2.1,z-.9),slope,lid,0,0,closed-top)
		v(Vector3(s*x,top+7.,z+.2),slope,skin,0,0,closed-top)
		if i:
			for d in [0,2,4,6]: quad(base-8+d,base-7+d,base+1+d,base+d)
		if i%3==0:
			var by := 136.+curve*(5.+k%4)+a*(float(k%6)-3.)-float(k%5)*1.5
			browline.append(Vector3(s*x,by,7.-144.*sqrt(1.-pow(x/125.,2.))-3.))
	iris_disc(s,51.,eyes_y+.55,11.8,height*.98,2.4,INK)
	iris_disc(s,51.,eyes_y,10.,height*.86,3.8,iris)
	iris_disc(s,51.,eyes_y+1.,6.6,7.2,4.7,Color("140f18"))
	iris_disc(s,51.+4*s,eyes_y+5.,3.2,3.15,5.9,Color.WHITE,3.,true)
	iris_disc(s,51.-4*s,eyes_y-3.,1.4,1.4,5.3,PEARL,3.,true)
	stroke(browline,[2.8,4.4,4.,3.,.5] if dress else [3.8,6.,5.,4.,.7],brow,0,6,2)
	if elder:
		stroke([Vector3(s*68,87,-115),Vector3(s*80,89,-105),Vector3(s*90,93,-91)],[.3,1.4,.15],skin.darkened(.31),0,4)
	if dress:
		var n := points.size()
		v(Vector3(72*s,eyes_y+12,-114),Vector3.FORWARD,INK,0,0,-10.)
		v(Vector3(81*s,eyes_y+5,-104),Vector3.FORWARD,INK,0,0,-4.)
		v(Vector3(91*s,eyes_y+14,-93),Vector3.FORWARD,INK,0,0,-7.)
		indices.append_array(PackedInt32Array([n,n+1,n+2]))

func ear(s:int) -> void:
	bead(Vector3(124*s,92,-2),Vector3(19,32,15),skin)
	bead(Vector3(128*s,96,-11),Vector3(12,21,8),skin.darkened(.19),0,7,4)
	bead(Vector3(132*s,91,-17),Vector3(6,10,4),skin,0,6,4)
	if dress:
		bead(Vector3(s*134,66,-11),Vector3.ONE*7.5,FOIL,2.)
		if k%4==3:
			stroke([Vector3(s*134,66,-11),Vector3(s*136,40,-9)],[2.5,2],FOIL,2.,5)
			bead(Vector3(s*136,34,-9),Vector3(7,12,7),PEARL if k%3 else Color("34b3a0"),2.)

func features() -> void:
	var size := (.93 if dress else 1.12)+.045*(k%4)
	var nose := skin.lerp(Color("db7657"),.1)
	# Rounded nose patch with a tapered bridge. Edge vertices sink into the
	# cheeks with the same normals as the surrounding face.
	var bridge := [[148.,30.,-136.,0.],[113.,20.,-133.,7.],[85.,19.,-136.,13.],
		[72.,23.,-137.,20.],[67.,23.,-137.,24.],[62.,23.,-136.,21.],[56.,21.,-135.,10.],[52.,23.,-133.,0.]]
	for j in bridge.size():
		var p = bridge[j]
		var base := points.size()
		for i in 11:
			var u := (float(i)-5.)*.2
			var x:float = p[1]*u*size
			var peak := pow(1.-u*u,2.)
			var z:float = p[2]+.006*x*x-p[3]*size*peak+4.*absf(u*u)+float(j==0 or j==7)*4.
			var dy:float = [.0,.13,.19,.4,.05,-.75,-.53,.0][j]
			var n := Vector3(u*.14+u*(1.-u*u)*3.0*p[3]/p[1],dy*peak,-1.)
			v(Vector3(x,p[0],z),n,skin.lerp(nose,peak))
		if j: strip(base-11,11)
	for side in [-1,1]:
		bead(Vector3(side*12*size,61,-140),Vector3(9,6.8,8)*size,nose,0,7,4)
		bead(Vector3(side*10*size,58,-146),Vector3(4.5,2.1,3.8)*size,skin.darkened(.56),0,6,3)
	var red := Color(["923741","b74b55","9b384d","943535"][k%4]) if dress else skin.lerp(Color("963f42"),.5)
	var lip := red.lightened(.11)
	var span := 33.+k%5*1.5
	for i in 17:
		var t := float(i-8)/8.
		var curve := 1.-t*t
		var x := t*span
		var y := 23.+t*t*((3. if dress else .5)+k%5*1.4)
		var z := -131.+x*x*.006
		var arch := 6.+3.*exp(-pow((absf(t)-.29)*5.,2.))
		var delta := -15.*curve
		var base := points.size()
		v(Vector3(x,y+curve*arch,z),Vector3(t,.3,-1),red)
		v(Vector3(x,y+curve,z-curve*6.),Vector3(t,-.28,-1),red.darkened(.15))
		v(Vector3(x,y+curve,z-curve*5.7),Vector3.FORWARD,Color("471d27"))
		v(Vector3(x,y-curve*1.5,z-curve*5.),Vector3.FORWARD,Color("351a22"),0,0,0,delta)
		v(Vector3(x,y-curve*1.5,z-curve*5.35),Vector3(t,.68,-1),lip,0,0,0,delta)
		v(Vector3(x,y-curve*6.,z-curve*6.),Vector3(t,.15,-1),lip,0,0,0,delta)
		v(Vector3(x,y-curve*10.,z),Vector3(t,-.5,-1),red,0,0,0,delta)
		if i:
			for d in [0,2,4,5]: quad(base-7+d,base-6+d,base+1+d,base+d)
	# Opening the mouth reveals an upper band of teeth.
	for i in 11:
		var t := float(i-5)/7.
		var curve := 1.-t*t
		var x := t*span
		var y := 23.+t*t*((3. if dress else .5)+k%5*1.4)
		var z := -131.+x*x*.006-5.77*curve
		v(Vector3(x,y+curve,z),Vector3.FORWARD,PEARL.darkened(.19))
		v(Vector3(x,y+curve,z),Vector3.FORWARD,PEARL,0,0,0,-5.*curve)
		var p := points.size()
		if i: quad(p-4,p-3,p-1,p-2)
	if k%6==1:
		bead(Vector3(55,46,-119),Vector3.ONE*2.7,skin.darkened(.55),0,6,3)

func whiskers() -> void:
	var beard := hair.darkened(.13)
	for s in [-1,1]:
		stroke([Vector3(0,43,-131),Vector3(s*15,43,-131),Vector3(s*31,39,-126),Vector3(s*49,28,-112)],[4.,9.,8.,.3],beard,1.,7,2)
		if k%7==5: continue
		stroke([Vector3(s*117,93,-27),Vector3(s*109,51,-42),Vector3(s*86,17,-73),Vector3(s*49,-5,-101),Vector3(-s*12,-12,-110)],[6.,11.,17.,23.,25.],beard,1.,7,2)
		for j in 3:
			stroke([Vector3(s*(8+j*15),-2,-126+j*3),Vector3(s*(5+j*15),-21,-121+j*2),Vector3(s*(6+j*14),-37+j*4,-97)],[4.,10.,1.],beard.lightened(.025*j),1.,5,2)

func specs(guard:bool) -> void:
	var frame := Color("242134") if guard else FOIL.darkened(.2)
	for s in [-1,1]:
		var centers := []
		var widths := []
		for i in 19:
			var a := TAU*i/18
			var x := 55.+37.*cos(a)
			var y := 105.+27.*sin(a)
			var z := -154.+x*x*.0036
			centers.append(Vector3(s*x,y,z))
			widths.append(3.2 if guard else 2.1)
		stroke(centers,widths,frame,2.,5)
		stroke([Vector3(93*s,110,-123),Vector3(119*s,110,-79),Vector3(132*s,103,10)],[3.,3.,1.9],frame,2.,5)
		if guard:
			for i in 18:
				var p := points.size()
				for point in [Vector3(55*s,105,-142),centers[i],centers[i+1]]: v(point,Vector3(.34*s,.2,-1),Color("22303c"),2)
				indices.append_array(PackedInt32Array([p,p+1,p+2]))
			stroke([Vector3(s*33,121,-151),Vector3(s*53,121,-147),Vector3(s*75,118,-137)],[.6,2.,.4],Color("8da5ac"),2.,4)
	stroke([Vector3(-19,109,-153),Vector3(0,114,-155),Vector3(19,109,-153)],[2.5,2.5,2.5],frame,2.,5,2)

func coiffure() -> void:
	var style := int(k/2)%5
	var fullness := (5. if dress else 0.)+(4. if style==2 else 0.)
	hair = hair.darkened(.11 if hair.r>.6 else .03)
	var color := hair.darkened(.17)
	# Scalp, trimmed at the temples and lower at the nape.
	for j in 10:
		var base := points.size()
		for i in 29:
			var a := TAU*i/28
			var threshold := smoothstep(.18,.79,cos(a))
			var parting := 16.*sin(a*2.0)*float(1-2*(k%2))
			var peak := 13.*exp(-pow((cos(a)-1.)*33.,2.))
			var line_y := 20.+(177.+parting-peak)*threshold+43.*pow(absf(sin(a)),4.)
			var phi := lerpf(asin(clampf((line_y-138.)/151.,-.98,.96)),PI*.5,float(j)/9)
			var n := Vector3(sin(a)*cos(phi),sin(phi),-cos(a)*cos(phi))
			var coord := Vector3(0,138,10)+n*Vector3(139.+fullness,151.+fullness,160.+fullness)
			if j==0: coord -= n*18.
			v(coord,n,color,1.,a*5.)
		if j: strip(base-29,29)
	# Curves sweeping from hairline to nape create individual overlapping locks.
	for j in 10:
		var a := -1.395+.31*j
		var x := 125.*sin(a)
		var wave := 14.*sin(a*2.+k*.52)
		var path := [Vector3(x*.92,256.-absf(x)*.35,25),
			Vector3(x*1.04,227.-absf(x)*.3,129.*cos(a)+22.),
			Vector3(x*1.05,150.,147.*cos(a)+12.)]
		var radii := [16.,27.,23.]
		if dress and style in [0,2,4]:
			var cut := [-71.,0.,13.,0.,-136.][style] as float
			var edge := cut-(42.+12.*sin(a*3.))*cos(a)
			var curl := 9.*sin(k*.91+a)
			path += [Vector3(x+wave,86.,124.*cos(a)+34.),
				Vector3(x*1.06+wave*.4,edge+44.,120.*cos(a)+48.),
				Vector3(x*.96+curl,edge+9.,121.*cos(a)+36.),
				Vector3(x*.93+curl,edge,105.*cos(a)+26.)]
			radii += [29.,32.,25.,4.]
		else:
			path += [Vector3(x*.74,76.,121.*cos(a)+23.),Vector3(x*.51,23.+absf(x)*.31,97.*cos(a)+12.)]
			radii += [21.,2.]
		stroke(path,radii,hair.lightened(.022*posmod(j*7+k,5)),1.,6,2)
	if style==4 and not dress:
		for i in 8:
			var a := -1.19+i*.34
			var x := 118.*sin(a)
			stroke([Vector3(x*.89,186.-absf(x)*.25,-136.*cos(a)),Vector3(x,239.-absf(x)*.46,-105.*cos(a)),
				Vector3(x,274.-absf(x)*.55,-51.*cos(a)),Vector3(x,268.-absf(x)*.55,48.),
				Vector3(x*.9,222.-absf(x)*.36,95.*cos(a))],[5.,31.,34.,32.,3.],hair.lightened(.022*(i%3)),1.,7,2)
	elif style==2 and not dress:
		for j in 18:
			var a := j*2.4
			var r := sqrt(float(j)/18.)
			bead(Vector3(114.*r*sin(a),277.-62.*r*r,-129.*r*cos(a)),Vector3(46,45,47),hair.lightened(.025*(j%4)),1.,7,4)
	else:
		var part := -1. if k%4<2 else 1.
		for s in [-1,1]:
			var long:bool = s==part
			var lift := [0.,12.,-8.,16.,-11.][style] as float
			for i in 4 if long else 3:
				var u := float(i)
				var path := [Vector3(-part*49.,213.+u*12.,-101.+u*21.),
					Vector3(14.*s if long else 89.*s,209.+14.*u+lift,-132.+u*17. if long else -83.+u*13.),
					Vector3(91.*s if long else 110.*s,203.+u*11.+lift,-110.+u*16. if long else -62.+u*13.),
					Vector3(128.*s,172.+u*9.,-51.+u*17.),
					Vector3(122.*s,141.+u*6.,2.+u*21.)]
				if not long: path[0].y-=10.
				if style==3 and long:
					path[0].x += s*23.
					path[1].y += 18.
					path[3].y -= 17.
				if style==0 and long and dress:
					path[2].y -= 12.
					path[3].y -= 32.
				stroke(path,[15.,30.,27.,21.,3.],hair.lightened(.036*(i%3)),1.,7,2)
	if dress and style==4:
		for i in 7:
			var a := -.69+i*.23
			bead(Vector3(sin(a)*156.,170.+23.*absf(a),cos(a)*157.+27.),Vector3.ONE*(11. if i==3 else 7.),PEARL if i==3 else FOIL,2.,6,4)
	if dress and style in [1,3]:
		var y := 245. if style==1 else 140.
		var z := 143. if style==1 else 178.
		bead(Vector3(0,y,z),Vector3(91,89,82),hair.darkened(.05),1.,10,6)
		for i in 8:
			var a := TAU*i/8
			var lock := []
			for j in 6:
				var t := j*.4
				lock.append(Vector3(79.*cos(t)*cos(a+t*.8),y+79.*cos(t)*sin(a+t*.8),z+75.*sin(t)))
			stroke(lock,[8.,25.,26.,24.,17.,2.],hair.lightened(.022*(i%4)),1.,6)
		for j in 5:
			bead(Vector3((j-2.)*21.,y-46.+absf(j-2)*6.,z+81.),Vector3.ONE*(11.-absf(j-2)),FOIL if j!=2 else PEARL,2.,7,4)
	if dress and style in [0,2,4]:
		for s in [-1,1]:
			stroke([Vector3(114*s,195,-62),Vector3(135*s,142,-60),Vector3(136*s,86,-41),Vector3(143*s,36,-52),Vector3(116*s,-19,-81),Vector3(97*s,-62 if style!=2 else -28,-58)],[21.,24.,18.,15.,12.,.7],hair.lightened(.06),1.,6,2)
