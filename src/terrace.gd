extends RefCounted

const Decor = preload("res://src/estate_decor.gd")
const Verdure := ["155550","24765b","448061","77a06a"]
const Center := Vector3(0,0,4)

static func build(h) -> void:
	# A compass rose inlaid in the stone dance floor.
	h.box(Center-Vector3.UP*.1,Vector3(26,.18,26),h.INK)
	for i in 13:
		for j in 13:
			var p := Center+Vector3(i-6,0,j-6)*2
			h.box(p-Vector3.UP*.05,Vector3(1.988,.10,1.988),"oak" if abs(i)>3 or j>2 else "stone")
	var disk := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*10.3
	disk.mesh = plane
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://shaders/terrace_compass.gdshader")
	disk.material_override = enamel
	disk.position = Center+Vector3.UP*.009
	disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(disk)
	for i in 4:
		var axis := Basis(Vector3.UP,i*PI/2)
		var edge := Center+axis*Vector3(0,0,13)
		h.building_side = [h.SOUTH,h.EAST,h.NORTH,h.WEST][i]
		h.solid(edge+Vector3.UP*.54,(axis*Vector3(26,1.08,.16)).abs())
		for y in [.08,.32,1.02,1.08]:
			h.box(edge+Vector3.UP*y,Vector3(26,.16 if y<.1 else .043,.15),h.BRASS if y>.9 else h.INK,i*PI/2)
		for j in 104:
			var post := edge+axis*Vector3(-13+j*.25,.54,0)
			h.box(post,Vector3(.035,1,.035),h.INK)
			if j%8==0:
				h.box(post,Vector3(.14,1.25,.14),h.INK)
				Decor.drum(h,post+Vector3.UP*.65,.22,.11,h.BRASS)
				Decor.drum(h,post+Vector3.UP*.75,.18,.18,h.GLOW,"leaf")
		h.building_side = 1
	# Keep the records checkpoint closed to restricted guests.
	for x in [7.05,11.95]:
		planter(h,Vector2(x,-3.5),Vector2(2.1,.65))
	h.solid(Vector3(6,1.5,-6.25),Vector3(.1,3,5.5),4)
	h.solid(Vector3(9.5,1.5,-3.5),Vector3(2.84,3,.18),4)
	h.box(Vector3(9.5,.018,-3.5),Vector3(2.8,.025,.13),"be363a")
	for x in [7.5,9.5,11.5,-10,-3,0,3]:
		h.spot(Vector2(x,-7),Vector2(x,-9),"inspect")
	for s in [-1,1]:
		for z in [-5.6,4.2,12.7]:
			planter(h,Vector2(s*6,z),Vector2(.86,2.7))
		for z in [-6.0,1.25,8.85,15.95]:
			Decor.palm(h,s*12.18,z,1.09)
		for x in [1.55,4.68]:
			Decor.palm(h,s*x,16.05,.84)
		pergola(h,Vector3(9.5*s,0,5.55+9.95*s))
	Decor.music(h)
	Decor.lounge(h)
	Decor.fountain(h)
	for p in h.tables:
		h.box(Vector3(p.x,1.145,p.y),Vector3(1.29 if p.x==0 else 3.25,.059,1.244),"malachite")
	for x in [-10,-3,0,3,8,11]:
		h.spot(Vector2(x,7.8),Vector2(x,2),"idle")

static func planter(h,p:Vector2,size:Vector2) -> void:
	var base := Vector3(p.x,0,p.y)
	var span := Vector3(size.x,0,size.y)
	h.solid(base+Vector3.UP*.47,span+Vector3.UP*.94)
	h.box(base+Vector3.UP*.33,span+Vector3.UP*.66,"malachite")
	for y in [.09,.63]:
		h.box(base+Vector3.UP*y,span+Vector3(.04,.052,.04),h.BRASS)
	for j in 36:
		var offset := Vector3(sin(j*2.4),0,cos(j*.73))*span*.41
		var pos := base+offset+Vector3.UP*(.76+.06*sin(j))
		Decor.drum(h,pos,.45,.51,Verdure[j%4],"leaf")
		if j%3==0: Decor.drum(h,pos+Vector3.UP*.24,.13,.11,"ee7a66" if j%2 else h.CREAM,"leaf")

static func pergola(h,p:Vector3) -> void:
	for s in [-1,1]:
		for z in [-1.25,1.25]:
			var foot := p+Vector3(s*2.48,0,z)
			h.solid(foot+Vector3.UP*1.72,Vector3(.18,3.44,.18))
			h.box(foot+Vector3.UP*1.72,Vector3(.17,3.44,.17),"mahogany")
			for y in [.16,2.94,3.31]:
				h.box(foot+Vector3.UP*y,Vector3(.26,.17,.26),h.BRASS)
		h.box(p+Vector3(0,3.36,s*1.25),Vector3(5.62,.17,.19),"mahogany")
		for i in 21:
			var q := p+Vector3((i-10)*.248,3.28-.4*sin(PI*i/20),s*1.25)
			h.box(q,Vector3(.26,.023,.023),h.INK)
			if i%2: Decor.drum(h,q-Vector3.UP*.065,.115,.14,h.GLOW,"leaf")
	for i in 14:
		h.box(p+Vector3((i-6.5)*.406,3.5,0),Vector3(.135,.15,3.08),h.INK)
	Decor.lamp(h,p+Vector3.UP*2.85,"ffaf62",1.3,5.)
