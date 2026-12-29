extends Node3D

# Each moving part uses a single vertex-coloured surface.
static var fabric: ShaderMaterial
var cloth_color: Color
var cloth_type := 1.0
var builder := SurfaceTool.new()
var torso: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbow: Node3D
var glass: Node3D
var cough_time := 0.0
var coughing := false
var sound: AudioStreamPlayer3D
var clock := 0.0

func begin() -> void:
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)

func finish(parent_node: Node3D, at: Vector3) -> MeshInstance3D:
	builder.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = builder.commit()
	part.material_override = fabric
	part.position = at
	parent_node.add_child(part)
	builder.clear()
	begin()
	return part

func tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	builder.add_vertex(a)
	builder.add_vertex(b)
	builder.add_vertex(c)

# Profiles run from bottom to top. Each row gives height, radii, optional z and x offsets.
func shape(color: Color, profile: Array, sides := 10) -> void:
	builder.set_color(color)
	var surface := 3.0 if color==Color("f5bd61") else 0.0
	if color==cloth_color: surface = cloth_type
	builder.set_uv(Vector2(surface,0))
	var prev: Array[Vector3] = []
	for row in profile:
		var center := Vector3(row[4] if row.size()>4 else 0, row[0], row[3] if row.size()>3 else 0)
		var ring: Array[Vector3] = []
		for i in sides:
			var a := TAU*i/sides
			ring.append(center + Vector3(row[1]*sin(a), 0, row[2]*cos(a)))
		for i in sides:
			if prev.is_empty():
				tri(center,ring[i-1],ring[i])
			else:
				tri(prev[i-1],ring[i-1],ring[i])
				tri(prev[i-1],ring[i],prev[i])
			if row == profile.back():
				tri(center,ring[i],ring[i-1])
		prev = ring

func bead(c: Color, x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	shape(c, [[y-h,w*.42,d*.42,z,x],[y,w,d,z,x],[y+h,w*.42,d*.42,z,x]],8)

func setup(variant: int, role: String) -> void:
	if not fabric:
		fabric = ShaderMaterial.new()
		fabric.shader = preload("res://tailoring.gdshader")
	var k := absi(variant)
	clock = k*2.4
	var skin := Color(["d1946f","92533c","f2be94","ae7354","6d3e32","e7aa7a","c4835f"][k%7])
	var hair := Color(["312130","bb713e","211b23","573633","dfb86e","201924","9d9792"][(k*3+k/4)%7])
	var coat := Color(["2c445e","863955","215d5c","b77a34","552c4f","f1dcb6","413954","316777","723c37","19283f","365453"][(k*7)%11])
	var gold := Color("f5bd61")
	var ivory := Color("fff1d2")
	var dark := Color("1e1b29")
	var gown := k%2 == 1 and role in ["guest","vip"]
	match role:
		"guard": coat = Color("1d2b42")
		"staff": coat = ivory
		"vip": coat = Color("9b313e")
	cloth_color = coat
	cloth_type = 2.0 if gown else 1.0
	var pants := dark if role in ["staff","guard"] or coat.r>.8 else coat.darkened(.22)
	var sleeve := skin if gown else coat
	var trim := gold if role != "staff" else Color("97373e")
	var width := .18 if gown else (.24 if role=="guard" else .21)
	begin()

	shape(skin, [[1.32,.11,.08],[1.51,.072,.077]])
	shape(coat, [[.84,.20,.139],[.97,.19,.14],[1.11,.145 if gown else .167,.118],[1.31,width,.154,-.01],[1.38,width,.127],[1.43,.094,.093]])
	if gown:
		shape(coat, [[.66,.25,.188],[.95,.205,.152],[1.11,.15,.123]])
		shape(trim, [[.66,.253,.189],[.68,.251,.189]])
		shape(trim, [[1.066,.165,.135],[1.12,.154,.125]])
		shape(skin, [[1.31,.012,.018,-.159],[1.39,.143,.119,-.017],[1.433,.09,.095]])
		bead(gold,0,1.34,-.16,.019,.032,.01)
		for j in 11:
			var a := (j-5)*.24
			bead(ivory,.139*sin(a),1.348+.07*absf(a),-.154*cos(a),.012,.013,.012)
		# A ribbon knot and a small clasp on the back of the sash.
		for side in [-1,1]:
			bead(coat.lightened(.09),side*.054,1.097,.146,.057,.043,.028)
		bead(gold,0,1.097,.164,.028,.03,.021)
	else:
		shape(ivory, [[1.15,.009,.018,-.131],[1.31,.086,.041,-.137],[1.421,.095,.075,-.04]])
		for s in [-1,1]:
			bead(dark,.031*s,1.376,-.159,.038,.027,.02)
			shape(coat.darkened(.32),[[1.11,.005,.012,-.127],[1.319,.046,.023,-.142,.092*s],[1.413,.022,.023,-.082,.116*s]])
		for i in 3:
			bead(gold,0,1.1-.072*i,-.143,.011,.011,.009)
		bead(trim,.122,1.28,-.141,.037,.018,.012)
	if role == "guard":
		for s in [-1,1]:
			bead(gold,s*.195,1.388,0,.063,.022,.066)
		shape(dark, [[.987,.2,.151],[1.046,.191,.144]])
	if role == "vip":
		shape(gold, [[1.394,.108,.146],[1.42,.106,.133]])
		bead(gold,0,1.29,-.18,.032,.044,.014)
	torso = finish(self,Vector3.ZERO)

	shape(skin,[[-.03,.072,.095,-.034],[.057,.128,.132,-.01],[.178,.136,.143],[.257,.109,.114]],12)
	for s in [-1,1]:
		bead(skin,.13*s,.094,.004,.024,.044,.029)
		bead(dark,.054*s,.11,-.134,.014,.012,.01)
		bead(hair,.056*s,.14,-.133,.033,.007,.009)
		if gown:
			bead(gold,.142*s,.047,0,.015,.029,.016)
	bead(skin.lightened(.07),0,.072,-.144,.021,.029,.019)
	bead(Color("873e3b"),0,.024,-.131,.031,.006,.007)
	shape(hair,[[.146,.146,.124,.029],[.224,.158,.159],[.292,.117,.127,.006,-.025],[.316,.064,.071,.006,-.024]])
	bead(hair,0,.154,.08,.157,.145,.096)
	bead(hair,-.056,.202,-.105,.105,.055,.073)
	if gown and k%4==1:
		bead(hair,0,.236,.149,.114,.105,.111)
		bead(gold,0,.265,.243,.059,.013,.024)
	elif gown:
		for s in [-1,1]:
			bead(hair,s*.126,.084,.013,.052,.171,.112)
	elif k%3==0:
		for i in 8:
			bead(hair,.1*sin(i*PI/4),.256,.098*cos(i*PI/4),.067,.07,.07)
	if role == "guard":
		shape(dark,[[.079,.145,.046,-.108],[.133,.151,.049,-.11]])
	head = finish(torso,Vector3(0,1.49,0))

	for s in [-1,1]:
		var cloth := skin if gown else pants
		shape(cloth,[[-.813,.064,.069],[-.59,.082,.084],[-.443,.077,.082,-.012],[-.135,.098,.107],[.036,.096,.112]],8)
		shape(dark, [[-.913,.082,.148,-.046],[-.858,.084,.148,-.05],[-.798,.068,.084]],8)
		legs.append(finish(self,Vector3(.099*s,.914,0)))
		shape(sleeve,[[-.308,.054,.056],[-.09,.071,.074],[.007,.064,.067],[.052,.032,.041]],8)
		if s == 1:
			arms.append(finish(torso,Vector3(width,1.333,0)))
		var y := 0.0 if s==1 else -.299
		shape(sleeve,[[y-.239,.043,.046,-.039],[y-.076,.061,.064,-.012],[y+.021,.055,.055]],8)
		shape(gold if gown else ivory,[[y-.255,.045,.045,-.04],[y-.231,.046,.048,-.038]],8)
		bead(skin,0,y-.308,-.053,.048,.077,.051)
		if s == -1:
			arms.append(finish(torso,Vector3(-width,1.333,0)))
		else:
			elbow = finish(arms[1],Vector3(0,-.299,0))
	shape(gold, [[0,.042,.042],[.012,.008,.008],[.106,.008,.008],[.14,.043,.043],[.21,.05,.05]])
	shape(ivory, [[.208,.051,.051],[.229,.052,.052]])
	glass = finish(elbow,Vector3(0,-.309,-.058))
	glass.visible = false

func animate(phase: float, speed: float, action: String, delta: float) -> void:
	clock += delta
	if action=="cough" and not coughing:
		cough_time = 0.0
		if not sound:
			sound = AudioStreamPlayer3D.new()
			if FileAccess.file_exists("res://cough.wav"):
				sound.stream = AudioStreamWAV.load_from_file("res://cough.wav")
			else:
				sound.stream = load("res://cough.wav")
			sound.unit_size = 4.0
			sound.max_distance = 15.0
			add_child(sound)
			sound.position.y = 1.5
		if AudioServer.get_driver_name()!="Dummy": sound.play()
	coughing = action=="cough"
	cough_time += delta
	var tuck := smoothstep(0.0,.175,cough_time)*(1.0-smoothstep(.72,1.21,cough_time)) if coughing else 0.0
	var pulse := 0.0
	if coughing: pulse = exp(-pow((cough_time-.27)/.085,2.0)) + .8*exp(-pow((cough_time-.52)/.079,2.0))
	# Rotate around the waist while the legs keep walking.
	torso.rotation.x = -tuck*(.13+.2*pulse)
	torso.position.z = -.95*sin(torso.rotation.x)
	var walking := clampf(speed/1.48,0,1)
	var stride := sin(phase)*walking
	var beat := sin(clock*3.6)
	var blend := 1.0-exp((-30.0 if coughing else -8.0)*delta)
	var drink := action=="drink"
	var talk := action=="talk"
	var inspect := action=="inspect"
	torso.position.y = .95*(1.0-cos(torso.rotation.x))+.005*sin(clock*2.1)+.019*absf(stride)
	torso.rotation.y = .075*stride
	head.rotation.y = .097*sin(clock*1.65)
	head.rotation.z = .125 if action=="listen" else 0.0
	head.rotation.x = lerpf(head.rotation.x,-tuck*(.25+.18*pulse) if coughing else (.23 if inspect else (-.11 if drink else .05*beat)),blend)
	for i in 2:
		var sign_side := 2*i-1
		legs[i].rotation.x = sign_side*.366*stride
		arms[i].rotation.z = sign_side*.095
		var raise_arm := (.27 + .05*beat) if i==1 and (drink or talk or inspect) else 0.0
		if i==1 and coughing:
			raise_arm = 1.02*tuck+sign_side*.29*stride*tuck
			arms[i].rotation.z -= .13*tuck
		arms[i].rotation.x = lerpf(arms[i].rotation.x,raise_arm-sign_side*.29*stride,blend)
	var bend := 2.12 if drink else (1.32 if inspect else (.94+.34*beat if talk else .06))
	if coughing: bend = 2.14*tuck
	elbow.rotation.x = lerpf(elbow.rotation.x,bend,blend)
	elbow.rotation.z = lerpf(elbow.rotation.z,-.5 if drink else -.55*tuck,blend)
	glass.visible = drink
	if drink:
		glass.basis = (torso.basis * arms[1].basis * elbow.basis).inverse()
