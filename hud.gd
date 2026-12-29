extends Control
const GOLD := Color("f6c477")
const LIGHT := Color("fff3db")
const MUTED := Color("b7c8ca")
const PANEL := Color("101928ed")
const MINT := Color("81dbc2")
var sim
var font := ThemeDB.fallback_font
var show_stats := true
var results := ""
const CORAL := Color("ff9a79")
var address := LineEdit.new()
var selection := 0

func setup(game) -> void:
	sim = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(address)
	address.placeholder_text = "IPv4 ведущего"
	address.text = "127.0.0.1"
	address.max_length = 15
	address.size = Vector2(307,48)
	address.add_theme_font_size_override("font_size",19)
	address.text_submitted.connect(func(_value): activate(0))
	address.hide()

func menu_open(on:bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	selection = 0
	address.hide()
	if not on: sim.stream.error = ""

func join_form(on:bool) -> void:
	if not on and not sim.viewer:
		sim.stream.close()
		sim.stream.error = ""
	selection = 0
	address.visible = on
	if on:
		address.position = size*.5+Vector2(-388,-53)
		address.grab_focus()
		address.select_all()
	queue_redraw()

func choices() -> Array:
	if address.visible:
		return [["Подключиться","ENTER"],["Назад","ESC"]]
	if sim.viewer:
		if not sim.stream.link: return [["К тренировке","R"]]
		return [["Продолжить","ESC"],["Покинуть трансляцию","R"]]
	if sim.stream.listener.is_listening():
		return [["Продолжить","ESC"],["Закрыть трансляцию","F6"],["Начать заново","R"]]
	return [["Продолжить","ESC"],["Открыть трансляцию","F6"],["Стать зрителем","F7"],["Начать заново","R"]]

func activate(i:int) -> void:
	if address.visible:
		if i==1: join_form(false)
		elif not sim.stream.link: sim.connect_view(address.text)
		return
	match choices()[i][1]:
		"ESC": sim.pause_game(false)
		"F6": sim.toggle_stream()
		"F7": join_form(true)
		"R": sim.restart()
	queue_redraw()

func menu_key(e:InputEventKey) -> void:
	if address.visible: return
	match e.keycode:
		KEY_UP: selection = posmod(selection-1,choices().size())
		KEY_DOWN: selection = (selection+1)%choices().size()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: activate(selection)
		KEY_F6:
			sim.toggle_stream()
			selection = 0
		KEY_F7:
			if not sim.viewer and not sim.stream.listener.is_listening(): join_form(true)
	queue_redraw()

func button_rect(i:int) -> Rect2:
	return Rect2(size*.5+Vector2(-388,10+i*52 if address.visible else -53+i*52),Vector2(312,44))

func _gui_input(e:InputEvent) -> void:
	if not sim or not sim.paused: return
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		for i in choices().size():
			if button_rect(i).has_point(e.position):
				selection = i
				if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT: activate(i)
				queue_redraw()
				return


func line_at(x:float,y:float,s:String,tint:=LIGHT,px:=16) -> void:
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func center(y:float,s:String,tint:=LIGHT,px:=16) -> void:
	line_at((size.x-font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)*.5,y,s,tint,px)

func _draw() -> void:
	if not sim: return
	if sim.paused:
		menu()
		return
	if sim.viewer:
		spectator()
		return
	var t = sim.run
	var w := size.x
	var h := size.y
	draw_rect(Rect2(24,22,307,196),PANEL)
	draw_rect(Rect2(24,22,3,196),GOLD)
	line_at(43,54,"B L I N D   S P O T",GOLD,20)
	line_at(237,53,"ТЕСТ  02.1",MUTED,13)
	line_at(43,84,"Приём   /   "+sim.player.room,LIGHT,18)
	draw_line(Vector2(43,99),Vector2(310,99),Color("ffffff33"))
	for i in 3:
		var y := 126+i*32
		var mark := Rect2(45,y-12,11,11)
		draw_rect(mark,MINT if t.done[i] else GOLD,t.done[i])
		line_at(68,y,t.JOBS[i],MUTED if t.done[i] else LIGHT,15)
		var room:String = t.ROOMS[i]
		line_at(311-font.get_string_size(room,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,y,room,MUTED,13)
	if sim.stream.listener.is_listening():
		draw_rect(Rect2(24,222,307,37),PANEL)
		draw_circle(Vector2(46,240),4,CORAL)
		line_at(60,246,"В эфире     /     Зрители   %d из 8" % sim.stream.clients.size(),LIGHT,15)
	if show_stats:
		draw_rect(Rect2(w-260,22,236,64),PANEL)
		line_at(w-246,47,"%d FPS     /     %d NPC" % [Engine.get_frames_per_second(),sim.people.size()-1],MINT)
		line_at(w-246,71,results if results else "F3   Скрыть       F4   Замер 20 с",MUTED,13)
	var tip := "TAB   План особняка       CTRL   Автопилот       F1   Помощь"
	if sim.stream.error: tip = sim.stream.error
	elif t.cough_left>0: tip = "Задание сорвано   ·   Кашель   %.1f с" % t.cough_left
	elif t.release_required: tip = "Отпусти E, чтобы повторить попытку"
	elif sim.pilot>0:
		tip = "Автопилот   ·   %d с       WASD   Взять управление" % ceili(sim.pilot)
	elif sim.station>=0:
		var i:int = sim.station
		tip = "F   "+t.COVERS[i]
		if not t.done[i]: tip+="       E   Удерживать  /  "+t.JOBS[i]
	elif sim.blocked_nearby():
		tip = "Архив закрыт для гостей"
	elif sim.cover_time>0: tip = "Обычное действие"
	if t.final_left>=0: tip = "Сохраняйте прикрытие     /     %02d" % ceili(t.final_left)
	draw_rect(Rect2(w*.5-310,h-80,620,48),PANEL)
	center(h-50,tip,CORAL if t.cough_left>0 else (GOLD if t.final_left>=0 else LIGHT),17)
	if t.progress>0: draw_rect(Rect2(w*.5-310,h-36,620*t.progress/t.DURATION,4),GOLD)
	if Input.is_physical_key_pressed(KEY_TAB): plan()
	if t.finished:
		draw_rect(Rect2(Vector2.ZERO,size),Color("08101ca9"))
		draw_rect(Rect2(w*.5-300,h*.5-162,600,324),PANEL)
		center(h*.5-110,"ТРЕНИРОВКА ЗАВЕРШЕНА",GOLD,22)
		center(h*.5-42,"3 из 3 заданий    ·    %.1f с" % t.elapsed,LIGHT,24)
		center(h*.5+16,"Прервано попыток     /     %d" % t.failures,MUTED)
		center(h*.5+129,"R   Начать заново",GOLD)

func spectator() -> void:
	var v = sim.viewer
	if v.hide_ui: return
	var status := "В ЭФИРЕ"
	if v.finished: status = "ТРЕНИРОВКА ЗАВЕРШЕНА"
	elif v.frozen: status = "ВЕДУЩИЙ НА ПАУЗЕ"
	draw_rect(Rect2(24,22,348,90),PANEL)
	draw_circle(Vector2(47,48),5,MINT if v.finished else CORAL)
	line_at(63,53,status,GOLD,14)
	line_at(288,53,"%02d:%02d" % [v.elapsed/60,v.elapsed%60],MUTED,15)
	line_at(44,88,"Свободная камера" if v.target<0 else "Персонаж   /   %02d" % (v.target+1),LIGHT,21)
	var tip := "WASD   Полёт     Q / E   Высота     Shift   Быстрее     Пробел   Следить     H   Скрыть"
	if v.target>=0: tip = "C / V   Смена персонажа      Пробел   Свободная камера      H   Скрыть"
	draw_rect(Rect2(size.x*.5-394,size.y-80,788,48),PANEL)
	center(size.y-50,tip,LIGHT,16)

func menu() -> void:
	var view := sim.viewer!=null
	var host:bool = sim.stream.listener.is_listening()
	var join := address.visible
	var o := size*.5-Vector2(438,236)
	draw_rect(Rect2(Vector2.ZERO,size),Color("060d19ab"))
	draw_set_transform(o)
	draw_rect(Rect2(5,9,876,472),Color("05091066"))
	draw_rect(Rect2(0,0,876,472),Color("101c2afc"))
	draw_rect(Rect2(405,1,470,470),Color("162636"))
	draw_rect(Rect2(8,8,860,456),Color("ceaa705c"),false,1)
	for x in [8,868]:
		for y in [8,464]:
			draw_line(Vector2(x,y),Vector2(x+34*signi(438-x),y),GOLD,2)
			draw_line(Vector2(x,y),Vector2(x,y+34*signi(236-y)),GOLD,2)
	# The brass motif repeats the seven bars in the gallery.
	for i in 7:
		var height := 39-absf(i-3)*9
		draw_rect(Rect2(51+i*5,59-height*.5,2.5,height),GOLD if i%2 else CORAL)
	line_at(103,66,"B L I N D   S P O T",GOLD,19)
	line_at(49,135,"Эфир" if join else ("Зритель" if view else "Пауза"),LIGHT,46)
	if join: address.position = o+Vector2(50,183)
	var entries := choices()
	for i in entries.size():
		var rect := button_rect(i)
		rect.position -= o
		var sel := i==selection
		draw_rect(rect,GOLD if sel else Color("203041"))
		var label:String = entries[i][0]
		if join and sim.stream.link and i==0: label = "Подключение…"
		line_at(65,rect.position.y+28,label,Color("101c2a") if sel else LIGHT,17)
		var key:String = entries[i][1]
		line_at(345-font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,rect.position.y+27,key,Color("463422") if sel else MUTED,13)
	var info := "Тренировка    /    %02d:%02d" % [int(sim.run.elapsed)/60,int(sim.run.elapsed)%60]
	if host:
		info = "В эфире     /     %d из 8 зрителей" % sim.stream.clients.size()
		if not sim.stream.addresses.is_empty():
			line_at(50,401,"IPv4   " + "   ".join(sim.stream.addresses.slice(0,2)),LIGHT,14)
	if join: info = "Локальная сеть    /    TCP 28731"
	if view: info = "Меню зрителя не прерывает эфир"
	if sim.stream.error: info = sim.stream.error
	line_at(50,428,info,CORAL if sim.stream.error else MINT,15)
	line_at(448,66,"К А К   С М О Т Р Е Т Ь" if join else "У П Р А В Л Е Н И Е",GOLD,15)
	draw_line(Vector2(448,89),Vector2(823,89),Color("ffffff33"))
	var hints := [["WASD","Ходьба"],["Мышь  /  ← ↑ ↓ →","Поворот камеры"],["ПКМ, удерживать","Осмотреться на ходу"],["Колесо  /  СКМ","Зум  /  сброс камеры"],["E, удерживать","Выполнить задание"],["F  /  Ctrl","Имитация  /  автопилот"],["Tab","План особняка"],["F3  /  F4","Статистика  /  замер FPS"]]
	var note := ["Если прервать задание, шпион закашляется.","Повторить попытку можно через 1,25 с."]
	if view or join:
		hints = [["WASD","Полёт камеры"],["Q  /  E","Ниже  /  выше"],["Shift","Ускорение"],["Мышь  /  колесо","Поворот  /  зум"],["Пробел","Слежение  /  полёт"],["C  /  V","Смена персонажа"],["H","Скрыть интерфейс"],["Esc","Меню зрителя"]]
		note = ["Ведущий открывает трансляцию по F6.","Вход в эфир завершит твою тренировку."] if join else ["Зритель не управляет персонажами.","Задания шпиона скрыты."]
	elif host:
		note = ["Зрители могут войти по твоему IPv4 через F7.","Доступ без пароля. F6 закроет трансляцию."]
	for i in hints.size():
		line_at(448,122+i*32,hints[i][0],MINT,15)
		line_at(612,122+i*32,hints[i][1],LIGHT,15)
	draw_line(Vector2(448,375),Vector2(823,375),Color("ffffff33"))
	for i in 2: line_at(448,406+i*23,note[i],MUTED,15)
	draw_set_transform(Vector2.ZERO)

func plan() -> void:
	var o := size*.5
	var scale_m := 24.0
	draw_rect(Rect2(o-Vector2(352,259),Vector2(704,518)),PANEL)
	for rect in sim.house.walls:
		draw_rect(Rect2(o+rect.position*scale_m,rect.size*scale_m),MUTED)
	for i in 3:
		var pos:Vector2 = o+sim.house.tables[i]*scale_m
		draw_circle(pos,7,MINT if sim.run.done[i] else GOLD)
		line_at(pos.x-42,pos.y-18,sim.run.ROOMS[i],LIGHT,14)
	line_at(o.x+174,o.y-142,"Архив  /  закрыт",MUTED,14)
	var me:Vector2 = o+sim.player.place*scale_m
	draw_circle(me,7,Color.WHITE)
	draw_line(me,me+Vector2.UP.rotated(-sim.yaw-sim.orbit)*24,MINT,3)
	center(o.y+241,"Белая точка — вы      /      Золотая — задание",MUTED,14)
