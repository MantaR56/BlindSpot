extends Control
# Front-end navigation lives outside the simulation. The same geometry drives
# drawing, mouse hits and keyboard focus at every aspect ratio.
const INK := Color("091722")
const SEA := Color("102935")
const GOLD := Color("e6b96e")
const IVORY := Color("fff0d3")
const SOFT := Color("b7cacc")
const MINT := Color("8ee1c2")
const CORAL := Color("ff9c86")
const RULE := Color("f6cb8052")
const HOME := ["Тренировка","Создать лобби","Войти в лобби","Стать зрителем","Настройки","Выход"]
const HINTS := ["Выбери роль и освой её в одиночной игре.","Выбери режим и пригласи соперника по сети.","Подключись к партии по адресу ведущего.","Смотри за игрой со свободной камерой.","Измени графику, звук и управление.","Закрыть игру.","Рассмотри костюмы и жесты вблизи."]
const PREFS := ["npc","quality","sensitivity","volume","music","play_music","fullscreen"]
const RULES = preload("res://src/duel.gd").KEYS
var training_venue := 0
var poster := preload("res://src/menu_poster.gd").new()
var staff_row := RULES.find("staff")+1
var stress_row := RULES.find("stress")+1
var venue_row := RULES.find("venue")+1
var training_routes := 0
var route_row := RULES.find("routes")+1
var mode_row := RULES.find("mode")+1
var exit_lobby_row := RULES.size()+1
var address_row := exit_lobby_row+1
const LABELS := {"staff":"Персонал","stress":"Стресс шпиона","venue":"Карта","routes":"Маршруты","mode":"Режим","calls":"Допросов за матч","duration":"Время допроса","checks":"Проверок за допрос","lies":"NPC могут лгать","chains":"Цепочек заданий","cough":"Кашель шпиона","npc":"Число NPC","quality":"Графика","sensitivity":"Чувствительность","volume":"Общая громкость","music":"Громкость музыки","play_music":"Музыка в игре","fullscreen":"На весь экран","minutes":"Время матча","attempts":"Попытки","spectators":"Зрители"}
var game
const ORDER := [0,1,2,3,6,4,5]
var salon := preload("res://src/salon.gd").new()
var page := "home"
var capture := -1
var selection := 0
var address := LineEdit.new()
var notice := ""
var font := ThemeDB.fallback_font
var shadow := GradientTexture2D.new()
var clock := 0.0
var redraw_in := 0.0
var copied := 0.0
var ip_index := 0

func setup(owner_game) -> void:
	game = owner_game
	mouse_filter = Control.MOUSE_FILTER_STOP
	shadow.gradient = Gradient.new()
	shadow.gradient.offsets = PackedFloat32Array([0.0,.38,.54,.73,1.0])
	shadow.gradient.colors = PackedColorArray([Color("05121bff"),Color("081724fc"),Color("081724ee"),Color("0a162374"),Color("0a162300")])
	shadow.width = 512
	shadow.height = 1
	add_child(address)
	address.text = "127.0.0.1"
	address.placeholder_text = "IPv4 ведущего"
	address.size = Vector2(394,58)
	address.max_length = 15
	address.keep_editing_on_text_submit = true
	address.add_theme_font_size_override("font_size",22)
	address.add_theme_color_override("font_color",IVORY)
	address.add_theme_color_override("selection_color",Color("3c6268"))
	address.add_theme_color_override("caret_color",GOLD)
	for id in ["normal","focus"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = SEA
		panel.set_border_width_all(1)
		panel.border_color = GOLD if id=="focus" else RULE
		panel.content_margin_left = 18
		address.add_theme_stylebox_override(id,panel)
	address.text_submitted.connect(func(_value): activate(0))
	address.text_changed.connect(func(_value): notice="")
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	get_viewport().size_changed.connect(fit_canvas)
	resized.connect(position_form)
	fit_canvas()
	address.hide()
	show_home()

func show_home(note:String="") -> void:
	_switch("home")
	notice = note

func show_lobby() -> void:
	ip_index = 0
	copied = 0.0
	_switch("lobby")

func _switch(next:String, focus:int=0) -> void:
	if page=="salon": salon.close(game)
	capture = -1
	page = next
	selection = focus
	notice = ""
	show()
	mouse_default_cursor_shape = CURSOR_ARROW
	address.visible = page in ["join","watch"]
	if address.visible:
		position_form()
		address.grab_focus()
		address.select_all()
	queue_redraw()

# The poster keeps scaling with the window. Controls stay at a fixed screen
# size per monitor, shrinking uniformly only when the full layout cannot fit.
# Scaling the Control itself keeps the LineEdit, hit tests and drawing aligned.
func fit_canvas() -> void:
	var vp := get_viewport()
	var canvas := vp.get_visible_rect().size
	if canvas.x<=0 or canvas.y<=0: return
	var pixel := vp.get_screen_transform().get_scale().abs() if vp is Window else Vector2.ONE
	if pixel.x<=0 or pixel.y<=0: return
	var limit := 1.0
	if vp is Window and DisplayServer.get_name()!="headless":
		limit = maxf(1.0,DisplayServer.screen_get_size(get_window().current_screen).y/1080.)
	var available := canvas*pixel
	var factor := minf(limit,minf(available.x/1280.,available.y/720.))
	scale = Vector2.ONE*factor/pixel
	size = canvas/scale
	queue_redraw()

func position_form() -> void:
	if address.visible: address.position = left()+Vector2(0,320)
	queue_redraw()

func _process(dt:float) -> void:
	if not is_visible_in_tree(): return
	clock += dt
	copied = maxf(0.0,copied-dt)
	redraw_in -= dt
	if redraw_in<=0:
		redraw_in = 1.0/25
		queue_redraw()

func left() -> Vector2:
	return Vector2(roundf(clampf(size.x*.0625,64,128)),roundf((size.y-720)*.5))

func middle() -> Vector2:
	return (size*.5-Vector2(473,320)).round()

func count() -> int:
	match page:
		"home": return ORDER.size()
		"training": return 6
		"salon": return 5
		"settings": return PREFS.size()+2
		"controls": return 12
		"lobby":
			if game.duel.phase=="connecting": return 1
			if game.duel.is_host and not game.addresses.is_empty(): return address_row+1
			return exit_lobby_row+1
	return 2

func rect(i:int) -> Rect2:
	var o := left()
	match page:
		"home":
			var row := ORDER.find(i)
			return Rect2(o+Vector2(0,222+51*row+(11 if row>=4 else 0)),Vector2(394,47))
		"training":
			if i in [3,4]: return Rect2(o+Vector2(0,522+44*(i-3)),Vector2(414,39))
			if i==5: return Rect2(o+Vector2(0,612),Vector2(414,41))
			return Rect2(o+Vector2(0,200+108*i),Vector2(414,99))
		"salon": return Rect2(o+Vector2(0,241+65*i+(25 if i==4 else 0)),Vector2(406,54))
		"settings": return Rect2(o+Vector2(0,207+45*i),Vector2(440,41))
		"controls": return Rect2(o+Vector2(0,175+36*i),Vector2(440,33))
		"join","watch": return Rect2(o+Vector2(0,407+59*i),Vector2(394,50))
		"exit": return Rect2(o+Vector2(0,331+61*i),Vector2(394,52))
		"lobby":
			o = middle()
			if game.duel.phase=="connecting": return Rect2(o+Vector2(324,378),Vector2(298,52))
			if i==0: return Rect2(o+Vector2(512,554),Vector2(384,54))
			if i==staff_row: return Rect2(o+Vector2(50,482),Vector2(378,34))
			if i==stress_row: return Rect2(o+Vector2(50,445),Vector2(378,34))
			if i==venue_row: return Rect2(o+Vector2(50,408),Vector2(378,34))
			if i==route_row: return Rect2(o+Vector2(50,371),Vector2(378,34))
			if i==mode_row: return Rect2(o+Vector2(50,155),Vector2(378,44))
			if i==exit_lobby_row: return Rect2(o+Vector2(50,554),Vector2(378,54))
			if i==address_row: return Rect2(o+Vector2(196,42),Vector2(224,43))
			var y := 115+(i-1)*38+(45 if i>RULES.find("calls") else 0)
			return Rect2(o+Vector2(512,y),Vector2(384,35))
	return Rect2()

func adjustable(i:int) -> bool:
	return (page=="training" and i in [3,4]) or (page=="salon" and i<4) or (page=="settings" and i<PREFS.size()) or (page=="lobby" and i>0 and i<=RULES.size())

func change(key:String, current:int, step:int) -> int:
	match key:
		"npc": return clampi(current+step,8,60)
		"staff": return current if game.duel.config.mode else clampi(current+step,0,3)
		"calls","checks": return clampi(current+step,0,4)
		"duration": return clampi(current+15*step,30,60)
		"chains": return clampi(current+step,1,6)
		"minutes": return clampi(current+step,1,30)
		"attempts": return clampi(current+step,1,5)
		"stress","venue","routes","mode","lies","spectators","fullscreen","play_music": return 1-current
		"cough","quality": return posmod(current+step,3)
		"volume","music": return clampi(current+5*step,0,100)
		"sensitivity": return clampi(current+5*step,25,200)
	return current

func activate(index:int, step:int=1) -> void:
	game.audio.play("click")
	if index<0 or index>=count(): return
	selection = index
	match page:
		"home":
			match index:
				0: _switch("training")
				1: game.create_lobby()
				2: _switch("join")
				3: _switch("watch")
				4: _switch("settings")
				5: _switch("exit")
				6:
					_switch("salon")
					salon.open(game)
		"training":
			match index:
				0: game.start_training()
				1: game.start_sniper_training()
				2: game.start_operative_training()
				3: training_routes = 1-training_routes
				4: training_venue = 1-training_venue
				5: back()
		"salon":
			match index:
				0: salon.choose(game,step)
				1:
					salon.action = posmod(salon.action+step,salon.ACTIONS.size())
					salon.time = 0.0
				2: salon.zoom(step)
				3: salon.spin += step*PI/6
				4: back()
		"controls":
			notice = ""
			if index==11: back()
			elif index==10: game.controls.assign(-1,0)
			else: capture = index
			queue_redraw()
		"settings":
			if index==PREFS.size():
				_switch("controls")
				return
			if index==PREFS.size()+1:
				_switch("home",4)
				return
			var key:String = PREFS[index]
			var next := change(key,int(game.settings[key]),step)
			if key in ["fullscreen","play_music"]: game.setting(key,bool(next))
			else: game.setting(key,next)
		"exit":
			if index==0: _switch("home",5)
			else: get_tree().quit()
		"join","watch":
			if index==1:
				_switch("home",2 if page=="join" else 3)
				return
			var ip := address.text.strip_edges()
			if not ip.is_valid_ip_address() or ip.contains(":"):
				notice = "Проверь IPv4. Пример адреса — 192.168.1.5"
				address.grab_focus()
				return
			address.release_focus()
			if page=="watch": game.watch(ip)
			else: game.join_lobby(ip)
		"lobby":
			if game.duel.phase=="connecting" or index==exit_lobby_row: game.home()
			elif index==0:
				if game.duel.connected: game.duel.toggle_ready()
			elif index==address_row:
				if step==0 or game.addresses.size()==1:
					if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
						DisplayServer.clipboard_set(game.addresses[ip_index])
						copied = 1.6
				else:
					ip_index = posmod(ip_index+step,game.addresses.size())
					copied = 0
			else:
				var key:String = RULES[index-1]
				var value := change(key,int(game.duel.config[key]),step)
				if value!=game.duel.config[key]: game.duel.set_rule(key,value)
	queue_redraw()

func back() -> void:
	match page:
		"home": _switch("exit")
		"training": _switch("home")
		"salon": _switch("home",6)
		"exit": _switch("home",5)
		"settings": _switch("home",4)
		"controls": _switch("settings",PREFS.size())
		"join","watch": activate(1)
		"lobby": game.home()

func _input(e:InputEvent) -> void:
	if capture>=0 and is_visible_in_tree() and (e is InputEventKey or e is InputEventMouseButton) and e.pressed:
		get_viewport().set_input_as_handled()
		if e is InputEventKey and e.echo: return
		var code:int = game.controls.code(e)
		if code==KEY_ESCAPE or (e is InputEventKey and e.keycode==KEY_ESCAPE):
			notice = ""
		elif game.controls.valid(code):
			var other:int = game.controls.keys.find(code)
			game.controls.assign(capture,code)
			notice = "Назначения поменялись местами" if other>=0 and other!=capture else ""
		else:
			notice = "Клавиша недоступна. Выбери другую."
			queue_redraw()
			return
		capture = -1
		queue_redraw()
		return
	if not game or not is_visible_in_tree() or not (e is InputEventKey) or not e.pressed: return
	if page=="home" and e.keycode==KEY_F9:
		get_viewport().set_input_as_handled()
		game.load_replay()
		return
	if page=="salon" and e.keycode in [KEY_SPACE,KEY_LEFT,KEY_RIGHT]:
		get_viewport().set_input_as_handled()
		if e.keycode==KEY_SPACE:
			if not e.echo: activate(1)
		else: activate(selection if selection<4 else 0,1 if e.keycode==KEY_RIGHT else -1)
		queue_redraw()
		return
	if e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not e.echo: back()
		return
	if address.visible and address.has_focus() and e.keycode not in [KEY_UP,KEY_DOWN,KEY_TAB]: return
	if e.keycode not in [KEY_UP,KEY_DOWN,KEY_TAB,KEY_LEFT,KEY_RIGHT,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: return
	get_viewport().set_input_as_handled()
	match e.keycode:
		KEY_UP,KEY_DOWN,KEY_TAB:
			if address.visible and address.has_focus():
				address.release_focus()
				selection = 0
			else:
				var up:bool = e.keycode==KEY_UP or (e.keycode==KEY_TAB and e.shift_pressed)
				if address.visible and ((selection==1 and not up) or (selection==0 and up)):
					address.grab_focus()
				elif page=="lobby" and game.duel.phase!="connecting":
					# Follow the visual order of both columns.
					var rows := range(count())
					rows.erase(mode_row)
					rows.insert(1,mode_row)
					rows.erase(route_row)
					rows.insert(2,route_row)
					rows.erase(venue_row)
					rows.insert(3,venue_row)
					rows.erase(stress_row)
					rows.insert(4,stress_row)
					if staff_row>0:
						rows.erase(staff_row)
						rows.insert(5,staff_row)
					selection = rows[posmod(rows.find(selection)+(-1 if up else 1),rows.size())]
				elif page=="home": selection = ORDER[posmod(ORDER.find(selection)+(-1 if up else 1),ORDER.size())]
				else: selection = posmod(selection+(-1 if up else 1),count())
		KEY_LEFT,KEY_RIGHT:
			if adjustable(selection) or (page=="lobby" and selection==address_row):
				activate(selection,1 if e.keycode==KEY_RIGHT else -1)
		_:
			if not e.echo: activate(selection,0 if page=="lobby" and selection==address_row else 1)
	queue_redraw()

func _gui_input(e:InputEvent) -> void:
	if capture>=0: return
	if not game or not is_visible_in_tree(): return
	if not (e is InputEventMouseMotion or e is InputEventMouseButton): return
	if page=="home" and preload("res://src/archive.gd").exists() and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and Rect2(left()+Vector2(0,657),Vector2(303,42)).has_point(e.position):
		accept_event()
		game.load_replay()
		return
	if page=="salon":
		if e is InputEventMouseButton:
			if e.button_index==MOUSE_BUTTON_LEFT:
				salon.dragging = e.pressed and e.position.x>rect(0).end.x
			if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				salon.zoom(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
				accept_event()
				return
		elif salon.dragging and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			salon.spin += e.relative.x*.011
			return
	if e is InputEventMouseButton and not e.pressed: return
	mouse_default_cursor_shape = CURSOR_ARROW
	for i in count():
		var box := rect(i)
		if not box.has_point(e.position): continue
		selection = i
		if not (page=="lobby" and i==0 and game.duel.phase!="connecting" and not game.duel.connected):
			mouse_default_cursor_shape = CURSOR_POINTING_HAND
		queue_redraw()
		if e is InputEventMouseButton and e.pressed:
			accept_event()
			if e.button_index==MOUSE_BUTTON_LEFT:
				if page=="salon":
					activate(i,-1 if e.position.x<box.get_center().x+93 else 1)
				elif page=="lobby" and i==address_row:
					var d:float = box.end.x-e.position.x
					activate(i,0 if d>=52 else (-1 if d>=29 else 1))
				else: activate(i,-1 if e.position.x<box.end.x-98 else 1)
			elif adjustable(i) and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				activate(i,1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		return

func txt(p:Vector2,s:String,px:=16,c:=IVORY,width:float=-1,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font,p,s,align,width,px,c)

func line(a:Vector2,b:Vector2,c:=GOLD,w:=1.0) -> void:
	draw_line(a,b,c,w,true)

func diamond(o:Vector2,r:float,c:=GOLD) -> void:
	draw_colored_polygon(PackedVector2Array([o+Vector2.UP*r,o+Vector2.RIGHT*r,o+Vector2.DOWN*r,o+Vector2.LEFT*r]),c)

func arrow(o:Vector2,dir:int,c:Color) -> void:
	line(o+Vector2(-dir*3,-5),o+Vector2(dir*2,0),c,1.8)
	line(o+Vector2(-dir*3,5),o+Vector2(dir*2,0),c,1.8)

# Geometric lettering traced at fixed cap height. The O doubles as a sight.
func title(o:Vector2) -> void:
	draw_set_transform(o)
	var paths := [
		[0,53,0,0,15,0], [0,23,15,23], [0,53,15,53],
		[47,0,47,53,74,53], [91,0,91,53],
		[114,53,114,0,144,53,144,0],
		[167,53,167,0,173,0], [167,53,173,53],
		[249,0,236,0], [236,24,244,28], [244,53,228,53],
		[273,53,273,0,287,0], [273,29,287,29],
		[359,0,394,0], [376.5,0,376.5,53]]
	for p in paths:
		var points := PackedVector2Array()
		for i in range(0,p.size(),2): points.append(Vector2(p[i],p[i+1]))
		draw_polyline(points,IVORY,2.7,true)
	for a in [[15,11.5,11.5],[15,38,15],[173,26.5,26.5],[244,40.5,12.5],[287,14.5,14.5]]:
		draw_arc(Vector2(a[0],a[1]),a[2],-PI*.5,PI*.5,32,IVORY,2.7,true)
	draw_arc(Vector2(236,12),12,PI*.5,PI*1.5,26,IVORY,2.7,true)
	draw_set_transform(o+Vector2(334,26.5),0,Vector2(.71,1))
	draw_arc(Vector2.ZERO,26.5,0,TAU,64,IVORY,3.0,true)
	draw_set_transform(o)
	diamond(Vector2(334,26.5),6,GOLD)
	line(Vector2(0,-1),Vector2(0,54),IVORY,5)
	line(Vector2(47,0),Vector2(47,54),IVORY,5)
	line(Vector2(91,0),Vector2(91,53),IVORY,5)
	line(Vector2(167,-1),Vector2(167,54),IVORY,5)
	line(Vector2(273,-1),Vector2(273,53),IVORY,5)
	line(Vector2(376.5,0),Vector2(376.5,53),IVORY,5)
	draw_set_transform(Vector2.ZERO)

func emblem(o:Vector2) -> void:
	for s in [-1,1]:
		line(o+Vector2(53*s,0),o+Vector2(197*s,0),RULE)
		line(o+Vector2(59*s,5),o+Vector2(163*s,5),RULE)
		diamond(o+Vector2(63*s,0),3)
		for j in 6:
			var a := Vector2(s*(6+j*6),-1)
			var h := (33-j*4.4)*(1+.045*sin(clock*1.45+j*.6))
			line(o+a,o+Vector2(a.x,-h),GOLD,1.6)
			line(o-a,o+Vector2(-a.x,h),GOLD,1.6)
	line(o+Vector2(0,-39),o+Vector2(0,39),GOLD,2)
	draw_colored_polygon(PackedVector2Array([o+Vector2(-48,0),o+Vector2(0,-23),o+Vector2(48,0),o+Vector2(0,23)]),INK)
	for s in [-1,1]:
		line(o+Vector2(-47,0),o+Vector2(0,s*21),GOLD,1.6)
		line(o+Vector2(47,0),o+Vector2(0,s*21),GOLD,1.6)
	draw_circle(o,13,GOLD,true,-1,true)
	draw_circle(o+Vector2(2.5*sin(clock*.8),0),6.5,INK,true,-1,true)
	diamond(o+Vector2(4,-4),3.7,IVORY)

func icon(center:Vector2, index:int, c:Color) -> void:
	draw_set_transform(center)
	match index:
		6:
			draw_circle(Vector2(0,-5),4,c,false,1.5,true)
			draw_arc(Vector2(0,9),8,PI,TAU,20,c,1.6,true)
			line(Vector2(-8,9),Vector2(8,9),c,1.5)
		0:
			draw_circle(Vector2.ZERO,9,c,false,1.6,true)
			draw_circle(Vector2.ZERO,4,c,false,1.5,true)
			diamond(Vector2.ZERO,1.9,c)
		1:
			draw_rect(Rect2(-8,-8,16,16),c,false,1.5)
			line(Vector2(-4,0),Vector2(4,0),c,1.5)
			line(Vector2(0,-4),Vector2(0,4),c,1.5)
		2,5:
			var s := -1 if index==5 else 1
			line(Vector2(0,-9),Vector2(8*s,-9),c,1.5)
			line(Vector2(8*s,-9),Vector2(8*s,9),c,1.5)
			line(Vector2(0,9),Vector2(8*s,9),c,1.5)
			line(Vector2(-10*s,0),Vector2(2*s,0),c,1.5)
			arrow(Vector2(0 if index==2 else 8,0),1,c)
		3:
			for s in [-1,1]:
				line(Vector2(-11,0),Vector2(0,7*s),c,1.6)
				line(Vector2(11,0),Vector2(0,7*s),c,1.6)
			draw_circle(Vector2.ZERO,3,c,true,-1,true)
		4:
			for i in 3:
				line(Vector2(-9,-7+i*7),Vector2(9,-7+i*7),c,1.5)
				diamond(Vector2(4 if i==1 else -4,-7+i*7),3.5,c)
	draw_set_transform(Vector2.ZERO)

func button_face(i:int, pictogram:bool=false) -> void:
	var box := rect(i)
	var sel := selection==i
	var p := box.position
	var mid := box.get_center()
	if pictogram and not sel:
		line(p+Vector2(57,box.size.y),box.end-Vector2(8,0),Color("8fcac31f"))
	if sel:
		var w := box.size.x
		var h := box.size.y
		var edge := PackedVector2Array([p+Vector2(7,0),p+Vector2(w-7,0),p+Vector2(w,7),p+Vector2(w,h-7),p+Vector2(w-7,h),p+Vector2(7,h),p+Vector2(0,h-7),p+Vector2(0,7)])
		draw_polygon(edge,PackedColorArray([Color("ffe2a4"),GOLD,GOLD,GOLD,GOLD,Color("f7ce8c"),Color("f7ce8c"),Color("ffe2a4")]))
		var end := Vector2(box.end.x-26,mid.y)
		arrow(end,1,INK)
		line(end-Vector2(14,0),end,INK,1.6)
	elif not pictogram:
		draw_rect(box,SEA)
		draw_rect(box,RULE,false,1)

func button(i:int, label:String, pictogram:bool=false) -> void:
	button_face(i,pictogram)
	var box := rect(i)
	var sel := selection==i
	var p := box.position
	var mid := box.get_center()
	if pictogram: icon(Vector2(p.x+29,mid.y),i,INK if sel else GOLD)
	txt(Vector2(p.x+(60 if pictogram else 20),mid.y+7),label,20 if pictogram else 18,INK if sel else IVORY)

func role_card(i:int,role:String,first:String,second:String) -> void:
	button_face(i)
	var p := rect(i).position
	var mark := INK if selection==i else GOLD
	var body := SEA if selection==i else SOFT
	var center := p+Vector2(46,49)
	if i==0:
		for s in [-1,1]:
			var wing := PackedVector2Array([center,center+Vector2(s*14,-8),center+Vector2(s*23,-10),center+Vector2(s*17,6),center+Vector2(s*9,10),center+Vector2(0,4),center])
			draw_polyline(wing,mark,1.8,true)
			line(center+Vector2(s*6,1),center+Vector2(s*14,-2),mark,2.4)
		diamond(center+Vector2(0,-10),3,mark)
	elif i==2:
		draw_rect(Rect2(center-Vector2(23,16),Vector2(46,32)),mark,false,2)
		draw_arc(center,9,0,TAU,32,mark,1.8,true)
		draw_circle(center,3,mark)
		draw_circle(center+Vector2(17,-10),1.7,mark)
	else:
		draw_arc(center,17,0,TAU,48,mark,1.8,true)
		for v in [Vector2.LEFT,Vector2.UP,Vector2.RIGHT,Vector2.DOWN]:
			line(center+v*9,center+v*23,mark,1.6)
		diamond(center,3,mark)
	txt(p+Vector2(87,31),role,24,INK if selection==i else IVORY)
	txt(p+Vector2(87,59),first,16,body)
	txt(p+Vector2(87,81),second,16,body)

func option(i:int,key:String,value:int) -> void:
	var box := rect(i)
	var sel := selection==i
	var caption := str(value)
	match key:
		"staff": caption = "—" if game.duel.config.mode else ("Выкл." if value==0 else str(value))
		"stress": caption = "Вкл." if value else "Выкл."
		"venue": caption = "Лунная терраса" if value else "Особняк"
		"routes": caption = "Случайные" if value else "Классика"
		"mode": caption = "Контрразведка" if value else "Снайпер"
		"quality": caption = ["Низкая","Средняя","Высокая"][value]
		"sensitivity","volume","music": caption += " %"
		"lies","fullscreen","spectators","play_music": caption = "Да" if value else "Нет"
		"calls","checks": caption = "Выкл." if value==0 else str(value)
		"duration": caption += " с"
		"chains": caption += " из 6"
		"minutes": caption += " мин"
		"cough": caption = ["По облику","Мужской","Женский"][value]
	var mid := box.get_center()
	var half := 98 if key in ["mode","venue"] else 60
	var x := box.end.x-half-38
	draw_rect(box,Color("214149") if sel else Color("122e3bee"))
	if sel: draw_rect(Rect2(box.position,Vector2(3,box.size.y)),GOLD)
	txt(Vector2(box.position.x+17,mid.y+6),LABELS[key],17,SOFT if key=="staff" and game.duel.config.mode else IVORY)
	if key=="staff" and game.duel.config.mode:
		txt(Vector2(x-half,mid.y+6),caption,17,SOFT,2*half,HORIZONTAL_ALIGNMENT_CENTER)
		return
	txt(Vector2(x-half,mid.y+6),caption,17,GOLD if sel else MINT,2*half,HORIZONTAL_ALIGNMENT_CENTER)
	for s in [-1,1]:
		arrow(Vector2(x+s*(half+14),mid.y),s,GOLD if sel else SOFT)

func lobby() -> void:
	var duel = game.duel
	var o := middle()
	draw_rect(Rect2(Vector2.ZERO,size),Color("04101aa6"))
	var box := Rect2(o,Vector2(946,640))
	draw_rect(box,Color("0a1a26fa"))
	draw_rect(Rect2(o+Vector2(473,0),Vector2(473,640)),Color("112935f3"))
	draw_rect(box.grow(-8),RULE,false,1)
	for x in [8,938]:
		for y in [8,632]:
			var p := o+Vector2(x,y)
			line(p,p+Vector2(40*signi(473-x),0),GOLD,2)
			line(p,p+Vector2(0,40*signi(320-y)),GOLD,2)
	if duel.phase=="connecting":
		emblem(o+Vector2(473,231))
		txt(o+Vector2(0,328),"Подключение к лобби…",30,IVORY,946,HORIZONTAL_ALIGNMENT_CENTER)
		button(0,"Отмена")
		return
	txt(o+Vector2(50,76),"Лобби",38)
	var loc := "Локальная сеть"
	if duel.is_host and not game.addresses.is_empty():
		loc = "Скопировано" if copied>0 else game.addresses[ip_index%game.addresses.size()]
		if game.addresses.size()>1: loc += "    ‹   ›"
		if selection==address_row: draw_rect(rect(address_row),SEA)
	elif not duel.is_host: loc = "Вы в сети"
	txt(o+Vector2(184,70),loc,17,MINT,237,HORIZONTAL_ALIGNMENT_RIGHT)
	txt(o+Vector2(512,68),"ПРАВИЛА МАТЧА",18,GOLD)
	txt(o+Vector2(752,68),"Версия  %02d" % duel.revision,14,SOFT,144,HORIZONTAL_ALIGNMENT_RIGHT)
	for x in [50,512]: line(o+Vector2(x,101),o+Vector2(x+382,101),RULE)
	txt(o+Vector2(50,139),"Счёт",17,SOFT)
	var mine := 0 if duel.is_host else 1
	txt(o+Vector2(145,139),"Вы   %d  :  %d   Соперник" % [duel.wins[mine],duel.wins[1-mine]],16,GOLD,283,HORIZONTAL_ALIGNMENT_RIGHT)
	txt(o+Vector2(512,373),"ДОПРОСЫ",17,GOLD)
	line(o+Vector2(619,367),o+Vector2(896,367),RULE)
	var field:bool = duel.config.mode==1
	var observer := "Оперативник" if field else "Снайпер"
	var task := "WASD   Ходьба     ·     T   Планшет с камерами" if field else "Вычислить шпиона среди гостей"
	for i in 2:
		var y := 237+i*78
		var me:bool = duel.is_host==(i==0)
		var ready_now:bool = duel.host_ready if i==0 else duel.guest_ready
		var status := "Готов" if ready_now else "Не готов"
		if i==1 and not duel.connected: status = "Нет игрока"
		var accent := MINT if ready_now else GOLD
		diamond(o+Vector2(61,y-8),9,accent)
		diamond(o+Vector2(61,y-8),4,INK)
		var spy:bool = duel.host_spy==(i==0)
		var role := "Шпион" if spy else observer
		txt(o+Vector2(86,y),role+("  ·  Вы" if me else ""),20)
		txt(o+Vector2(289,y-2),status,16,accent,139,HORIZONTAL_ALIGNMENT_RIGHT)
		txt(o+Vector2(86,y+28),"Цепочек до победы   %d из 6" % duel.config.chains if spy else task,15,SOFT)
	var hint := "Игра начнётся, когда оба будут готовы."
	if duel.is_host and not duel.connected: hint = "Передай второму игроку свой IPv4."
	if duel.error: hint = duel.error
	line(o+Vector2(50,362),o+Vector2(428,362),RULE)
	var help := "Детектор проверяет последний ответ."
	if duel.config.calls==0: help = "Допросы в этом матче отключены."
	elif duel.config.checks==0: help = "Допросы пройдут без детектора лжи."
	if not duel.error:
		if selection==stress_row: hint = "70+  ·  Часы чаще       90+  ·  Кашель"
		elif selection==staff_row: hint = "Персонал доступен в режиме «Снайпер»." if field else "Свидетели могут выдать шпиона снайперу."
		elif selection in [7,8,9,10]: hint = help
	txt(o+Vector2(50,539),hint,15,CORAL if duel.error else MINT,383)
	for i in RULES.size():
		var key:String = RULES[i]
		option(i+1,key,duel.config[key])
	button(exit_lobby_row,"В главное меню")
	var agreed:bool = duel.host_ready if duel.is_host else duel.guest_ready
	if duel.connected: button(0,"Снять готовность" if agreed else "Я готов")
	else:
		var wait_box := rect(0)
		draw_rect(wait_box,SEA)
		draw_rect(wait_box,RULE,false,1)
		draw_arc(wait_box.position+Vector2(29,27),8,clock*2,clock*2+4.3,24,GOLD,2,true)
		txt(wait_box.position+Vector2(53,34),"Ждём игрока…",18,SOFT)

func _draw() -> void:
	if not game: return
	if page=="lobby":
		lobby()
		return
	var o := left()
	if page=="salon":
		draw_texture_rect(shadow,Rect2(0,0,(o.x+436)/.64,size.y),false)
	else:
		poster.paint(self,clock)
	for s in [-1,1]:
		var edge := Vector2(26,26 if s==-1 else size.y-26)
		line(edge,edge+Vector2(65,0),GOLD)
		line(edge,edge+Vector2(0,-s*132),GOLD)
		line(edge+Vector2(6,-6*s),edge+Vector2(40,-6*s),RULE)
		line(edge+Vector2(6,-6*s),edge+Vector2(6,-80*s),RULE)
		diamond(edge+Vector2(0,-132*s),3,GOLD)
	line(Vector2(26,158),Vector2(26,size.y-158),RULE)
	emblem(o+Vector2(197,81))
	if page=="salon":
		draw_salon(o)
		return
	if page=="home":
		title(o+Vector2(0,136))
		for i in HOME.size(): button(i,HOME[i],true)
		button(6,"Гости особняка",true)
		line(o+Vector2(0,429),o+Vector2(394,429),RULE)
		if notice.is_empty(): txt(o+Vector2(0,631),HINTS[selection],15,SOFT,449)
	elif page=="training":
		txt(o+Vector2(0,148),"Тренировка",42)
		txt(o+Vector2(1,185),"Выбери роль для одиночной игры",17,SOFT)
		role_card(0,"Шпион","Заверши пять цепочек из шести.","Освой маскировку без соперника.")
		role_card(1,"Снайпер","Вычисли шпиона среди гостей.","За него играет бот.")
		role_card(2,"Контрразведка","Оперативник против бота.","Камеры, охрана и допросы.")
		option(3,"routes",training_routes)
		option(4,"venue",training_venue)
		button(5,"В главное меню")
	elif page=="controls":
		txt(o+Vector2(0,159),"Управление снайпером",28)
		for i in 10:
			var box := rect(i)
			var active := i==selection
			draw_rect(box,GOLD if active else Color("122e3bee"))
			txt(box.position+Vector2(14,22),game.controls.LABELS[i],15,INK if active else IVORY)
			var key:String = "Нажми клавишу…" if i==capture else game.controls.label(i)
			txt(box.position+Vector2(245,22),key,15,INK if active else MINT,175,HORIZONTAL_ALIGNMENT_RIGHT)
		button(10,"Восстановить по умолчанию")
		button(11,"Назад")
		if not notice: txt(o+Vector2(0,631),"Esc   Отмена" if capture>=0 else "Выбери действие и нажми клавишу или кнопку мыши.",14,SOFT)
	elif page=="settings":
		txt(o+Vector2(0,192),"Настройки",42)
		for i in PREFS.size():
			var key:String = PREFS[i]
			option(i,key,int(game.settings[key]))
		button(PREFS.size(),"Управление снайпером")
		button(PREFS.size()+1,"Назад")
		txt(o+Vector2(0,630),"В паузе музыку можно изменить клавишами J и ← →." if selection in [4,5] else "Настройки сохраняются автоматически.",14,SOFT)
	elif page=="exit":
		txt(o+Vector2(0,192),"Выйти из игры?",41)
		button(0,"Остаться")
		button(1,"Выйти")
	else:
		var watch := page=="watch"
		txt(o+Vector2(0,192),"Стать зрителем" if watch else "Войти в лобби",41)
		txt(o+Vector2(0,247),"Наблюдай за игрой со свободной камерой." if watch else "Роль зависит от режима в лобби.",17,SOFT)
		txt(o+Vector2(0,303),"IPv4 ведущего",16,GOLD)
		button(0,"Подключиться")
		button(1,"Назад")
		txt(o+Vector2(0,570),"Локальная сеть     /     TCP %d" % (28731 if watch else 28732),14,SOFT)
	if notice: txt(o+Vector2(0,631),notice,15,CORAL,471)
	line(o+Vector2(0,656),o+Vector2(394,656),RULE)
	var keys := "↑ ↓    Выбор     ·     Enter    ОК     ·     Esc    Назад"
	if page=="home" and preload("res://src/archive.gd").exists(): keys = "F9     Открыть последний повтор   →"
	if page=="settings": keys = "↑ ↓    Выбор     ·     ← →    Изменить     ·     Esc    Назад"
	txt(o+Vector2(0,684),keys,13,SOFT)
	txt(o+Vector2(319,684),ProjectSettings.get_setting("application/config/version",""),14,GOLD,75,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_salon(o:Vector2) -> void:
	txt(o+Vector2(0,178),"Гости особняка",40)
	var role:String = salon.ROLES.get(salon.index,"guest")
	txt(o+Vector2(2,212),salon.TITLES[role],19,MINT)
	var labels := ["Персонаж","Действие","Масштаб","Поворот"]
	var values := ["%02d / %02d" % [salon.index+1,salon.LOOKS.size()],salon.LABELS[salon.action],"%d %%" % roundi(226/salon.distance),"%d°" % posmod(roundi(rad_to_deg(salon.spin)),360)]
	for i in 4:
		var b := rect(i)
		var center := b.get_center()
		var tone := INK if i==selection else GOLD
		draw_rect(b,GOLD if i==selection else SEA)
		draw_rect(b,RULE,false)
		txt(Vector2(b.position.x+19,center.y+6),labels[i],18,INK if i==selection else SOFT)
		for s in [-1,1]: arrow(center+Vector2(93+s*86,0),s,tone)
		txt(center+Vector2(12,6),values[i],18,tone,162,HORIZONTAL_ALIGNMENT_CENTER)
	button(4,"В главное меню")
	line(o+Vector2(0,608),o+Vector2(406,608),RULE)
	txt(o+Vector2(0,640),"ЛКМ или Q / E    Поворот     ·     Колесо    Масштаб",15,SOFT)
	txt(o+Vector2(0,671),"Пробел    Действие     ·     Esc    Назад",15,SOFT)
