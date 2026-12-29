extends Node3D
const Portrait = preload("res://portrait.gd")
const Couture = preload("res://couture.gd")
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
	var walk := clampf(speed/1.48,0,1)
	var stride := cos(phase)*walk
	var beat := sin(clock*3.6)
	var blend := 1.0-exp((-30.0 if coughing else -10.0)*delta)
	var drink := action=="drink"
	var talk := action=="talk"
	var inspect := action=="inspect"
	sip_time = sip_time+delta if drink else 0.0
	var sip := smoothstep(-.25,.78,-cos(sip_time*2.7)) if drink else 0.0
	var nod := .044*sin(clock*4.2) if talk else .024*sin(clock*1.38)
	var dip := -tuck*(.13+.2*pulse) - (.115 if inspect else .0) - .044*walk
	var hips := .012 - .058*stride*stride
	var lean := lerpf(torso.rotation.x,dip,blend)
	torso.rotation = Vector3(lean,.079*stride,.023*walk*sin(phase))
	torso.position = Vector3(.012*sin(phase)*walk+.914*sin(torso.rotation.z),hips+.914*(1.0-cos(lean))+.003*sin(clock*2.15),-.914*sin(lean))
	var tilt := nod + .145*sip - .18*tuck - .16*pulse - (.19 if inspect else 0.0)
	head.rotation.x = lerpf(head.rotation.x,tilt,blend)
	head.rotation.y = (.097*sin(clock*1.65)-.055*stride)*(1.0-maxf(tuck,sip))
	head.rotation.z = lerpf(head.rotation.z,.115 if action=="listen" else -.027*beat,blend)
	var blink := 1.0-smoothstep(.014,.092,absf(fposmod(clock,interval)-.13))
	var speech := (.5+.5*sin(clock*19.0))*(.62+.38*cos(clock*6.2)) if talk else pulse
	var next := Vector2(maxf(blink,pulse),speech)
	if expression!=next:
		expression = next
		Portrait.pose(head,next.x,next.y)
	for i in 2:
		var side := 2*i-1
		step_leg(i,phase+i*PI,walk,hips)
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
		arms[i].rotation = arms[i].rotation.lerp(Vector3(upper,0,outward),blend)
		elbows[i].rotation = elbows[i].rotation.lerp(Vector3(bend,0,across),blend)
	glass.visible = drink
	if drink:
		glass.basis = (torso.basis*arms[1].basis*elbows[1].basis).inverse()*Basis(Vector3.RIGHT,.58*sip)

# The supporting foot moves back at the actor's speed. Solve a two-link
# chain for each ankle so its sole stays level as the knee bends.
func step_leg(i:int,angle:float,walk:float,hips:float) -> void:
	const A := .421
	const B := .393
	var t := fposmod(angle,TAU)/PI
	var lift := sin((t-1.0)*PI) if t>1.0 else 0.0
	var reach := PI/(2.0*5.25)
	var z := reach*walk*((2*t-1) if t<=1.0 else cos(PI*(t-1.0)))
	var down := A+B+hips-.012-.077*lift*walk
	var fold := acos(clampf((down*down+z*z-A*A-B*B)/(2*A*B),-1,1))
	var thigh := atan2(-z,down)+atan2(B*sin(fold),A+B*cos(fold))
	legs[i].position.y = .914+hips
	legs[i].rotation.x = thigh
	knees[i].rotation.x = -fold
	ankles[i].rotation.x = fold-thigh-.16*lift*walk
