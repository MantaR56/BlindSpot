extends Node3D
const Actor = preload("res://actor.gd")
var actors: Array = []
var player: CharacterBody3D
var camera: Camera3D
var status: Label
var yaw := 0.0
var pitch := -0.32
var count := 30

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16,0.19,0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8,0.84,1.0)
	e.ambient_light_energy = 0.65
	env.environment = e
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-35,0)
	light.light_color = Color(1.0,0.86,0.69)
	light.light_energy = 1.2
	light.shadow_enabled = true
	add_child(light)
	block(Vector3(0,-0.15,0),Vector3(24,0.3,18),Color(0.31,0.24,0.18))
	block(Vector3(0,1.5,-9),Vector3(24,3,0.25),Color(0.22,0.32,0.34))
	block(Vector3(-12,1.5,0),Vector3(0.25,3,18),Color(0.22,0.32,0.34))
	block(Vector3(12,1.5,0),Vector3(0.25,3,18),Color(0.22,0.32,0.34))
	block(Vector3(0,0.35,9),Vector3(24,0.7,0.25),Color(0.22,0.32,0.34))
	for x in [-8,0,8]:
		block(Vector3(x,0.025,-5),Vector3(5,0.05,4),Color(0.38,0.16,0.19))
	var colors := [Color(0.25,0.36,0.48),Color(0.48,0.23,0.26),Color(0.25,0.42,0.35),Color(0.54,0.46,0.31)]
	for i in range(count+1):
		var a := Actor.new()
		add_child(a)
		a.position = Vector3(-9+(i%7)*3,0,-6+floori(i/7.0)*3)
		a.setup(colors[i%colors.size()],i==0)
		actors.append(a)
		if i==0: player=a
	camera=Camera3D.new()
	add_child(camera)
	camera.current=true
	var ui := CanvasLayer.new()
	add_child(ui)
	status=Label.new()
	status.position=Vector2(16,16)
	ui.add_child(status)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func block(pos: Vector3,size: Vector3,color: Color) -> void:
	var b := StaticBody3D.new()
	b.position=pos
	add_child(b)
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size=size
	m.mesh=mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	m.material_override=mat
	b.add_child(m)
	var c := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=size
	c.shape=shape
	b.add_child(c)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x*0.003
		pitch=clampf(pitch-event.relative.y*0.003,-0.85,-0.1)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if event.keycode==KEY_CTRL: player.automatic=not player.automatic

func _physics_process(delta: float) -> void:
	var dir := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	dir=dir.normalized().rotated(Vector3.UP,yaw)
	for a in actors: a.tick(delta,dir if a==player else Vector3.ZERO)
	var focus := player.position+Vector3(0,1.3,0)
	var offset := Vector3(0,0,4.0).rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	camera.position=focus+offset
	camera.look_at(focus)
	status.text="Blind Spot 0.1.0 | NPC: %d | FPS: %d\nWASD / Mouse / Ctrl: auto / Esc: cursor\nAuto: %s" % [count,Engine.get_frames_per_second(),str(player.automatic)]
