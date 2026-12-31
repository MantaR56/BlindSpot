extends RefCounted
const Decor = preload("res://src/estate_decor.gd")

static func build(h,e:Environment):
	var sky := Sky.new()
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://shaders/harbour.gdshader")
	sky.sky_material = dusk
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.fog_sky_affect = 0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var sea := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE*600
	sea.mesh = mesh
	sea.position.y = -10
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/bay.gdshader")
	sea.material_override = water
	h.add_child(sea)
	h.box(Vector3(0,-5,4),Vector3(26,9.96,26),"b57559")
	for y in [-.24,-3.6,-7.2]:
		h.box(Vector3(0,y,4),Vector3(26.5,.28,26.5),"stone")
	# Low waterfront villas staggered along two quays, leaving the bay open.
	for i in 28:
		var axis := Basis(Vector3.UP,0 if i<14 else PI/2)
		var base := axis*Vector3((i%14-7)*8,-10,-49-6*sin(i))
		var height := 7.+3.*sin(i*4.3)+2.5
		h.instance(base+Vector3.UP*.6,Vector3(10,1.4,17),"806063",axis)
		h.instance(base+Vector3.UP*height*.5,Vector3(7.7,height,8),["e1a175","cf7470","f7ce97","87b6b5"][i%4],axis)
		for s in [-1,1]:
			h.instance(base+axis*Vector3(0,height+.65,2.1*s),Vector3(8.15,.29,4.7),"a74033",axis*Basis(Vector3.RIGHT,s*.34))
		for j in 3:
			for k in int((height-1)/2.55):
				var q := base+axis*Vector3(2.4*(j-1),height-1.6-2.55*k,4.05)
				h.instance(q,Vector3(1.13,1.55,.14),h.GLOW if (i+j+k)%3 else h.SEA,axis)
				h.instance(q-Vector3.UP*.79,Vector3(1.6,.15,.55),h.CREAM,axis)
	for i in 26:
		var a := i*TAU/26
		var pos := Vector3(sin(a)*113,-13,cos(a)*113)
		Decor.drum(h,pos,57.,24.+16.*sin(a*3.),"705775","leaf")
	var rock := Vector3(35,-10,52)
	Decor.drum(h,rock,22,7,"564555","leaf")
	for i in 6:
		Decor.drum(h,rock+Vector3.UP*(3+i*3),5.4-i*.44,3.01,"b73836" if i%2 else "stone")
	for row in [[19.6,5.,.53,h.INK],[21.,2.8,2.4,h.GLOW],[22.4,4.,.55,h.INK],[23.,2.8,1.1,"ae343a"]]:
		Decor.drum(h,rock+Vector3.UP*row[0],row[1],row[2],row[3])
	for i in 8:
		var pos := Vector3(27+sin(i*4.)*12,-10,-23+i*10) if i<5 else Vector3(-28+(i-5)*18,-10,40+cos(i)*8)
		h.instance(pos,Vector3(8,1.6,2.6),h.INK,Basis.IDENTITY,"leaf")
		h.box(pos+Vector3.UP*5,Vector3(.1,10,.1),h.WALNUT)
		for j in 20:
			var width := 4.-j*.19
			h.box(pos+Vector3(width*.5,1.65+j*.4,0),Vector3(width,.405,.11),h.CREAM if i%3 else "cb5f49")
