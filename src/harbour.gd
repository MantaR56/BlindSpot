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
		# Chimneys, eaves and iron-railed balconies along the promenade.
		var eave := base+Vector3.UP*height
		h.instance(eave,Vector3(8.05,.24,8.35),h.CREAM,axis)
		h.instance(eave+axis*Vector3(2.,1.4,-1.),Vector3(.65,2.7,.74),h.WALNUT,axis)
		h.instance(eave+axis*Vector3(2.,2.8,-1.),Vector3(.9,.26,.95),h.CREAM,axis)
		h.instance(eave+axis*Vector3(0,1.29,0),Vector3(8.23,.25,.32),h.WALNUT,axis)
		var balcony := eave+axis*Vector3(0,-2.62,4.59)
		h.instance(balcony,Vector3(7.5,.18,1.42),h.CREAM,axis)
		h.instance(balcony+axis*Vector3(0,1.02,.58),Vector3(7.51,.1,.12),h.INK,axis)
		for j in 22:
			h.instance(balcony+axis*Vector3((j-10.5)*.35,.53,.58),Vector3(.063,1.03,.062),h.INK,axis)
		for j in 3:
			for k in int((height-1)/2.55):
				var q := base+axis*Vector3(2.4*(j-1),height-1.6-2.55*k,4.05)
				h.instance(q,Vector3(1.13,1.55,.14),h.GLOW if (i+j+k)%3 else h.SEA,axis)
				h.instance(q+axis*Vector3(0,0,.088),Vector3(.079,1.55,.09),h.INK,axis)
				h.instance(q+axis*Vector3(0,.27,.088),Vector3(1.13,.09,.09),h.INK,axis)
				for s in [-1,1]:
					h.instance(q+axis*Vector3(s*.82,0,.11),Vector3(.41,1.56,.16),h.SEA if i%2 else h.WALNUT,axis)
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
	for j in 16:
		var a := TAU*j/16
		var point := rock+Vector3(1.9*sin(a),20.31,1.9*cos(a))
		Decor.drum(h,point,.086,1.05,h.INK)
		h.box(point+Vector3.UP*.5,Vector3(.81,.075,.092),h.INK,a)
		if j%2==0:
			Decor.drum(h,rock+Vector3(1.4*sin(a),21.,1.4*cos(a)),.108,2.42,h.INK)
	Decor.drum(h,rock+Vector3.UP*24.,.15,2.2,h.INK)
	Decor.drum(h,rock+Vector3.UP*25.23,.42,.42,"beacon","leaf")
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var pos := Vector3(27+sin(i*4.)*12,-10,-23+i*10) if i<5 else Vector3(-28+(i-5)*18,-10,40+cos(i)*8)
		h.instance(pos,Vector3(8,1.6,2.6),h.INK,Basis.IDENTITY,"leaf")
		h.box(pos+Vector3.UP*5,Vector3(.1,10,.1),h.WALNUT)
		h.box(pos+Vector3.UP*1.26+Vector3.RIGHT*.55,Vector3(7.26,.105,.1),h.WALNUT)
		h.box(pos+Vector3.UP*.76,Vector3(6.7,.21,1.77),h.CREAM)
		for side in [-1,1]:
			var edge := 4.12 if side==1 else 2.92
			var height := 9.79 if side==1 else 8.74
			for j in 12:
				var t := j/12.
				var u := (j+1)/12.
				for v in [Vector2(t,0),Vector2(t,1),Vector2(u,1),Vector2(t,0),Vector2(u,1),Vector2(u,0)]:
					var f:float = v.x
					var z:float = sin(PI*f)*(.28+.45*v.y)
					var w:float = lerpf(.14,edge*(1.-f),v.y)
					cloth.set_color(Color(h.CREAM if (i%3 and j!=2) or (not i%3 and j==2) else "cf5743"))
					cloth.add_vertex(pos+Vector3(side*w,lerpf(1.35,height,f),z))
	cloth.generate_normals()
	var sails := MeshInstance3D.new()
	sails.mesh = cloth.commit()
	var canvas := StandardMaterial3D.new()
	canvas.vertex_color_use_as_albedo = true
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	sails.material_override = canvas
	sails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(sails)
