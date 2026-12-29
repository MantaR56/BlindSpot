extends Node3D
const Portrait = preload("res://portrait.gd")
const Couture = preload("res://couture.gd")
const Props = preload("res://gesture_props.gd")
const PALM := Vector3(0,-.331,-.064)
var sitting := 0.0
var action_time := 0.0
var last_action := ""
var prop:MeshInstance3D
var hem:ShaderMaterial
static var contact: PlaneMesh
var torso: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var glass: Node3D
var cough_time := 0.0
var coughing := false
var sound: AudioStreamPlayer3D
enum Cough { AUTO, MALE, FEMALE }
var cough_mode := Cough.AUTO
var female := false
var clock := 0.0
var interval := 3.2
var spread := .095
var sip_time := 0.0
var expression := Vector2.ZERO

func setup(variant: int, role: String) -> void:
	var k := absi(variant)
	clock = k*2.4
	var skin := Color(["d1946f","92533c","f2be94","ae7354","6d3e32","e7aa7a","c4835f"][k%7])
	var hair := Color(["312130","bb713e","211b23","573633","dfb86e","201924","9d9792"][(k*3+k/4)%7])
	var coat := Color(["2c445e","863955","215d5c","b77a34","552c4f","f1dcb6","413954","316777","723c37","19283f","365453"][(k*7)%11])
	var ivory := Color("fff1d2")
	var gown := k%2 == 1 and role in ["guest","vip"]
	female = gown
	match role:
		"guard": coat = Color("1d2b42")
		"staff": coat = ivory
		"vip": coat = Color("9b313e")
	interval = 2.85+.22*(k%9)
	spread = .182 if gown else .095
	Couture.dress(self,k,role,gown,skin,coat)
	head = Portrait.create(torso,k,role,gown,skin,hair)
	if not contact:
		contact = PlaneMesh.new()
		contact.size = Vector2(.92,.73)
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://footprint.gdshader")
		contact.material = ink
	var shade := MeshInstance3D.new()
	shade.mesh = contact
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	shade.position = Vector3(0,.021,-.035)

func cough_path() -> String:
	var use_female := cough_mode==Cough.FEMALE or (cough_mode==Cough.AUTO and female)
	return "res://audio/cough_f.wav" if use_female else "res://cough.wav"

func animate(phase: float, speed: float, action: String, delta: float) -> void:
	clock += delta
	var seated := action.begins_with("sit")
	if action!=last_action:
		action_time = 0.0
		last_action = action
		if prop: prop.hide()
	action_time += delta
	var pose := action.trim_prefix("sit_") if seated else action
	var old_sit := sitting
	sitting = move_toward(sitting,1.0 if seated else 0.0,delta*2.45)
	var fold := smoothstep(0.0,1.0,sitting)
	if pose=="cough" and not coughing:
		cough_time = 0.0
		if not sound:
			sound = AudioStreamPlayer3D.new()
			var clip := cough_path()
			sound.stream = AudioStreamWAV.load_from_file(clip) if FileAccess.file_exists(clip) else load(clip)
			sound.unit_size = 4.0
			sound.max_distance = 15.0
			add_child(sound)
			sound.position.y = 1.5
		if AudioServer.get_driver_name()!="Dummy": sound.play()
	coughing = pose=="cough"
	cough_time += delta
	var tuck := smoothstep(0.0,.175,cough_time)*(1.0-smoothstep(.72,1.21,cough_time)) if coughing else 0.0
	var pulse := 0.0
	if coughing: pulse = exp(-pow((cough_time-.27)/.085,2.0)) + .8*exp(-pow((cough_time-.52)/.079,2.0))
	var walk := clampf(speed/1.48,0,1)*(1.0-fold)
	var t := action_time
	var page := pose=="read" or pose=="score"
	var reach := smoothstep(.16,.83,t)*(1.0-smoothstep(1.47,2.13,t))
	var scan := smoothstep(.28,.65,t)*sin((t-.97)*1.5)
	var bow := -.075*fold
	var gaze := 0.0
	var glance := 0.0
	match pose:
		"swap":
			bow -= .19*reach
			gaze = -.15+.23*reach
		"bug","file","note":
			bow -= .21*reach
			gaze = -.36+.13*reach
		"look":
			gaze = .14+.04*sin(t*3.)
			glance = .38*scan
		"read","score":
			gaze = -.4
			glance = .095*sin(t*5.)
		"watch":
			gaze = -.51
			glance = .18

	var stride := cos(phase)*walk
	var beat := sin(clock*3.6)
	var blend := 1.0-exp((-30.0 if coughing else -10.0)*delta)
	var drink := pose=="drink"
	var talk := pose=="talk"
	var inspect := pose=="inspect"
	sip_time = sip_time+delta if drink else 0.0
	var sip := smoothstep(-.25,.78,-cos(sip_time*2.7)) if drink else 0.0
	var nod := .044*sin(clock*4.2) if talk else .024*sin(clock*1.38)
	var dip := -tuck*(.13+.2*pulse) - (.115 if inspect else .0) - .044*walk + bow
	var hips := .012 - .058*stride*stride - .377*fold
	var lean := lerpf(torso.rotation.x,dip,blend)
	torso.rotation = Vector3(lean,.079*stride,.023*walk*sin(phase))
	torso.position = Vector3(.012*sin(phase)*walk+.914*sin(torso.rotation.z),hips+.914*(1.0-cos(lean))+.003*sin(clock*2.15),-.914*sin(lean))
	if sitting!=old_sit or fold>0:
		if not hem:
			hem = torso.material_override.duplicate()
			torso.material_override = hem
		hem.set_shader_parameter("seated",Vector2(fold,lean))
		if sound: sound.position.y = 1.5-.377*fold
	var tilt := gaze+nod + .145*sip - .18*tuck - .16*pulse - (.19 if inspect else 0.0)
	head.rotation.x = lerpf(head.rotation.x,tilt,blend)
	head.rotation.y = lerpf(head.rotation.y,glance+(.097*sin(clock*1.65)-.055*stride)*(1.0-maxf(tuck,sip)),blend)
	head.rotation.z = lerpf(head.rotation.z,.115 if pose=="listen" else -.027*beat,blend)
	var blink := 1.0-smoothstep(.014,.092,absf(fposmod(clock,interval)-.13))
	var speech := (.5+.5*sin(clock*19.0))*(.62+.38*cos(clock*6.2)) if talk else pulse
	var next := Vector2(maxf(blink,pulse),speech)
	if expression!=next:
		expression = next
		Portrait.pose(head,next.x,next.y)
	for i in 2:
		var side := 2*i-1
		step_leg(i,phase+i*PI,walk,hips,fold)
		var upper := .275*side*stride-.07
		var bend := .13+.17*walk
		var outward := side*spread
		var across := 0.0
		if i==1:
			if coughing:
				upper = 1.02*tuck
				outward = lerpf(spread,-.035,tuck)
				bend = 2.14*tuck
				across = -.55*tuck
			elif drink:
				# Compensate for the difference between gown and jacket shoulder widths.
				var width := arms[i].position.x-.178
				upper = lerpf(.24,1.07+width*2.95,sip)
				bend = lerpf(1.48,1.84-width*2.27,sip)
				outward = .09-.14*sip
				across = lerpf(-.24,-.48-width*4.1,sip)
			elif talk:
				upper = .28+.1*beat
				bend = .94+.37*beat
				across = -.17+.13*sin(clock*2.4)
			elif inspect:
				upper = .46+.045*beat
				bend = 1.29
				across = -.38
		elif talk:
			bend += .45*(1-beat)
			upper += .08
		var target := Vector3.ZERO
		if seated:
			target = Vector3(.162*side,1.059,-.29)
			if talk and i==1: target = Vector3(.19+beat*.05,1.273+.11*beat,-.37)
			if coughing and i==1:
				target = target.lerp(Vector3(.018,1.48-.016*pulse,-.182),tuck)
		if page:
			target = Vector3(.136*side,1.247+.011*beat,-.36)
			if pose=="score" and i==1:
				var tap := pow(maxf(0.,-cos(t*7.)),3.)
				target += Vector3(-.055-.073*tap,.039-.089*tap,.093-.05*tap)
		elif pose=="file":
			target = Vector3(.124*side,1.24+.14*reach,-.283-.27*reach)
			if i==1: target.x -= .068*(1.-reach)
		elif pose=="watch":
			target = Vector3(-.018,1.215,-.339) if i==0 else Vector3(-.047,1.288+.018*beat,-.341)
		elif i==1:
			match pose:
				"look": target = Vector3(.114+.056*scan,1.646,-.171)
				"wave": target = Vector3(.365+.107*sin(t*9.),1.514+.043*cos(t*9.),-.252)
				"swap": target = Vector3(.11-.086*reach,1.229+.331*reach,-.24-.287*reach)
				"bug": target = Vector3(.139-.027*reach,1.274+.087*reach,-.198-.369*reach)
				"note": target = Vector3(.147-.048*reach,1.13+.178*reach,-.22-.33*reach)
		elif pose=="swap" or pose=="bug":
			target = Vector3(-.168,1.227+.094*reach,-.409)
		if target!=Vector3.ZERO:
			aim(i,target,side,blend)
		else:
			arms[i].quaternion = arms[i].quaternion.slerp(Quaternion.from_euler(Vector3(upper,0,outward)),blend)
			elbows[i].quaternion = elbows[i].quaternion.slerp(Quaternion.from_euler(Vector3(bend,0,across)),blend)
	glass.visible = drink
	if drink:
		glass.basis = (torso.basis*arms[1].basis*elbows[1].basis).inverse()*Basis(Vector3.RIGHT,.58*sip)
	if (page and t>.21) or (pose=="file" and t>.78) or (pose=="note" and t<1.57) or (pose=="swap" and t>.53 and t<1.65) or (pose=="bug" and t<1.27):
		if not prop:
			prop = MeshInstance3D.new()
			prop.hide()
			torso.add_child(prop)
		if not prop.visible: prop.mesh = Props.get_mesh(action if pose=="note" else pose)
		var left := arms[0].transform*elbows[0].transform*PALM
		var right := arms[1].transform*elbows[1].transform*PALM
		if page:
			prop.position = left+Vector3(.136,0,-.012)
			prop.rotation = Vector3(-.61,0,0)
		elif pose=="file":
			prop.position = (left+right)*.5
			prop.rotation = Vector3(-.36-reach*1.21,.24*(1.-reach),0)
		else:
			prop.position = right
			prop.rotation = Vector3(-1.27 if pose=="note" else 0.,0.,0.)
		prop.visible = true
	elif prop and prop.visible: prop.hide()

# Bend the two links outwards and down. Both targets and props are expressed in
# chest coordinates, so a change of heading or a lean cannot separate the grip.
func aim(i:int,target:Vector3,side:int,blend:float) -> void:
	const A := .299
	var b := PALM.length()
	var ray := target-arms[i].position
	var length := clampf(ray.length(),.094,A+b-.007)
	var axis := ray.normalized()
	var along := (length*length+A*A-b*b)/(2.*length)
	var pole := Vector3(.57*side,-1.,.28)
	var outward := (pole-axis*axis.dot(pole)).normalized()
	var elbow := axis*along+outward*sqrt(maxf(0.,A*A-along*along))
	var down := (axis*length-elbow).normalized()
	var normal := elbow.cross(down).normalized()
	var y := -elbow.normalized()
	var upper := Basis(normal,y,normal.cross(y))
	var lower := Basis(normal,-down,normal.cross(-down))*Basis(Vector3.RIGHT,-atan2(-PALM.z,-PALM.y))
	arms[i].quaternion = arms[i].quaternion.slerp(upper.get_rotation_quaternion(),blend)
	elbows[i].quaternion = elbows[i].quaternion.slerp((upper.transposed()*lower).get_rotation_quaternion(),blend)

# The supporting foot moves back at the actor's speed. Solve a two-link
# chain for each ankle so its sole stays level as the knee bends.
func step_leg(i:int,angle:float,walk:float,hips:float,seat:float) -> void:
	const A := .421
	const B := .393
	var t := fposmod(angle,TAU)/PI
	var lift := sin((t-1.0)*PI) if t>1.0 else 0.0
	var reach := PI/(2.0*5.25)
	var z := reach*walk*((2*t-1) if t<=1.0 else cos(PI*(t-1.0)))
	z -= seat*(.402+.022*i)
	var down := A+B+hips-.012-.077*lift*walk
	var fold := acos(clampf((down*down+z*z-A*A-B*B)/(2*A*B),-1,1))
	var thigh := atan2(-z,down)+atan2(B*sin(fold),A+B*cos(fold))
	legs[i].position.y = .914+hips
	legs[i].rotation.x = thigh
	knees[i].rotation.x = -fold
	ankles[i].rotation.x = fold-thigh-.16*lift*walk
