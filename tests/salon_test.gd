extends SceneTree

var game = preload("res://src/main.tscn").instantiate()
var failures := 0

func _initialize() -> void:
	call_deferred("test")

func expect(ok:bool,what:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",what)

func key(code:Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)

func mouse(p:Vector2,button:MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = p
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)

func test() -> void:
	root.add_child(game)
	await physics_frame
	await process_frame
	var f = game.front
	var salon = f.salon
	var count:int = game.people.size()
	for level in [0,1,2]:
		game.settings.quality = level
		game.apply_preferences()
		expect(game.lighting.wash.visible==(level==2),"post-processing tier")
		expect(game.lighting.scene_light.shadow_enabled==(level>0),"shadow tier")
		mouse(f.rect(6).get_center(),MOUSE_BUTTON_LEFT)
		expect(f.page=="salon" and is_instance_valid(salon.model),"open salon by mouse")
		expect(is_instance_valid(salon.backdrop)==(level==2),"portrait depth of field")
		expect(not game.people[0].visible and game.lighting.studio.visible,"isolate preview")
		var index:int = salon.index
		key(KEY_RIGHT)
		expect(salon.index==index+1,"next costume")
		key(KEY_LEFT)
		var dist:float = salon.distance
		mouse(Vector2(960,300),MOUSE_BUTTON_WHEEL_UP)
		expect(salon.distance<dist,"zoom")
		mouse(Vector2(960,300),MOUSE_BUTTON_WHEEL_DOWN)
		key(KEY_SPACE)
		expect(salon.action==1,"gesture shortcut")
		var angle:float = salon.spin
		mouse(f.rect(3).end-Vector2(12,18),MOUSE_BUTTON_LEFT)
		expect(salon.spin>angle,"turn")
		key(KEY_ESCAPE)
		expect(f.page=="home" and not is_instance_valid(salon.model),"close salon")
		expect(game.people[0].visible and game.camera.fov==57,"restore menu")
	key(KEY_ENTER)
	var original:Mesh = salon.model.torso.mesh
	for i in salon.LOOKS.size():
		var m = salon.model
		for j in 48:
			m.animate(TAU*j/48.0,1.48,"walk",1.0/60)
			for foot in m.ankles:
				expect(foot.global_position.y>=.108,"foot clearance")
		for j in 80: m.animate(0,0,"drink",.016)
		var mouth:Vector3 = m.head.to_global(Vector3(0,.023,-.134))
		var rim:Vector3 = m.glass.to_global(Vector3(0,.121,.061))
		expect(m.glass.visible and rim.distance_to(mouth)<.022,"glass alignment")
		for j in 17: m.animate(0,0,"cough",.016)
		expect(m.coughing and m.torso.rotation.x<-.2 and not m.glass.visible,"cough pose")
		f.activate(0)
	expect(salon.model.torso.mesh==original,"reuse identical costume geometry")
	expect(game.people.size()==count and game.duel.phase=="idle","no simulation effects")
	f.activate(4)
	f.activate(0)
	f.activate(0)
	expect(game.screen=="training" and not game.lighting.studio.visible,"training after preview")
	print("Salon + character poses: failures=",failures)
	quit(1 if failures else 0)
