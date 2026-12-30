extends RefCounted

# A separate display model, never registered with the simulation or network.
const Model = preload("res://src/guest_model.gd")
const LOOKS := [47,24,9,38,21,18,3,68,31,42,11,30,1,26,13,64,5,16,19,2,23,10,12,53]
const ROLES := {18:"vip",19:"guard",20:"staff",21:"staff",22:"guard",23:"vip"}
const TITLES := {"guest":"Гость","staff":"Персонал","guard":"Охрана","vip":"Почётный гость"}
const ACTIONS := ["idle","talk","listen","inspect","drink","walk","cough","swap","bug","file","look","score","read","watch","wave","replica","tune","stash","lamp","dial","mail"]
const LABELS := ["Покой","Разговор","Слушает","Осмотр","Бокал","Ходьба","Кашель","Кольцо","Жучок","Досье","У окна","Шифр","Чтение","Часы","Приветствие","Копия","Радио","Портфель","Лампа","Диск","Письмо"]
const STAGE := Vector3(0,0,1.75)
var index := 0
var action := 0
var spin := -.44
var distance := 1.0
var frame := 1.0
var time := 0.0
var model: Model
var dragging := false
var backdrop: MeshInstance3D

func open(game) -> void:
	for a in game.people: a.hide()
	game.lighting.studio.show()
	if game.settings.quality==2:
		backdrop = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2,2)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/focus.gdshader")
		mat.render_priority = 120
		quad.material = mat
		backdrop.mesh = quad
		backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.camera.add_child(backdrop)
		backdrop.position.z = -1
	action = 0
	choose(game,0)
	update(game,0)

func close(game) -> void:
	model.free()
	if is_instance_valid(backdrop): backdrop.free()
	dragging = false
	game.lighting.studio.hide()
	for a in game.people: a.show()
	game.menu_camera(0)

func choose(game,step:int) -> void:
	index = posmod(index+step,LOOKS.size())
	if is_instance_valid(model): model.free()
	model = Model.new()
	game.add_child(model)
	model.position = STAGE
	model.setup(LOOKS[index],ROLES.get(index,"guest"))
	time = 0
	update(game,0)

func zoom(step:int) -> void:
	distance = clampf(distance-.18*step,.64,2.26)

func update(game,dt:float) -> void:
	time += dt
	var key_dir := int(Input.is_physical_key_pressed(KEY_E))-int(Input.is_physical_key_pressed(KEY_Q))
	spin += key_dir*dt*1.9
	model.rotation.y = PI+spin
	var pose:String = ACTIONS[action]
	if pose in preload("res://src/training.gd").ACTS and fmod(time,3.8)>3.1: pose = "idle"
	if pose=="cough" and fmod(time,3.8)>1.25: pose = "idle"
	model.animate(time*7.77,1.48 if pose=="walk" else 0.0,pose,dt)
	frame = lerpf(frame,distance,1.0-exp(-13*dt))
	var camera:Camera3D = game.camera
	camera.fov = 33.0
	var depth := frame*.5/tan(deg_to_rad(camera.fov*.5))
	var y := 1.55-.4*(frame-.64)
	if pose=="walk": y -= .04
	var offset:float = (game.front.left().x+405.0)*.5/game.front.size.y
	camera.position = STAGE+Vector3(-frame*offset,y,depth)
	camera.rotation = Vector3.ZERO
	if is_instance_valid(backdrop):
		backdrop.mesh.material.set_shader_parameter("focus",depth)
