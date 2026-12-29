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
	if sim.end_screen():
		if sim.in_match() and not sim.duel.connected: return [["Главное меню","ESC"]]
		return [["Вернуться в лобби" if sim.in_match() else "Начать заново","R"],["Главное меню","ESC"]]
	var home := ["Главное меню","M"]
	if sim.in_match():
		var vote := "Вернуться в лобби"
		if sim.duel.wants_lobby(false): vote = "Подтвердить возврат"
		if sim.duel.wants_lobby(true): vote = "Отменить запрос"
		return [["Продолжить","ESC"],[vote,"L"],["Покинуть матч","M"]]
	if sim.viewer:
		if not sim.stream.link: return [home]
		return [["Продолжить","ESC"],home]
	if sim.stream.listener.is_listening():
		return [["Продолжить","ESC"],["Закрыть трансляцию","F6"],["Начать заново","R"],home]
	return [["Продолжить","ESC"],["Открыть трансляцию","F6"],["Стать зрителем","F7"],["Начать заново","R"],home]

func primary() -> void:
	if sim.in_match(): sim.return_lobby()
	else: sim.restart()

func activate(i:int) -> void:
	if address.visible:
		if i==1: join_form(false)
		elif not sim.stream.link: sim.connect_view(address.text)
		return
	if i>=choices().size(): return
	match choices()[i][1]:
		"ESC":
			if sim.end_screen(): sim.home()
			else: sim.pause_game(false)
		"F6": sim.toggle_stream()
		"F7": join_form(true)
		"R": primary()
		"M": sim.home()
		"L": sim.duel.vote_lobby()
	selection = 0
	queue_redraw()

func menu_key(e:InputEventKey) -> void:
	if address.visible: return
	if e.physical_keycode==KEY_L and sim.in_match():
		sim.duel.vote_lobby()
		return
	if e.physical_keycode==KEY_M:
		sim.home()
		return
	if e.physical_keycode==KEY_R and (sim.end_screen() or sim.screen=="training"):
		primary()
		return
	match e.keycode:
		KEY_UP: selection = posmod(selection-1,choices().size())
		KEY_DOWN,KEY_TAB: selection = (selection+1)%choices().size()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: activate(selection)
		KEY_F6:
			if not sim.end_screen(): sim.toggle_stream()
			selection = 0
		KEY_F7:
			if sim.screen=="training" and not sim.end_screen() and not sim.stream.listener.is_listening(): join_form(true)
	queue_redraw()

func button_rect(i:int) -> Rect2:
	if sim.end_screen(): return Rect2(size*.5+Vector2(-169,37+i*56),Vector2(338,46))
	return Rect2(size*.5+Vector2(-388,10+i*52 if address.visible else -79+i*47),Vector2(312,41))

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
	if sim.screen=="waiting":
		draw_rect(Rect2(Vector2.ZERO,size),Color("091825dd"))
		center(size.y*.5-10,"Подключение к трансляции…",GOLD,26)
		center(size.y*.5+42,"Esc    Отмена",MUTED,17)
		return
	if sim.end_screen():
		results_menu()
		return
	if sim.paused:
		menu()
		return
	if sim.in_match():
		var final:bool = sim.duel.final_phase
		var timer := ceili(sim.duel.final_left if final else sim.duel.time_left)
		draw_rect(Rect2(size.x*.5-100,22,200,60),PANEL)
		center(44,"ПРИКРЫТИЕ" if final else "ДО КОНЦА МАТЧА",CORAL if final else MUTED,12)
		center(71,"%02d:%02d" % [timer/60,timer%60],GOLD,22)
		if sim.duel.wants_lobby(false):
			draw_rect(Rect2(size.x*.5-184,151,368,38),PANEL)
			center(176,"Предложен возврат в лобби    ·    Esc",MINT,16)
	if (sim.scope or sim.viewer) and show_stats:
		draw_rect(Rect2(size.x-260,105,236,63),PANEL)
		line_at(size.x-246,129,"%d FPS     /     %d NPC" % [Engine.get_frames_per_second(),sim.people.size()-1],MINT)
		line_at(size.x-246,152,results if results else "F3   Скрыть       F4   Замер 20 с",MUTED,13)
	if sim.scope:
		sim.scope.draw(self,sim)
		if Input.is_physical_key_pressed(KEY_TAB): plan()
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
	line_at(237,53,"ШПИОН" if sim.in_match() else "0.3.0",MUTED,13)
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
	elif sim.social>=0: tip = "F   "+sim.SOCIAL[sim.social][3]
	elif sim.blocked_nearby():
		tip = "Архив закрыт для гостей"
	elif sim.cover_time>0: tip = "Обычное действие"
	if t.final_left>=0: tip = "Сохраняйте прикрытие     /     %02d" % ceili(t.final_left)
	draw_rect(Rect2(w*.5-310,h-80,620,48),PANEL)
	center(h-50,tip,CORAL if t.cough_left>0 else (GOLD if t.final_left>=0 else LIGHT),17)
	if t.progress>0: draw_rect(Rect2(w*.5-310,h-36,620*t.progress/t.DURATION,4),GOLD)
	if Input.is_physical_key_pressed(KEY_TAB): plan()

func results_menu() -> void:
	var c := size*.5
	var duel = sim.duel
	var match_over:bool = sim.in_match()
	var title := "Тренировка завершена"
	var detail := "3 из 3 заданий    ·    %.1f с    ·    Срывов   %d" % [sim.run.elapsed,sim.run.failures]
	var badge := "О С О Б Н Я К     /     И Т О Г И"
	if match_over:
		var won:bool = (duel.winner=="spy")==duel.is_host
		title = "Победил шпион" if duel.winner=="spy" else "Победил снайпер"
		badge = "П О Б Е Д А" if won else "П О Р А Ж Е Н И Е"
		detail = "%s     ·     Шпион   № %02d" % [duel.reason,duel.spy_index+1]
	draw_rect(Rect2(Vector2.ZERO,size),Color("060d19ab"))
	draw_rect(Rect2(c-Vector2(324,186),Vector2(648,372)),Color("0c1a28fd"))
	draw_rect(Rect2(c-Vector2(316,178),Vector2(632,356)),Color("ceaa705c"),false,1)
	center(c.y-124,badge,GOLD,14)
	center(c.y-60,title,LIGHT,34)
	center(c.y-12,detail,MUTED,17)
	if match_over and not duel.connected:
		center(c.y+123,"Второй игрок вышел",MUTED,15)
		selection = 0
	for i in choices().size():
		var rect := button_rect(i)
		var sel := i==selection
		draw_rect(rect,GOLD if sel else Color("203041"))
		center(rect.position.y+29,choices()[i][1]+"     "+choices()[i][0],Color("101c2a") if sel else LIGHT,17)

func spectator() -> void:
	var v = sim.viewer
	if v.hide_ui: return
	var status := "В ЭФИРЕ"
	if v.finished: status = "ИГРА ЗАВЕРШЕНА"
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
	var title := "Эфир" if join else ("Зритель" if view else "Пауза")
	if sim.in_match(): title = "Матч"
	line_at(49,129,title,LIGHT,43)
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
	if sim.in_match():
		info = "Матч продолжается во время меню"
		if sim.duel.wants_lobby(true): info = "Ожидаем согласия второго игрока"
		elif sim.duel.wants_lobby(false): info = "Второй игрок зовёт в лобби"
		line_at(50,396,"Для возврата нужно согласие обоих.",MUTED,14)
	if sim.stream.error: info = sim.stream.error
	line_at(50,428,info,CORAL if sim.stream.error else MINT,15)
	line_at(448,66,"К А К   С М О Т Р Е Т Ь" if join else "У П Р А В Л Е Н И Е",GOLD,15)
	draw_line(Vector2(448,89),Vector2(823,89),Color("ffffff33"))
	var hints := [["WASD","Ходьба"],["Мышь  /  ← ↑ ↓ →","Поворот камеры"],["ПКМ, удерживать","Осмотреться на ходу"],["Колесо  /  СКМ","Зум  /  сброс камеры"],["E, удерживать","Выполнить задание"],["F  /  Ctrl","Имитация  /  автопилот"],["Tab","План особняка"],["F3  /  F4","Статистика  /  замер FPS"]]
	var note := ["Если прервать задание, шпион закашляется.","Повторить попытку можно через 1,25 с."]
	if sim.scope:
		hints = [["Мышь","Вести прицел"],["1–7","Выбрать ракурс"],["Q  /  E","Сменить ракурс"],["Колесо","Изменить зум"],["ЛКМ","Поставить метку"],["Пробел, 0,85 с","Обвинить цель"],["Tab","План особняка"],["СКМ","Сбросить ракурс"]]
		note = ["Удерживай прицел на одном персонаже.","Следи за жестами и слушай звуки."]
	elif sim.in_match():
		note = ["Выполни три задания и продержись ещё 20 с.","Срыв задания выдаст тебя кашлем."]
	elif view or join:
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
	var panel := size*.5-Vector2(315,320)
	var o := size*.5-Vector2(0,84)
	var scale_m := 21.0
	draw_rect(Rect2(panel,Vector2(630,640)),Color("081725fa"))
	draw_rect(Rect2(panel+Vector2(6,6),Vector2(618,628)),Color("ceaa705c"),false,1)
	for rect in sim.house.walls:
		draw_rect(Rect2(o+rect.position*scale_m,rect.size*scale_m),MUTED)
	for room in [[-9.5,13.2,"Салон"],[0,13.2,"Зимний сад"],[9.5,13.2,"Музыкальный зал"],[9.5,-5.7,"Архив"],[0,0,"Галерея"],[-9.5,0,"Бар"],[9.5,0,"Библиотека"]]:
		var label:String = room[2]
		var point := o+Vector2(room[0],room[1])*scale_m
		var w := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		draw_rect(Rect2(point-Vector2(w*.5+7,13),Vector2(w+14,26)),PANEL)
		line_at(point.x-w*.5,point.y+5,label,LIGHT,14)
	if sim.scope:
		for i in sim.scope.POSTS.size():
			var post:Vector3 = sim.scope.POSTS[i][1]
			var pt := o+Vector2(post.x,post.z)*scale_m
			draw_circle(pt,11,MINT if i==sim.scope.index else GOLD)
			line_at(pt.x-4,pt.y+5,str(i+1),PANEL,14)
		center(panel.y+615,"Клавиши 1–7    /    Выбрать ракурс",MUTED,15)
	else:
		for i in 3:
			var pos:Vector2 = o+sim.house.tables[i]*scale_m
			draw_circle(pos,7,MINT if sim.run.done[i] else GOLD)
		var me:Vector2 = o+sim.player.place*scale_m
		draw_circle(me,7,Color.WHITE)
		draw_line(me,me+Vector2.UP.rotated(-sim.yaw-sim.orbit)*24,MINT,3)
		center(panel.y+615,"Белая точка — вы      /      Золотая — задание",MUTED,14)
