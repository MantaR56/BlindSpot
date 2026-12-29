extends RefCounted

# A viewpoint stays fixed while the player pans and changes the lens.
const POSTS := [
	["Галерея", Vector3(-4.9,3.54,8.35), Vector3(0,1.22,-1.7)],
	["Бар", Vector3(-12.2,3.48,7.8), Vector3(-9.8,1.27,-3.6)],
	["Библиотека", Vector3(12.1,3.48,-2.62), Vector3(9.7,1.22,4.6)],
	["Салон", Vector3(-12.15,3.54,9.74), Vector3(-9.5,1.2,13.8)],
	["Зимний сад", Vector3(4.95,3.52,9.75), Vector3(-.2,1.19,13.6)],
	["Музыкальный зал", Vector3(12.12,3.5,9.7), Vector3(9.3,1.2,13.65)],
	["Галерея", Vector3(4.92,3.5,-8.22), Vector3(0,1.24,2.1)],
]
const HOLD := .85
var index := 0
var aim := -1
var marks := {}
var accusing := -1
var elapsed := 0.0
var released := true
var notice := 0.0
var tries := 0

func move_post(game,number:int) -> void:
	index = posmod(number,POSTS.size())
	game.camera.position = POSTS[index][1]
	game.camera.look_at(POSTS[index][2])
	game.yaw = game.camera.rotation.y
	game.pitch = game.camera.rotation.x
	game.camera.fov = 58.0
	aim = -1
	cancel()

func cancel() -> void:
	elapsed = 0.0
	accusing = -1
	released = false

func handle(game,e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_Q: move_post(game,index-1)
			KEY_E: move_post(game,index+1)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7: move_post(game,e.physical_keycode-KEY_1)
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if aim>=0:
					if marks.has(aim): marks.erase(aim)
					else: marks[aim] = true
			MOUSE_BUTTON_MIDDLE: move_post(game,index)
			MOUSE_BUTTON_WHEEL_UP: game.camera.fov = maxf(13,game.camera.fov-4)
			MOUSE_BUTTON_WHEEL_DOWN: game.camera.fov = minf(74,game.camera.fov+4)

func visible_at(game,p:Vector3) -> bool:
	if not game.camera.is_position_in_frustum(p): return false
	var ray := PhysicsRayQueryParameters3D.create(game.camera.position,p,1|8)
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func pick(game) -> int:
	# Compare the reticle with the visible body, breaking ties in favour of the nearer guest.
	var camera:Camera3D = game.camera
	var best := INF
	var choice := -1
	var center:Vector2 = game.hud.size*.5
	for i in game.people.size():
		var p:Vector3 = game.people[i].position+Vector3.UP*(.83 if game.people[i].seated else 1.1)
		if camera.is_position_behind(p): continue
		var point := camera.unproject_position(p)
		var dy := absf(point.y-camera.unproject_position(p+Vector3.UP*.58).y)
		var offset := point-center
		offset.y = maxf(0,absf(offset.y)-dy)
		var radius := maxf(10,dy*.43)
		if offset.length()>radius: continue
		var score := offset.length()/radius+camera.position.distance_to(p)*.04
		if score<best and visible_at(game,p):
			choice = i
			best = score
	return choice

func tick(game,dt:float,hold:bool) -> void:
	if tries>game.duel.attempts_left: notice = 2.4
	tries = game.duel.attempts_left
	notice = maxf(0.0,notice-dt)
	aim = pick(game)
	if not hold:
		cancel()
		released = true
		return
	if released and aim>=0:
		accusing = aim
		released = false
	if aim<0 or aim!=accusing:
		cancel()
		return
	elapsed += dt
	if elapsed>=HOLD:
		game.duel.accuse(accusing)
		cancel()

func draw(hud,game) -> void:
	var center:Vector2 = hud.size*.5
	var ink := Color("0d192bf0")
	var gold := Color("ffcb80")
	var ivory := Color("fff4db")
	var mint := Color("83dbc3")
	var coral := Color("ff9370")
	hud.draw_rect(Rect2(24,22,316,92),ink)
	hud.line_at(45,51,"С Н А Й П Е Р     /     %02d   ИЗ   %02d" % [index+1,POSTS.size()],gold,14)
	hud.line_at(44,91,POSTS[index][0],ivory,23)
	hud.draw_rect(Rect2(hud.size.x-260,22,236,64),ink)
	hud.line_at(hud.size.x-242,48,"Попытки    %d / %d" % [game.duel.attempts_left,game.duel.config.attempts],mint,17)
	hud.line_at(hud.size.x-242,70,"Отмечено    %d" % marks.size(),ivory,14)
	for id in marks:
		var head:Vector3 = game.people[id].position+Vector3.UP*(1.84 if game.people[id].seated else 2.15)
		if not visible_at(game,head): continue
		var pt:Vector2 = game.camera.unproject_position(head)
		hud.draw_circle(pt,13,ink)
		hud.line_at(pt.x-8,pt.y+5,"%02d" % (id+1),gold,13)
	var tint := gold if aim>=0 else ivory
	for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		hud.draw_line(center+dir*11,center+dir*29,ink,4,true)
		hud.draw_line(center+dir*11,center+dir*29,tint,1.6,true)
	hud.draw_circle(center,2.5,tint,true,-1,true)
	if aim>=0:
		hud.draw_rect(Rect2(center+Vector2(-28,39),Vector2(56,24)),ink)
		hud.center(center.y+56,"№ %02d" % (aim+1),gold,14)
	if elapsed>0: hud.draw_arc(center,35,-PI/2,-PI/2+TAU*elapsed/HOLD,64,coral,4,true)
	if notice>0:
		hud.draw_rect(Rect2(center.x-200,102,400,40),ink)
		hud.center(128,"Ошибка. Это был гость.",coral,16)
	hud.draw_rect(Rect2(center.x-453,hud.size.y-74,906,46),ink)
	hud.center(hud.size.y-45,"Q / E   Ракурс       Колесо   Зум       ЛКМ   Метка       Удерживай пробел на цели для обвинения",ivory,16)
