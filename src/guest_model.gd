extends Node3D
const Portrait = preload("res://src/portrait.gd")
const Couture = preload("res://src/couture.gd")
const Props = preload("res://src/gesture_props.gd")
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
var style := 0
var spread := .095
var sip_time := 0.0
var expression := Vector2.ZERO

func setup(variant: int, role: String) -> void:
	var k := absi(variant)
	style = k%5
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
		ink.shader = preload("res://shaders/footprint.gdshader")
		contact.material = ink
	var shade := MeshInstance3D.new()
	shade.mesh = contact
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)
	shade.position = Vector3(0,.021,-.035)

func cough_path() -> String:
	var use_female := cough_mode==Cough.FEMALE or (cough_mode==Cough.AUTO and female)
	return "res://audio/cough_f.wav" if use_female else "res://audio/cough.wav"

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
	var page := pose in ["read","score","tablet"]
	# Local gesture keys keep the grip and prop together through replay seeks.
	var reach := smoothstep(.19,.83,t)*(1.0-smoothstep(1.48,2.1,t))
	var grasp := smoothstep(.68,1.04,t)
	var turn_key := smoothstep(.89,1.26,t)-.43*smoothstep(1.32,1.63,t)
	var scan := smoothstep(.28,.65,t)*sin((t-.97)*1.5)
	var bow := -.075*fold
	var gaze := 0.0
	var glance := 0.0
	var held := ""
	match pose:
		"swap","replica":
			# Lift the original, pause to examine it, then replace it.
			if pose=="replica":
				reach = smoothstep(.28,1.05,t)*(1.-smoothstep(1.69,2.34,t))
				if t>.23 and t<1.6: held = "swap"
			else:
				reach -= .35*smoothstep(.72,1.01,t)*(1.-smoothstep(1.21,1.54,t))
				if t>.68 and t<1.58: held = "swap"
			bow -= .16*reach
			gaze = -.27+.29*reach
			glance = (.13 if pose=="swap" else -.13)*reach
		"bug":
			reach = smoothstep(.24,.91,t)*(1.-smoothstep(1.26,1.94,t))
			bow -= .2*reach
			gaze = -.34+.09*reach
			if t>.15 and t<1.14: held = "bug"
		"file","stash":
			reach = smoothstep(.26,1.,t)*(1.-smoothstep(1.48,2.32,t))
			bow -= .23*reach
			gaze = -.34+.14*reach
			glance = .14*sin(3.2*t)*reach
			if (pose=="file" and t>.83 and t<2.34) or (pose=="stash" and t>.28 and t<1.49): held = "file"
		"note","mail":
			reach = smoothstep(.36,1.27,t)*(1.-smoothstep(1.61,2.38,t))
			bow -= .185*reach
			gaze = -.39+.11*reach
			glance = -.13*reach
			if (pose=="note" and t>.19 and t<1.54) or (pose=="mail" and t>1.17 and t<2.26): held = "sit_note"
		"look":
			reach = smoothstep(.26,.86,t)*(1.-smoothstep(2.24,2.91,t))
			gaze = (.11+.054*sin(t*3.))*reach
			glance = .43*scan
		"tune","lamp","dial":
			bow -= (.23 if pose=="dial" else .13)*reach
			gaze = -.36*reach if pose!="lamp" else -.23+.26*turn_key
			glance = (.14 if pose=="tune" else -.11)*reach
		"read","score","tablet":
			gaze = -.4
			glance = .095*sin(t*5.)
			if t>.21: held = pose
		"watch":
			gaze = -.51
			glance = .18

	var stride := cos(phase)*walk
	var beat := sin(clock*3.6)
	var blend := 1.0-exp((-30.0 if coughing else -10.0)*delta)
	var drink := pose=="drink"
	var talk := pose=="talk"
	var listen := pose=="listen"
	# One phrase per turn, with a delayed second beat and a short pause.
	var accent := 0.0
	var follow_up := 0.0
	var acknowledge := 0.0
	var lead := -1 if style in [1,4] else 1
	if talk or listen:
		var u := fposmod(t,2.35)
		if talk:
			accent = smoothstep(.08,.51,u)*(1.-smoothstep(.59,1.12,u))
			follow_up = smoothstep(1.09,1.48,u)*(1.-smoothstep(1.59,2.19,u))
			bow -= .071*accent+.039*follow_up
			glance += lead*(.19*accent-.24*follow_up)
		else:
			var response := fposmod(t+style*.38,3.54)
			acknowledge = smoothstep(.38,.57,response)*(1.-smoothstep(.57,.87,response))
			bow -= .045+.026*acknowledge
			gaze -= .142*acknowledge
			glance += .055*sin(t*2.7+style)
	var inspect := pose=="inspect"
	sip_time = sip_time+delta if drink else 0.0
	var sip := smoothstep(-.25,.78,-cos(sip_time*2.7)) if drink else 0.0
	var nod := .044*sin(clock*4.2) if talk else .024*sin(clock*1.38)
	var dip := -tuck*(.13+.2*pulse) - (.115 if inspect else .0) - .044*walk + bow
	var hips := .012 - .058*stride*stride - .377*fold
	var lean := lerpf(torso.rotation.x,dip,blend)
	var twist := .079*stride+lead*(.119*accent-.085*follow_up)
	var shift := .023*walk*sin(phase)+lead*(.032*follow_up-.023*accent)
	torso.rotation = Vector3(lean,lerpf(torso.rotation.y,twist,blend),lerpf(torso.rotation.z,shift,blend))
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
	head.rotation.z = lerpf(head.rotation.z,lead*(.065+.041*acknowledge) if listen else -.027*beat,blend)
	var blink := 1.0-smoothstep(.014,.092,absf(fposmod(clock,interval)-.13))
	var speech := (.5+.5*sin(clock*19.0))*(.62+.38*cos(clock*6.2)) if talk else pulse
	if talk: speech *= .2+.8*maxf(accent,follow_up)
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
			elif inspect:
				upper = .46+.045*beat
				bend = 1.29
				across = -.38
		var target := Vector3.ZERO
		if seated:
			target = Vector3(.162*side,1.059,-.29)
			if coughing and i==1:
				target = target.lerp(Vector3(.018,1.48-.016*pulse,-.182),tuck)
		if page:
			var lift := smoothstep(.0,.52,t)
			target = Vector3(.136*side,1.09+.165*lift+.011*beat,-.27-.09*lift)
			if pose=="score" and i==1:
				var tap := pow(maxf(0.,-cos(t*7.)),3.)
				target += Vector3(-.085+.059*sin(t*3.3),.065-.092*tap,.092-.054*tap)
		elif pose=="file" or pose=="stash":
			# Brace the case before depositing the folder, or draw it to the chest.
			var chest := (1.-reach)*(grasp if pose=="file" else 1.-grasp)
			target = Vector3(.122*side-.061*chest,1.04+.27*reach+.28*chest,-.235-.29*reach)
			if pose=="stash" and i==0: target.y += .093*reach
		elif pose=="watch":
			target = Vector3(-.018,1.215,-.339) if i==0 else Vector3(-.047,1.288+.018*beat,-.341)
		elif pose=="swap" or pose=="replica":
			var hand := 1 if pose=="swap" else 0
			if i==hand:
				target = Vector3(side*(.127-.1*reach),1.18+.31*reach+.1*grasp,-.235-.276*reach)
			else:
				target = Vector3(.172*side,1.12+.167*reach,-.245-.204*reach)
		elif pose=="bug":
			if i==1: target = Vector3(.158-.11*reach,1.17+.19*reach-.071*turn_key,-.19-.354*reach)
			else: target = Vector3(-.139,1.08+.31*reach,-.21-.278*reach)
		elif pose=="note" or pose=="mail":
			if i==1:
				var slide := smoothstep(1.03,1.47,t)
				target = Vector3(.152-.139*slide*reach,1.105+.14*reach,-.215-.335*reach)
				if pose=="mail": target.y += .218*grasp*(1.-reach)
			else:
				target = Vector3(-.18,1.08+.153*reach,-.27-.128*reach)
		elif pose=="dial" or pose=="tune" or pose=="lamp":
			if i==0:
				target = Vector3(-.15,1.055+.196*reach,-.198-.247*reach)
				if pose=="tune":
					var ear := smoothstep(.27,.83,t)*(1.-smoothstep(1.69,2.16,t))
					target = target.lerp(Vector3(-.16,1.574,-.014),ear)
			elif pose=="dial":
				var arc := 3.8*turn_key
				target = Vector3(.127*(1.-reach)+.119*cos(arc)*reach,1.09+.167*reach,-.216-(.218+.075*sin(arc))*reach)
			elif pose=="tune":
				target = Vector3(.132-.079*reach+.026*sin(14*t)*reach,1.17+.189*reach,-.213-.285*reach)
			else:
				target = Vector3(.13-.058*reach,1.15+.289*reach-.13*turn_key*reach,-.195-.345*reach)
		elif i==1:
			match pose:
				"look": target = Vector3(.174,1.04,-.219).lerp(Vector3(.114+.056*scan,1.678,-.171),reach)
				"wave": target = Vector3(.365+.107*sin(t*9.),1.514+.043*cos(t*9.),-.252)
		if talk:
			var primary := side==lead
			var emphasis := accent if primary else follow_up
			var answer := follow_up if primary else accent
			var rest := Vector3(.162*side,1.125,-.31) if seated else Vector3(.21*side,.902,-.135)
			var open := Vector3((.30+.032*style)*side,1.30+.038*style,-.406)
			var chest := Vector3(.078*side,1.323,-.269)
			target = rest.lerp(chest,.18+.66*answer).lerp(open,emphasis)
		elif listen and side==lead and style in [1,2,3]:
			var rest := target if seated else Vector3(.218*side,.892,-.116)
			var thoughtful := smoothstep(.21,.66,t)*(1.-smoothstep(1.49,2.11,t))
			target = rest.lerp(Vector3(.073*side,1.45-.05*acknowledge,-.218),thoughtful)
		if target!=Vector3.ZERO:
			aim(i,target,side,blend)
		else:
			arms[i].quaternion = arms[i].quaternion.slerp(Quaternion.from_euler(Vector3(upper,0,outward)),blend)
			elbows[i].quaternion = elbows[i].quaternion.slerp(Quaternion.from_euler(Vector3(bend,0,across)),blend)
	glass.visible = drink
	if drink:
		glass.basis = (torso.basis*arms[1].basis*elbows[1].basis).inverse()*Basis(Vector3.RIGHT,.58*sip)
	if held!="":
		if not prop:
			prop = MeshInstance3D.new()
			prop.hide()
			torso.add_child(prop)
		if not prop.visible: prop.mesh = Props.get_mesh(held)
		var left := arms[0].transform*elbows[0].transform*PALM
		var right := arms[1].transform*elbows[1].transform*PALM
		if page:
			prop.position = left+Vector3(.136,0,-.012)
			prop.rotation = Vector3(-.61,.045*scan,0)
		elif held=="file":
			prop.position = (left+right)*.5
			prop.rotation = Vector3(-.36-reach*1.21,.24*(1.-reach),0)
		elif held=="sit_note":
			prop.position = right
			prop.rotation = Vector3(-.28-1.19*reach,-.33*reach,0)
		else:
			prop.position = left if pose=="replica" else right
			prop.rotation = Vector3(.42*turn_key,.75*turn_key,0)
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
