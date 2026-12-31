extends Node3D
# All positions in the navigation layer use (x,z) in metres.
var lanes: Array[AStarGrid2D] = []
var walls: Array[Rect2] = []
var seats: Array[Dictionary] = []
var batches := {}
var batch_shapes := {}
const FABRIC = preload("res://shaders/estate_fabric.gdshader")
const PANORAMA = preload("res://shaders/estate_panoramas.gdshader")
const DETAIL = preload("res://src/estate_detail.gd")
const DECOR = preload("res://src/estate_decor.gd")
const SURFACES := {
	"ceiling":[7,"152238"], "panels":[8,"4b2019"],
	"oak": [0,"9f6442"], "runner": [1,"751934"], "silk": [2,"155054"],
	"blue_silk":[2,"14344e"], "wine_silk":[2,"612538"], "malachite":[3,"134141"],
	"stone":[3,"dbc5a3"], "mahogany":[4,"642e21"], "water":[5,"0c7379"], "stream":[6,"49b8b9"]
}
var exhibit: MeshInstance3D
# Signed station number (one-based). Negative batches are the untouched props.
var trace_group := 0
var trace_groups := {}
var trace_mask := 0

func apply_traces(mask:int) -> void:
	if trace_mask==mask: return
	trace_mask = mask
	if exhibit:
		var swapped := bool(mask&1)
		exhibit.rotation.z = -1.08 if swapped else 1.08
		exhibit.material_override.albedo_color = Color("c5dcf2" if swapped else "ffc35e")
		exhibit.material_override.emission = Color("233c56" if swapped else "452006")
	for group in trace_groups:
		var changed := bool(mask & (1 << (absi(group)-1)))
		for node in trace_groups[group]: node.visible = changed==(group>0)

var tables := [Vector2(0,-3),Vector2(-10,-5.5),Vector2(10,5.5)]
var targets := tables + [Vector2(0,16.75),Vector2(9.5,16.3),Vector2(-9.5,14.32)]
# Paired pedestals in other rooms. Path endpoints stay off the solid bases.
var extra_targets: Array[Vector2] = [Vector2(-11.8,11.3),Vector2(12,11.3),Vector2(-9,6.1),Vector2(10.5,-1.7),Vector2(0,6.9),Vector2(-3,10.7)]
var extra_approaches: Array[Vector2] = [Vector2(-11.5,12.5),Vector2(11.5,12.5),Vector2(-8,5.5),Vector2(10.5,-.5),Vector2(0,5.5),Vector2(-2,11)]
var circles: Array[Vector2] = []
var occupied_hubs := {}
var resident := 0
var chairs := [Vector2(-10.64,14.32),Vector2(-8.36,14.32)]
const BRASS := "c38c47"
const GLOW := "ffe3a0"
const WALNUT := "512d29"
const INK := "142535"
const SEA := "225154"
const CREAM := "dfc798"

# Exterior walls and their attached decorations share a render layer per side.
# Keep physics bodies intact for movement and interior cameras. Sniper sight
# queries ignore only the near sides removed by that camera's cutaway.
const NORTH := 1 << 9
const EAST := 1 << 10
const SOUTH := 1 << 11
const WEST := 1 << 12
const SHELL := NORTH | EAST | SOUTH | WEST
var building_side := 1
var facade_bodies := {NORTH:[], EAST:[], SOUTH:[], WEST:[]}
var facade_exclude: Array[RID] = []
var cut_sides := 0

func facade(camera:Camera3D, enabled:=true) -> void:
	var mask := 0
	if enabled:
		var p := camera.position
		# Include the panel depth before passing a corner, so both faces
		# open on the curve and close behind the observer.
		if p.z < -8.2: mask |= NORTH
		if p.x > 12.45: mask |= EAST
		if p.z > 16.44: mask |= SOUTH
		if p.x < -12.45: mask |= WEST
	if mask == cut_sides: return
	cut_sides = mask
	camera.cull_mask = (camera.cull_mask | SHELL) & ~mask
	facade_exclude.clear()
	for side in facade_bodies:
		if mask & side: facade_exclude.append_array(facade_bodies[side])

func exterior(at:Vector3) -> int:
	if at.z <= -8.8: return NORTH
	if at.z >= 16.8: return SOUTH
	if at.x <= -12.8: return WEST
	if at.x >= 12.8: return EAST
	return 1

func cornice() -> void:
	# Narrow edge strips keep the open floor and roof legible from outside.
	for row in [[-.24,.34,INK],[-.424,.033,BRASS],[-.058,.03,BRASS],[5.205,.34,INK],[5.022,.03,BRASS],[5.389,.031,BRASS]]:
		var width := 28.1 if row[0]>0 else 26.4
		box(Vector3(0,row[0],4),Vector3(width,row[1],width),row[2])

func box(at: Vector3, size: Vector3, dye: String, rot := 0.0) -> void:
	instance(at,size,dye,Basis(Vector3.UP,rot))

func instance(at:Vector3,size:Vector3,dye:String,basis:Basis,shape:="box") -> void:
	var key := dye+"|"+shape+"|"+str(building_side)+"|"+str(trace_group)
	if not batches.has(key):
		batches[key] = []
		batch_shapes[key] = shape
	batches[key].append(Transform3D(basis.scaled_local(size),at))

func solid(at: Vector3, size: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.position = at
	if building_side != 1: facade_bodies[building_side].append(b.get_rid())
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	b.add_child(shape)
	add_child(b)
	if layer == 1:
		walls.append(Rect2(at.x-size.x/2,at.z-size.z/2,size.x,size.z))

func finish_material(dye:String) -> Material:
	if dye==BRASS:
		return DETAIL.trim(0)
	if dye in DETAIL.GLASS:
		return DETAIL.trim(1+DETAIL.GLASS.find(dye))
	if dye=="shade":
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://shaders/estate_shade.gdshader")
		return shade
	if dye in ["tower","beacon","sky"]:
		var custom := ShaderMaterial.new()
		if dye=="sky":
			custom.shader = preload("res://shaders/estate_glass.gdshader")
		else:
			custom.shader = preload("res://shaders/estate_towers.gdshader")
			custom.set_shader_parameter("beacon",dye=="beacon")
		return custom
	if dye in SURFACES or dye=="vista":
		var custom := ShaderMaterial.new()
		if dye in SURFACES:
			custom.shader = FABRIC
			custom.set_shader_parameter("outdoor",terrace)
			custom.set_shader_parameter("kind",SURFACES[dye][0])
			custom.set_shader_parameter("dye",Color(SURFACES[dye][1]))
		else:
			custom.shader = PANORAMA
		return custom
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(dye)
	if dye==GLOW:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	return mat

func bake(parent:Node=self) -> void:
	var materials := {}
	for key in batches:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		match batch_shapes[key]:
			"round","vase":
				var cyl := CylinderMesh.new()
				cyl.radial_segments = 12
				cyl.rings = 0
				cyl.height = 1.
				cyl.bottom_radius = .34 if batch_shapes[key]=="vase" else .5
				cyl.top_radius = .5
				m.mesh = cyl
			"shade":
				var shadow := PlaneMesh.new()
				shadow.size = Vector2.ONE
				m.mesh = shadow
			"blade":
				m.mesh = DETAIL.blade()
			"drape":
				m.mesh = DETAIL.drape()
			"leaf":
				var leaf := SphereMesh.new()
				leaf.radial_segments = 6
				leaf.rings = 3
				leaf.height = 1.
				m.mesh = leaf
			_: m.mesh = BoxMesh.new()
		m.instance_count = batches[key].size()
		for i in m.instance_count:
			m.set_instance_transform(i,batches[key][i])
		var draw := MultiMeshInstance3D.new()
		var dye:String = key.get_slice("|",0)
		if not materials.has(dye): materials[dye] = finish_material(dye)
		draw.material_override = materials[dye]
		draw.layers = int(key.get_slice("|",2))
		var group := int(key.get_slice("|",3))
		if group:
			if not trace_groups.has(group): trace_groups[group] = []
			trace_groups[group].append(draw)
			draw.visible = group<0
		draw.multimesh = m
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if terrace and parent==self and (batch_shapes[key]=="blade" or dye in [INK,"mahogany","malachite","oak"]):
			draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(draw)
	batches.clear()
	batch_shapes.clear()

func wall(x: float,z: float,w: float,d: float,paint:="silk") -> void:
	building_side = exterior(Vector3(x,2.5,z))
	solid(Vector3(x,2.5,z),Vector3(w,5,d))
	# Keep the collision solid while opening real views through the glass.
	if building_side in [EAST,WEST] or (building_side==SOUTH and x==0):
		var side := building_side!=SOUTH
		var length := d if side else w
		var opening := 2.98
		var pane := (3.70 if z==0 else 3.49) if side else 3.95
		var count := 4 if z==0 else (2 if side else 3)
		var gap := 4.-pane+.2
		for row in [[.64,1.28],[4.63,.74]]:
			box(Vector3(x,row[0],z),Vector3(w,row[1],d),paint)
		for j in count+1:
			var width := gap
			var offset := 4.*j-2.*count
			if j==0 or j==count:
				width = (length-count*4.+gap)*.5
				offset = signf(offset)*(length-width)*.5
			box(Vector3(x,2.77,z)+(Vector3.BACK if side else Vector3.RIGHT)*offset,
				Vector3(w,opening,width) if side else Vector3(width,opening,d),paint)
	else:
		box(Vector3(x,2.5,z),Vector3(w,5,d),paint)
	box(Vector3(x,.575,z),Vector3(w+.032,.92,d+.032),"panels")
	box(Vector3(x,4.748,z),Vector3(w+.153,.227,d+.153),"mahogany")
	box(Vector3(x,4.62,z),Vector3(w+.181,.032,d+.181),"cove")
	box(Vector3(x,4.909,z),Vector3(w+.241,.117,d+.241),BRASS)
	for y in [.12,1.05,4.55]:
		box(Vector3(x,y,z),Vector3(w+.065,.12,d+.065),WALNUT)
		box(Vector3(x,y+.075,z),Vector3(w+.08,.033,d+.08),BRASS)
	building_side = 1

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
	circles.append(center)
	for j in 3:
		spot(center+Vector2.from_angle(j*TAU/3)*.88,center,"talk")

var terrace := false

func setup(outdoor:=false) -> void:
	terrace = outdoor
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ffe6cf")
	e.ambient_light_energy = .54
	if terrace: preload("res://src/harbour.gd").build(self,e)
	else: preload("res://src/estate_city.gd").build(self,e)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-59,-32,0)
	sun.light_energy = .86
	sun.light_color = Color("fff3dc")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	if terrace:
		preload("res://src/terrace.gd").build(self)
	else:
		mansion()
		stations()
	bake()
	navigation()

func mansion() -> void:
	box(Vector3(0,5.1,4),Vector3(28,.2,27),"ceiling")
	box(Vector3(0,-.05,0),Vector3(26,.1,18),"oak")
	box(Vector3(0,-.05,13),Vector3(26,.1,8),"malachite")
	for x in [-9.5,0,9.5]:
		var width := 5.3 if x else 9.0
		for i in 4:
			box(Vector3(x,.002+i*.003,0),Vector3(width-i*.13,.004,14-i*.13),[WALNUT,BRASS,"822c3c","runner"][i])
		for z in [-5,0,5]:
			DETAIL.pendant(self,x,z)
	wall(0,-9,26,.22)
	for s in [-1,1]:
		wall(s*13,0,.24,18)
		for z in [-5.6,5.6]:
			wall(s*6,z,.26,6.8)
			for dx in [-.17,.17]:
				for zz in [-2,0,2]:
					box(Vector3(s*6+dx,2.6,z+zz),Vector3(.06,3.8,.055),BRASS)
		box(Vector3(s*6,4,0),Vector3(.27,2,4.42),INK)
		solid(Vector3(s*6,4,0),Vector3(.27,2,4.42),8)
		for y in [3.04,3.94,4.52]:
			box(Vector3(s*6,y,0),Vector3(.326,.05,4.4),BRASS)
		for j in 7:
			box(Vector3(s*6,4.23,(j-3)*.131),Vector3(.32,.386-.09*absf(j-3),.055),BRASS)
		for dz in [-2.2,2.2]:
			box(Vector3(s*6,2.5,dz),Vector3(.38,5,.11),BRASS)
		sign_at("Б А Р" if s<0 else "БИБЛИОТЕКА",Vector3(s*5.84,3.48,0),-s*PI/2)
		for z in [-6,-2,2,6]:
			DECOR.panel(self,Vector3(s*12.83,2.77,z),3.7,-s*PI/2,"sky")
	# A restricted records room at the back of the library
	for x in [7.05,11.95]:
		wall(x,-3.5,2.1,.24)
	solid(Vector3(9.5,1.5,-3.5),Vector3(2.84,3,.18),4)
	box(Vector3(9.5,3.4,-3.5),Vector3(2.8,.84,.27),INK)
	sign_at("ПЕРСОНАЛ",Vector3(9.5,3.37,-3.34))
	building_side = NORTH
	for x in [7.5,9.5,11.5]:
		for i in 6:
			box(Vector3(x,.34+i*.62,-8.55),Vector3(1.94,.09,.55),WALNUT)
			for j in 10:
				box(Vector3(x-.85+j*.19,.62+i*.62,-8.55),Vector3(.17,.48,.45),[SEA,BRASS,"974140",INK][(i+j*j+int(x))%4])
		spot(Vector2(x,-7),Vector2(x,-9),"inspect")
	walls.append(Rect2(6.3,-9,6.7,.74))
	solid(Vector3(9.5,2,-8.65),Vector3(6,4,.72),8)
	building_side = 1
	for x in [-10,-3,0,3]:
		DECOR.panel(self,Vector3(x,2.77,-8.84),2.48,0,"vista")
		spot(Vector2(x,-7),Vector2(x,-9),"inspect")
	for x in [-10,-3,0,3,8,11]:
		spot(Vector2(x,7.8),Vector2(x,2),"idle")

func stations() -> void:
	# Stations for cover actions and manual objectives
	for i in tables.size():
		var p:Vector2 = tables[i]
		var w := 1.25 if i==0 else 3.2
		solid(Vector3(p.x,.55,p.y),Vector3(w,1.1,1.2))
		box(Vector3(p.x,.56,p.y),Vector3(w,1.12,1.2),"mahogany")
		for h in [.14,1.0,1.14]:
			box(Vector3(p.x,h,p.y),Vector3(w+.06,.05,1.26),BRASS)
		for side in [-1,1]:
			for j in (1 if i==0 else 3):
				spot(p+Vector2(j-1 if i else 0,1.42*side),p,["inspect","drink","read"][i])
		sign_at(["ОРБИТА","Б А Р","БИБЛИОТЕКА"][i],Vector3(p.x,.61,p.y+.65))
	exhibit = MeshInstance3D.new()
	exhibit.mesh = TorusMesh.new()
	exhibit.scale = Vector3.ONE*.46
	exhibit.position = Vector3(0,1.62,-3)
	exhibit.rotation.z = 1.08
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffc35e")
	gold.metallic = .23
	gold.roughness = .21
	gold.emission_enabled = true
	gold.emission = Color("452006")
	exhibit.material_override = gold
	add_child(exhibit)
	for i in 7:
		trace_group = 0
		var bottle := Vector3(-11+i*.32,1.175,-5.5)
		var hue:String = ["115553","971f3d","222839","a7572f"][i%4]
		var height := .263+.034*(i%3)
		DECOR.drum(self,bottle+Vector3.UP*(height*.5),.155,height,hue)
		if i==3: trace_group = -2
		DECOR.drum(self,bottle+Vector3.UP*.135,.157,.117,CREAM)
		DECOR.drum(self,bottle+Vector3.UP*.111,.16,.022,BRASS)
		trace_group = 0
		instance(bottle+Vector3.UP*(height+.04),Vector3(.155,.08,.155),hue,Basis(Vector3.RIGHT,PI),"vase")
		DECOR.drum(self,bottle+Vector3.UP*(height+.13),.06,.124,hue)
		DECOR.drum(self,bottle+Vector3.UP*(height+.193),.077,.046,BRASS)
	# A single folder stays under the bundle taken by the spy.
	trace_group = 0
	box(Vector3(9.67,1.194,5.51),Vector3(.79,.055,.59),WALNUT,-.065)
	box(Vector3(9.67,1.226,5.51),Vector3(.704,.01,.518),CREAM,-.065)
	trace_group = 3
	DECOR.drum(self,Vector3(9.67,1.377,5.51),.21,.021,"ac1630")
	DECOR.drum(self,Vector3(9.67,1.39,5.51),.093,.008,BRASS)
	trace_group = 0
	for i in 8:
		if i==3: trace_group = -3
		var angle := sin(i*1.7)*.105
		var pos := Vector3(9.67,1.251+i*.046,5.51)
		box(pos,Vector3(.767,.039,.562),CREAM,angle)
		box(pos+Vector3.UP*.021,Vector3(.796,.009,.586),WALNUT if i%3 else "ac3043",angle)
	trace_group = 0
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
	if not terrace:
		DECOR.setup(self)
		DETAIL.setup(self)
	circles.append(targets[5])
	solid(Vector3(0,.61,16.625),Vector3(1.7,1.22,.39))
	for p in chairs:
		solid(Vector3(p.x,.25,p.y),Vector3(.51,.50,.53),16)
		walls.append(Rect2(p-Vector2(.255,.265),Vector2(.51,.53)))
		spot(p-Vector2(0,1.32),targets[5],"visit")
	for x in [-.54,.54]: spot(Vector2(x,15.72),targets[3],"look")
	preload("res://src/reception_decor.gd").setup(self)
	if not terrace: cornice()

func navigation() -> void:
	for restricted in [false,true]:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(-25,-17,51,51)
		grid.cell_size = Vector2(.5,.5)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		for i in range(-25,26):
			for j in range(-17,34):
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
	if p.y>9:
		if p.x < -6: return "Салон"
		if p.x > 6: return "Музыкальный зал"
		return "Зимний сад"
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

# Keep the six fact bits stable for testimony, guards and saved events.
const PORT_NAMES := {"Галерея":"Роза ветров","Бар":"Причал","Библиотека":"Диспетчерская","Зимний сад":"Бельведер","Музыкальный зал":"Радиопост","Салон":"Кафе","Архив":"Таможня"}
func label(value:String) -> String:
	return PORT_NAMES.get(value,value) if terrace else value

var cameras: Node3D

func set_cameras(enabled:bool) -> void:
	if enabled and not cameras:
		var rig := preload("res://src/camera_rig.gd").new()
		add_child(rig)
		rig.build(self)
		cameras = rig
	if cameras:
		cameras.visible = enabled
