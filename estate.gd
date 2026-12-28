extends Node3D
# All positions in the navigation layer use (x,z) in metres.
var lanes: Array[AStarGrid2D] = []
var walls: Array[Rect2] = []
var seats: Array[Dictionary] = []
var batches := {}
var exhibit: MeshInstance3D
var tables := [Vector2(0,-3),Vector2(-10,-5.5),Vector2(10,5.5)]
const BRASS := "c38c47"
const GLOW := "ffe3a0"
const WALNUT := "512d29"
const INK := "142535"
const SEA := "225154"
const CREAM := "dfc798"

func box(at: Vector3, size: Vector3, dye: String, rot := 0.0) -> void:
	if not batches.has(dye):
		batches[dye] = []
	batches[dye].append(Transform3D(Basis(Vector3.UP,rot).scaled_local(size),at))

func solid(at: Vector3, size: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.position = at
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	b.add_child(shape)
	add_child(b)
	if layer == 1:
		walls.append(Rect2(at.x-size.x/2,at.z-size.z/2,size.x,size.z))

func bake() -> void:
	for dye in batches:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(dye)
		if dye == GLOW:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = BoxMesh.new()
		m.mesh.material = mat
		m.instance_count = batches[dye].size()
		for i in m.instance_count:
			m.set_instance_transform(i,batches[dye][i])
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = m
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(draw)
	batches.clear()

func wall(x: float,z: float,w: float,d: float) -> void:
	solid(Vector3(x,2.5,z),Vector3(w,5,d))
	box(Vector3(x,2.5,z),Vector3(w,5,d),SEA)
	for y in [.12,1.05,4.55]:
		box(Vector3(x,y,z),Vector3(w+.065,.12,d+.065),WALNUT)
		box(Vector3(x,y+.075,z),Vector3(w+.08,.033,d+.08),BRASS)

func sign_at(txt:String,pos:Vector3,angle:=0.0) -> void:
	var l := Label3D.new()
	l.text = txt
	l.position = pos
	l.rotation.y = angle
	l.font_size = 64
	l.pixel_size = .005
	l.modulate = Color(GLOW)
	l.outline_size = 4
	add_child(l)

func spot(point: Vector2, look: Vector2, action: String) -> void:
	seats.append({"p":point,"face":look,"action":action,"owner":-1})

func salon(x:float,z:float) -> void:
	var center := Vector2(x,z)
	for j in 3:
		spot(center+Vector2.from_angle(j*TAU/3)*.88,center,"talk")

func setup() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ffe6cf")
	e.ambient_light_energy = .66
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(INK)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-59,-32,0)
	sun.light_energy = 1.15
	sun.light_color = Color("fff3dc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 31
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	box(Vector3(0,5.1,0),Vector3(28,.2,19),INK)
	for i in range(-13,13):
		for j in range(-9,9):
			box(Vector3(i+.5,-.05,j+.5),Vector3(1,.1,1),"966445" if (i+j)%2 else "88563e")
	for x in [-9.5,0,9.5]:
		var width := 5.3 if x else 9.0
		for i in 4:
			box(Vector3(x,.002+i*.003,0),Vector3(width-i*.13,.004,14-i*.13),[WALNUT,BRASS,"822c3c","682335"][i])
		for z in [-5,0,5]:
			box(Vector3(x,4.65,z),Vector3(.09,.75,.09),BRASS)
			for i in 3:
				box(Vector3(x,4.45-i*.17,z),Vector3(1.05-i*.29,.16,1.05-i*.29),GLOW if i!=1 else BRASS,PI/4)
	for z in [-9,9]:
		wall(0,z,26,.22)
	for s in [-1,1]:
		wall(s*13,0,.24,18)
		for z in [-5.6,5.6]:
			wall(s*6,z,.26,6.8)
			for dx in [-.17,.17]:
				for zz in [-2,0,2]:
					box(Vector3(s*6+dx,2.6,z+zz),Vector3(.06,3.8,.055),BRASS)
		box(Vector3(s*6,4,0),Vector3(.27,2,4.42),INK)
		solid(Vector3(s*6,4,0),Vector3(.27,2,4.42),8)
		for dz in [-2.2,2.2]:
			box(Vector3(s*6,2.5,dz),Vector3(.38,5,.11),BRASS)
		sign_at("Б А Р" if s<0 else "БИБЛИОТЕКА",Vector3(s*5.84,3.48,0),-s*PI/2)
		for z in [-6,-2,2,6]:
			box(Vector3(s*12.82,2.76,z),Vector3(.14,3.12,3.52),BRASS)
			box(Vector3(s*12.73,2.76,z),Vector3(.07,3,3.4),"223558")
			for k in 9:
				var h := .55+float((k*17+z*2+12)%5)*.24
				box(Vector3(s*12.68,1.26+h/2,z-1.48+k*.37),Vector3(.03,h,.36),INK)
				box(Vector3(s*12.65,1.16+h,z-1.48+k*.37),Vector3(.02,.08,.08),GLOW)
			box(Vector3(s*12.58,2.76,z),Vector3(.12,3,.06),INK)
	# A restricted records room at the back of the library
	for x in [7.05,11.95]:
		wall(x,-3.5,2.1,.24)
	solid(Vector3(9.5,1.5,-3.5),Vector3(2.84,3,.18),4)
	box(Vector3(9.5,3.4,-3.5),Vector3(2.8,.84,.27),INK)
	sign_at("ПЕРСОНАЛ",Vector3(9.5,3.37,-3.34))
	for x in [7.5,9.5,11.5]:
		for i in 6:
			box(Vector3(x,.34+i*.62,-8.55),Vector3(1.94,.09,.55),WALNUT)
			for j in 10:
				box(Vector3(x-.85+j*.19,.62+i*.62,-8.55),Vector3(.17,.48,.45),[SEA,BRASS,"974140",INK][(i+j*j+int(x))%4])
		spot(Vector2(x,-7),Vector2(x,-9),"inspect")
	walls.append(Rect2(6.3,-9,6.7,.74))
	solid(Vector3(9.5,2,-8.65),Vector3(6,4,.72),8)
	for x in [-10,-3,0,3]:
		box(Vector3(x,2.85,-8.81),Vector3(2.27,3.25,.12),BRASS)
		box(Vector3(x,2.85,-8.73),Vector3(2.12,3.1,.06),INK)
		for j in 7:
			box(Vector3(x-.84+j*.28,2.8,-8.67),Vector3(.13,2.6-absf(3-j)*.55,.03),BRASS if j%2 else "bc6441")
		spot(Vector2(x,-7),Vector2(x,-9),"inspect")
	for x in [-10,-3,0,3,8,11]:
		spot(Vector2(x,7.8),Vector2(x,2),"idle")
	# Stations for cover actions and manual objectives
	for i in tables.size():
		var p:Vector2 = tables[i]
		var w := 1.25 if i==0 else 3.2
		solid(Vector3(p.x,.55,p.y),Vector3(w,1.1,1.2))
		box(Vector3(p.x,.56,p.y),Vector3(w,1.12,1.2),INK)
		for h in [.14,1.0,1.14]:
			box(Vector3(p.x,h,p.y),Vector3(w+.06,.05,1.26),BRASS)
		for side in [-1,1]:
			for j in (1 if i==0 else 3):
				spot(p+Vector2(j-1 if i else 0,1.42*side),p,"drink" if i==1 else "inspect")
		sign_at(["ОРБИТА","Б А Р","БИБЛИОТЕКА"][i],Vector3(p.x,.61,p.y+.62))
	exhibit = MeshInstance3D.new()
	exhibit.mesh = TorusMesh.new()
	exhibit.scale = Vector3.ONE*.46
	exhibit.position = Vector3(0,1.62,-3)
	exhibit.rotation.z = 1.08
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc35e")
	exhibit.material_override = gold
	add_child(exhibit)
	for i in 7:
		box(Vector3(-11+i*.32,1.32,-5.5),Vector3(.13,.33,.13),SEA if i%2 else "a83244")
		box(Vector3(-11+i*.32,1.53,-5.5),Vector3(.06,.15,.06),GLOW)
		box(Vector3(9.6,1.19+i*.04,5.5),Vector3(.7,.04,.5),CREAM if i%2 else WALNUT,.075*i)
	for p in [Vector2(-3,4),Vector2(3,4),Vector2(-3,-3),Vector2(3,-3),Vector2(-3,0),Vector2(3,0),Vector2(-10,4),Vector2(-9,-1),Vector2(10,1)]:
		salon(p.x,p.y)
	for z in [-5,0,5]:
		for x in [-12.2,-4.8,4.8,7.25]:
			if (x < 6 or z>=0) and not (x < -11 and z==-5):
				spot(Vector2(x,z),Vector2(0,0),"idle")
	for x in [-11.8,-8,-4.5,-1.5,1.5,4.5,8,11.8]:
		if x>6: continue
		spot(Vector2(x,6.65),Vector2(x,0),"idle")
		if x<6:
			spot(Vector2(x,-7.95),Vector2(x,0),"idle")
	bake()
	for restricted in [false,true]:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(-25,-17,51,35)
		grid.cell_size = Vector2(.5,.5)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for i in range(-25,26):
			for j in range(-17,18):
				var cell := Vector2i(i,j)
				var p := Vector2(cell)*.5
				if restricted and p.x>6 and p.y<=-3:
					grid.set_point_solid(cell)
				for r in walls:
					if r.grow(.445).has_point(p):
						grid.set_point_solid(cell)
						break
		lanes.append(grid)

func route(a: Vector2,b: Vector2, guest: bool) -> PackedVector2Array:
	var g := lanes[int(guest)]
	var start := Vector2i((a*2).round())
	var finish := Vector2i((b*2).round())
	if not g.is_in_boundsv(start) or not g.is_in_boundsv(finish) or g.is_point_solid(finish):
		return []
	if g.is_point_solid(start):
		var best := INF
		for i in range(-2,3):
			for j in range(-2,3):
				var t := Vector2i(i,j)+Vector2i((a*2).round())
				var dist := a.distance_squared_to(Vector2(t)*.5)
				if dist<best and g.is_in_boundsv(t) and not g.is_point_solid(t):
					best = dist
					start = t
	return shortcut(a,g.get_point_path(start,finish),guest)

func zone(p:Vector2) -> String:
	if p.x < -6: return "Бар"
	if p.x > 6: return "Архив" if p.y < -3.5 else "Библиотека"
	return "Галерея"

func clear_segment(a:Vector2,b:Vector2,guest:bool) -> bool:
	var start := Vector3(a.x,0,a.y)
	var end := Vector3(b.x,0,b.y)
	if guest and AABB(Vector3(6.25,-1,-9),Vector3(6.75,2,5.97)).intersects_segment(start,end)!=null: return false
	for rect in walls:
		var r := rect.grow(.43)
		var bounds := AABB(Vector3(r.position.x,-1,r.position.y),Vector3(r.size.x,2,r.size.y))
		if bounds.intersects_segment(start,end)!=null: return false
	return true

func shortcut(a:Vector2, path:PackedVector2Array, guest:bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	var i := 0
	while i<path.size():
		var j := path.size()-1
		while j>i and not clear_segment(a,path[j],guest): j-=1
		a = path[j]
		result.append(a)
		i=j+1
	return result
