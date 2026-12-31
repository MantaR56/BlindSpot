extends Control
const GOLD := Color("f6c477")
const LIGHT := Color("fff3db")
const MUTED := Color("b7c8ca")
const PANEL := Color("101928ed")
const MINT := Color("81dbc2")
const SpyPortrait = preload("res://src/spy_portrait.gd")
var reveal:SpyPortrait
var sim
var font := ThemeDB.fallback_font
var show_stats := true
var results := ""
const CORAL := Color("ff9a79")
var address := LineEdit.new()
var selection := 0
var music_drag := false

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
	resized.connect(_place_address)
	address.hide()

func menu_open(on:bool) -> void:
	music_drag = false
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	selection = 0
	address.hide()
	if not on: sim.stream.error = ""

func _place_address() -> void:
	address.position = size*.5+Vector2(-388,-53)

func join_form(on:bool) -> void:
	if not on and not sim.viewer:
		sim.stream.close()
		sim.stream.error = ""
	selection = 0
	address.visible = on
	if on:
		_place_address()
		address.grab_focus()
		address.select_all()
	queue_redraw()

func choices() -> Array:
	if address.visible:
		return [["Подключиться","ENTER"],["Назад","ESC"]]
	if sim.end_screen():
		if sim.in_match() and not sim.duel.connected: return [["Главное меню","ESC"]]
		return [["Реванш в лобби" if sim.in_match() else "Начать заново","R"],["Главное меню","ESC"]]
	var home := ["Главное меню","M"]
	if sim.in_match():
		var vote := "Вернуться в лобби"
		if sim.duel.wants_lobby(false): vote = "Подтвердить возврат"
		if sim.duel.wants_lobby(true): vote = "Отменить запрос"
		return [["Продолжить","ESC"],[vote,"L"],["Покинуть матч","M"]]
	if sim.practice:
		return [["Продолжить","ESC"],["Закрыть трансляцию" if sim.stream.listener.is_listening() else "Открыть трансляцию","F6"],["Начать заново","R"],home]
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
	sim.audio.play("click")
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
	if not sim.end_screen():
		if e.physical_keycode==KEY_J:
			toggle_music()
			return
		if e.keycode in [KEY_LEFT,KEY_RIGHT]:
			change_music(5 if e.keycode==KEY_RIGHT else -5)
			return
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
			if sim.screen=="training" and not sim.practice and not sim.end_screen() and not sim.stream.listener.is_listening(): join_form(true)
	queue_redraw()

func clear_reveal() -> void:
	if reveal:
		reveal.queue_free()
		reveal = null

func reveal_spy() -> void:
	if reveal or not sim.in_match() or sim.duel.phase!="result": return
	# The spy owns local row zero. The other player has shuffled public rows.
	var id:int = 0 if sim.duel.is_spy() else sim.duel.spy_index
	if id<0 or id>=sim.people.size(): return
	reveal = SpyPortrait.new()
	reveal.setup(sim.people[id])
	add_child(reveal)

func result_offset() -> Vector2:
	return Vector2(148,0) if reveal else Vector2.ZERO

func draw_reveal(p:Vector2) -> void:
	var box := Rect2(p,Vector2(280,472))
	draw_rect(box,Color("0c1a28fd"))
	draw_rect(box.grow(-8),Color("ceaa705c"),false,1)
	var photo := Rect2(p+Vector2(8,8),Vector2(264,396))
	draw_rect(photo,Color("163341"))
	for i in 3:
		draw_arc(p+Vector2(140,193),109+i*6,0,TAU,96,Color("eac38338"),1,true)
	draw_texture_rect(reveal.get_texture(),photo,false)
	draw_line(p+Vector2(8,404),p+Vector2(272,404),GOLD,2)
	draw_string(font,p+Vector2(0,443),"Ш П И О Н     /     № %02d" % (sim.duel.spy_index+1),HORIZONTAL_ALIGNMENT_CENTER,280,18,GOLD)

func button_rect(i:int) -> Rect2:
	if sim.end_screen(): return Rect2(size*.5+result_offset()+Vector2(-169,37+i*56),Vector2(338,46))
	return Rect2(size*.5+Vector2(-388,10+i*52 if address.visible else -79+i*47),Vector2(312,41))

func toggle_music() -> void:
	sim.setting("play_music",not sim.settings.play_music)
	queue_redraw()

func change_music(step:int) -> void:
	sim.setting("music",clampi(sim.settings.music+step,0,100))
	queue_redraw()

func music_bar() -> void:
	draw_rect(Rect2(0,482,876,58),Color("101c2afc"))
	draw_rect(Rect2(0,482,3,58),GOLD)
	line_at(23,517,"Музыка в игре",LIGHT,17)
	var on:bool = sim.settings.play_music
	draw_rect(Rect2(174,494,122,34),MINT if on else Color("273e50"))
	line_at(189,517,"J    Включена" if on else "J    Выкл.",PANEL if on else LIGHT,15)
	line_at(329,517,"Громкость",LIGHT,16)
	line_at(462,517,"−",GOLD,21)
	draw_rect(Rect2(500,509,238,4),Color("425461"))
	var width:float = 238*sim.settings.music*.01
	draw_rect(Rect2(500,509,width,4),GOLD)
	draw_circle(Vector2(500+width,511),6,GOLD)
	line_at(761,517,"+",GOLD,20)
	line_at(797,517,"%d %%" % sim.settings.music,LIGHT,15)

func _gui_input(e:InputEvent) -> void:
	if not sim or not sim.paused: return
	if sim.end_screen() and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and Rect2(size*.5+Vector2(-150,143),Vector2(300,34)).has_point(e.position):
		sim.review.open(sim)
		return
	if music_drag:
		if e is InputEventMouseButton and not e.pressed: music_drag = false
		if e is InputEventMouseMotion:
			music_drag = (e.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0
			if music_drag:
				var x:float = e.position.x-size.x*.5+438
				sim.setting("music",clampi(roundi((x-500)/238*20)*5,0,100))
				queue_redraw()
				return
	if not address.visible and not sim.end_screen() and e is InputEventMouseButton and e.pressed:
		var pos:Vector2 = e.position-size*.5+Vector2(438,236)
		if Rect2(0,482,876,58).has_point(pos):
			if e.button_index==MOUSE_BUTTON_LEFT:
				if pos.x<305: toggle_music()
				elif pos.x>=488 and pos.x<=750:
					music_drag = true
					sim.setting("music",clampi(roundi((pos.x-500)/238*20)*5,0,100))
					queue_redraw()
				elif pos.x>=750: change_music(5)
				elif pos.x>=438: change_music(-5)
			elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				change_music(5 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -5)
			accept_event()
			return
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

func spy_clock() -> String:
	var final:bool = sim.run.final_left>=0
	var left := ceili(sim.run.final_left if final else sim.duel.time_left)
	if left==0 and not final and not sim.in_match(): return "Без лимита"
	return ("Прикрытие  " if final else "Осталось  ")+"%02d:%02d" % [left/60,left%60]

func _draw() -> void:
	if not sim: return
	if sim.screen=="waiting":
		draw_rect(Rect2(Vector2.ZERO,size),Color("091825dd"))
		center(size.y*.5-10,"Подключение к трансляции…",GOLD,26)
		center(size.y*.5+42,"Esc    Отмена",MUTED,17)
		return
	if sim.review.active:
		if sim.review.spatial: sim.review.cinema.draw(self,sim.review)
		else: plan()
		return
	if sim.end_screen():
		results_menu()
		return
	if sim.paused:
		menu()
		return
	if sim.duel.interview>=0:
		interview_panel()
		return
	if sim.scope and sim.duel.config.mode and sim.scope.tablet.opened:
		sim.scope.tablet.draw(self,sim)
		sim.scope.draw(self,sim)
		return
	if sim.duel.warmup>0 and (sim.in_match() or sim.screen=="training" and not sim.viewer):
		var x := size.x*.5
		draw_rect(Rect2(x-182,100,364,55),PANEL)
		center(122,"%s     /     %02d" % ["ОСМОТР ТЕРРАСЫ" if sim.house.terrace else "ОСМОТР ОСОБНЯКА",ceili(sim.duel.warmup)],GOLD,16)
		center(144,"Tab   План     ·     Задания и обвинения закрыты",MUTED,13)
	sim.party.draw_speakers(self,sim)
	if sim.in_match() and sim.duel.is_spy() and not sim.duel.config.mode:
		preload("res://src/aim.gd").draw(self,sim.camera,sim.duel.aim,sim.duel.origin)
	if sim.scope:
		var final:bool = sim.duel.final_phase
		var timer := ceili(sim.duel.final_left if final else sim.duel.time_left)
		draw_rect(Rect2(size.x*.5-100,22,200,60),PANEL)
		center(44,"ПРИКРЫТИЕ" if final else ("ТРЕНИРОВКА" if sim.practice else "ДО КОНЦА МАТЧА"),CORAL if final else MUTED,12)
		center(71,"%02d:%02d" % [timer/60,timer%60],GOLD,22)
	if sim.in_match() and sim.duel.wants_lobby(false):
		draw_rect(Rect2(size.x*.5-184,151,368,38),PANEL)
		center(176,"Предложен возврат в лобби    ·    Esc",MINT,16)
	if (sim.scope or sim.viewer) and show_stats:
		draw_rect(Rect2(size.x-260,105,236,63),PANEL)
		line_at(size.x-246,129,"%d FPS     /     %d NPC" % [Engine.get_frames_per_second(),sim.people.size()-1],MINT)
		line_at(size.x-246,152,results if results else "F3   Скрыть       F4   Замер 20 с",MUTED,13)
	if sim.scope:
		sim.scope.draw(self,sim)
		sim.security_panel.paint(self,sim)
		if not sim.scope.journal.opened and Input.is_physical_key_pressed(KEY_TAB): plan()
		return
	if sim.viewer:
		spectator()
		return
	var t = sim.run
	var w := size.x
	draw_rect(Rect2(24,22,338,267),PANEL)
	draw_rect(Rect2(24,22,3,267),GOLD)
	line_at(43,54,"B L I N D   S P O T",GOLD,20)
	line_at(236,53,"Цели    %d / %d" % [t.completed_chains(),t.required],MINT,16)
	line_at(43,84,sim.house.label(sim.player.room),LIGHT,18)
	var clock := spy_clock()
	var clock_color := CORAL if t.final_left>=0 or sim.duel.time_left<=60 else GOLD
	line_at(342-font.get_string_size(clock,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,84,clock,clock_color,15)
	draw_line(Vector2(43,99),Vector2(342,99),Color("ffffff33"))
	for chain in t.CHAINS:
		var i:int = t.step_for(chain)
		var y:int = 123+chain*28
		var tint := MINT if t.done[i] else GOLD
		if sim.station==i:
			draw_rect(Rect2(34,y-19,317,26),Color("f6c4771d"))
		draw_circle(Vector2(52,y-5),9,tint,t.done[i],-1.0 if t.done[i] else 1.2,true)
		line_at(48,y,str(chain+1),PANEL if t.done[i] else tint,13)
		line_at(70,y,("✓ " if t.done[i] else ("2/2 " if i>=6 else "1/2 "))+t.labels[i],MUTED if t.done[i] else LIGHT,13)
		var room:String = sim.house.label(t.rooms[i])
		line_at(342-font.get_string_size(room,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,y,room,MUTED,13)
	var bottom := 293
	if t.stress_enabled:
		var stress = t.stress
		var hot:bool = stress.level>=stress.ALERT
		var critical:bool = stress.level>=stress.CRITICAL
		var tint := MINT if stress.calming else (CORAL if hot else GOLD)
		draw_rect(Rect2(24,bottom,338,38),PANEL)
		line_at(43,bottom+23,"Стресс  %d" % floori(stress.level),tint,14)
		draw_rect(Rect2(137,bottom+16,205,5),Color("354654"))
		draw_rect(Rect2(137,bottom+16,2.05*stress.level,5),tint)
		draw_rect(Rect2(137+2.05*stress.ALERT,bottom+13,2,11),LIGHT)
		bottom += 42
		if hot and not stress.calming:
			draw_rect(Rect2(24,bottom,338,26),PANEL)
			line_at(43,bottom+17,"Риск кашля   ·   F  Прикрытие" if critical else "Снизь стресс   ·   F  Прикрытие или беседа",GOLD,13)
			bottom += 30
	if sim.witnesses.team:
		var risk:bool = sim.witnesses.watching
		var hint := "Персонал видит тебя" if risk else "Персонал   ·   %d" % sim.witnesses.team.size()
		if sim.duel.report_left>0: hint = "Тебя заметили   ·   %.1f с" % sim.duel.report_left
		draw_rect(Rect2(24,bottom,338,28),PANEL)
		line_at(43,bottom+19,hint,CORAL if risk or sim.duel.report_left>0 else GOLD,14)
		bottom += 32
	if sim.stream.listener.is_listening():
		draw_rect(Rect2(24,bottom,338,37),PANEL)
		draw_circle(Vector2(46,bottom+18),4,CORAL)
		line_at(60,bottom+24,"В эфире     /     Зрители   %d из 8" % sim.stream.clients.size(),LIGHT,15)
	if show_stats:
		draw_rect(Rect2(w-260,22,236,64),PANEL)
		line_at(w-246,47,"%d FPS     /     %d NPC" % [Engine.get_frames_per_second(),sim.people.size()-1],MINT)
		line_at(w-246,71,results if results else "F3   Скрыть       F4   Замер 20 с",MUTED,13)
	var tip := [["F","Поприветствовать" if sim.nearby_guest() else "Проверить часы"],["Tab","План"],["Esc","Меню"]]
	var extra := []
	var i:int = sim.station
	if sim.stream.error: tip = [["",sim.stream.error]]
	elif t.cough_left>0: tip = [["",("Стресс   ·   Кашель   %.1f с" if t.stress_cough else "Задание сорвано   ·   Кашель   %.1f с") % t.cough_left]]
	elif t.release_required: tip = [["E","Отпусти для повтора"]]
	elif sim.pilot>0:
		tip = [["","Автопилот   ·   %d с" % ceili(sim.pilot)],["WASD","Взять управление"]]
	elif t.active==t.PIANO:
		var gap:float = t.elapsed-t.last_press
		var cue := "Отпусти" if t.was_held else ("Подожди…" if gap<t.GAP else "Нажми ещё раз")
		tip = [["",("Морзе   %d / 3" if t.outdoor else "Шифр   %d / 3") % int(t.progress)],["E",cue],["","%.1f с" % maxf(0,t.DEADLINE-gap)]]
	elif t.active>=0: tip = [["E","Удерживай   ·   "+t.labels[t.active]]]
	elif sim.cover_time>0: tip = [["","Обычное действие"],["WASD","Прервать"]]
	elif sim.party.approach>=0: tip = [["","Подходите к группе"],["C","Отмена"]]
	elif sim.party.joined>=0:
		tip = [["","Говорите" if sim.player.action=="talk" else "Слушаете"],["C","Выйти из беседы"]]
	elif i>=0:
		tip = [["F",t.covers[i]]]
		if i>=6 and not t.done[t.destinations.find(i)]:
			tip.append(["","Сначала  ·  "+t.labels[t.destinations.find(i)]])
		elif t.available(i) and t.final_left<0 and sim.duel.warmup<=0:
			if i==t.PIANO: tip.append(["E","Три нажатия с паузами"])
			elif i==t.WINDOW and not sim.facing_window: tip.append(["","Найди маяк справа от залива" if sim.house.terrace else "Поверни камеру к окну"])
			else: tip.append(["E","Удерживай   ·   "+t.labels[i]])
	elif sim.social>=0: tip = [["F",sim.SOCIAL[sim.social][3]]]
	elif sim.blocked_nearby(): tip = [["","Архив закрыт для гостей"]]
	if sim.player.chair>=0:
		extra = [["","За столом"],["X","Встать"]]
	elif sim.party.chair_near>=0:
		extra = [["X","Сесть за стол"]]
	elif sim.social==1 and not sim.party.owners.has(-1):
		extra = [["","Места заняты   ·   Дождись свободного стула"]]
	elif sim.party.nearest>=0 and sim.party.joined<0 and sim.party.approach<0 and t.active<0 and sim.pilot<=0:
		extra = [["C","Вступить в беседу"]]
	if t.reward_left>0 and t.active<0: extra = [["","Готово   ·   "+t.labels[t.completed]]]
	if t.final_left>=0 and not sim.in_match(): extra = [["","Сохраняйте прикрытие   ·   %02d" % ceili(t.final_left)]]
	if sim.duel.security.stopped(0):
		tip = [["","Проверка документов   ·   %.1f с" % sim.duel.security.doc_left]]
		extra.clear()
	elif sim.duel.security.blocked(i,t.rooms) and t.available(i):
		tip = [["","Задание под охраной   ·   %d с" % ceili(sim.duel.security.guard_left)]]
	if extra: prompts(extra,-38,MINT)
	prompts(tip,0,CORAL if t.cough_left>0 else LIGHT,t.progress/t.TIMES[t.active] if t.active>=0 else -1.0)
	if Input.is_physical_key_pressed(KEY_TAB): plan()
	else: sim.security_panel.paint(self,sim)

# A row of [key, label] pairs. Spaces split adjacent keycaps. Empty keys are status text.
func prompts(items:Array,offset:=0,tint:=LIGHT,progress:=-1.0) -> void:
	var spans := []
	var width := 28.0+22*(items.size()-1)
	for item in items:
		for key in item[0].split(" ",false):
			var text_width := font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			var cap := maxf(19,text_width+12)
			spans.append([key,cap,text_width])
			width += cap+3
		if item[0]!="": width += 4
		var label_width := font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		spans.append([item[1],label_width,0,item[0]!=""])
		width += label_width
	var x := floorf((size.x-width)*.5)
	var y := size.y-34+offset
	var left := x
	var right := x+width
	var frame := PackedVector2Array([
		Vector2(left,y-10),Vector2(left+6,y-16),Vector2(right-6,y-16),Vector2(right,y-10),
		Vector2(right,y+10),Vector2(right-6,y+16),Vector2(left+6,y+16),Vector2(left,y+10),Vector2(left,y-10)])
	draw_colored_polygon(frame,Color("081522ed"))
	draw_polyline(frame,Color("f6c47775"),1,true)
	x += 14
	for span in spans:
		var length:float = span[1]
		if span[2]:
			var cap := Rect2(x,y-9,length,18)
			draw_rect(Rect2(x+1,y-8,length-2,18),Color("ae7749"))
			draw_rect(cap.grow_individual(-1,0,-1,0),GOLD)
			draw_rect(cap.grow_individual(0,-1,0,-1),GOLD)
			line_at(x+roundf((length-span[2])*.5),y+4,span[0],PANEL,12)
			x += length+3
		else:
			if span[3]: x += 4
			line_at(x,y+5,span[0],tint,13)
			x += length
			if x<right-15:
				draw_rect(Rect2(x+10,y-1,2,2),GOLD)
				x += 22
	if progress>=0:
		var track := Rect2(left+10,y+13,width-20,3)
		draw_rect(track,Color("e5cdaa49"))
		track.size.x *= clampf(progress,0,1)
		draw_rect(track,GOLD)

func series_table(c:Vector2) -> void:
	var duel = sim.duel
	var mine := 0 if duel.is_host else 1
	var columns := [-282,-118,-35,148]
	var labels := ["СЕРИЯ","В / П","ТОЧНОСТЬ","ЛУЧШЕЕ ВРЕМЯ"]
	for j in columns.size():
		line_at(c.x+columns[j],c.y-67,labels[j],GOLD,12)
	draw_line(c+Vector2(-282,-57),c+Vector2(282,-57),Color("ceaa705c"))
	for row in 2:
		var i := mine if row==0 else 1-mine
		var accuracy := "—"
		if duel.shots[i]>0:
			accuracy = "%d / %d  ·  %.0f%%" % [duel.hits[i],duel.shots[i],100.0*duel.hits[i]/duel.shots[i]]
		var record := "%.1f с" % (duel.best_ms[i]*.001) if duel.hits[i]>0 else "—"
		var values := ["Вы" if row==0 else "Соперник","%d / %d" % [duel.wins[i],duel.wins[1-i]],accuracy,record]
		for j in columns.size():
			line_at(c.x+columns[j],c.y-34+row*26,values[j],MINT if row==0 else LIGHT,16)
	if duel.connected: center(c.y+20,"В следующем раунде вы поменяетесь ролями",MUTED,14)

func results_menu() -> void:
	var c := size*.5
	var duel = sim.duel
	var match_over:bool = sim.in_match()
	var title := "Тренировка завершена"
	var detail := "Цепочки %d / %d    ·    %.1f с    ·    Срывов   %d" % [sim.run.completed_chains(),sim.run.required,sim.run.elapsed,sim.run.failures]
	var badge := "О С О Б Н Я К     /     И Т О Г И"
	if sim.practice:
		badge = "Т Р Е Н И Р О В К А    /    О П Е Р А Т И В Н И К" if duel.config.mode else "Т Р Е Н И Р О В К А    /    С Н А Й П Е Р"
		title = "Победа" if duel.winner=="sniper" else "Шпион скрылся"
		detail = "%s    ·    Шпион № %02d    ·    Цепочки %d / %d" % [duel.reason,sim.scope.number(0),sim.run.completed_chains(),sim.run.required]
	elif match_over:
		var won:bool = (duel.winner=="spy")==duel.is_spy()
		title = "Победил шпион" if duel.winner=="spy" else ("Победил оперативник" if duel.config.mode else "Победил снайпер")
		badge = "П О Б Е Д А" if won else "П О Р А Ж Е Н И Е"
		detail = duel.reason if reveal else "%s     ·     Шпион   № %02d" % [duel.reason,duel.spy_index+1]
	draw_rect(Rect2(Vector2.ZERO,size),Color("060d19ab"))
	var offset := result_offset()
	if reveal:
		draw_reveal(c-Vector2(472,286))
		draw_set_transform(offset)
	var extra := 100 if match_over else 0
	var box := Rect2(c-Vector2(324,186+extra),Vector2(648,372+extra))
	draw_rect(box,Color("0c1a28fd"))
	draw_rect(box.grow(-8),Color("ceaa705c"),false,1)
	center(c.y-124-extra,badge,GOLD,14)
	if not sim.review.times.is_empty(): center(c.y+165,"Tab     Разбор раунда   →",MINT,16)
	center(c.y-60-extra,title,LIGHT,34)
	if match_over:
		if duel.reason==duel.OUTCOMES[1]: detail += "     ·     %.1f с" % duel.elapsed
		series_table(c)
	center(c.y-12-extra,detail,MUTED,17)
	if sim.practice:
		var trail := PackedStringArray()
		for event in sim.run.events:
			if event.event=="task" and sim.run.labels.find(event.value)>=6:
				var room = sim.run.rooms[sim.run.labels.find(event.value)]
				trail.append("%02d:%02d  %s" % [event.ms/60000,(event.ms/1000)%60,sim.house.label(room)])
		center(c.y+15,"   ·   ".join(trail.slice(-3)) if trail.size() else "Шпион не успел выполнить ни одного задания",MINT,14)
	if match_over and not duel.connected:
		center(c.y+123,"Второй игрок вышел",MUTED,15)
		selection = 0
	for i in choices().size():
		var rect := button_rect(i)
		rect.position -= offset
		var sel := i==selection
		draw_rect(rect,GOLD if sel else Color("203041"))
		center(rect.position.y+29,choices()[i][1]+"     "+choices()[i][0],Color("101c2a") if sel else LIGHT,17)
	draw_set_transform(Vector2.ZERO)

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
	if v.target<0:
		prompts([["WASD","Полёт"],["Q E","Высота"],["Shift","Быстрее"],["Пробел","Следить"],["H","Скрыть"]])
	else:
		prompts([["C V","Сменить гостя"],["Пробел","Свободная камера"],["H","Скрыть"]])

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
	var hints := [["WASD","Ходьба"],["Мышь","Поворот камеры"],["C  /  X","Беседа  /  стул"],["H  /  ПКМ","Круги  /  осмотреться"],["E","Задание по подсказке"],["F  /  Ctrl","Имитация  /  автопилот"],["Tab","План карты"],["F3  /  F4","Статистика  /  замер FPS"]]
	var note := ["Если прервать задание, шпион закашляется.","Повторить попытку можно через 1,25 с."]
	if sim.scope and sim.duel.config.mode:
		hints = [["WASD","Ходьба"],["Мышь","Осмотреться"],["T","Планшет"],["1–6","Камеры на планшете"],["G","Охрана и документы"],["F10","Вызвать на допрос"],[sim.controls.label(7),"Удерживать для обвинения"],["Tab","План карты"]]
		note = ["Подойди к гостю на 3 м для допроса.","С планшета можно отмечать гостей."]
	elif sim.scope:
		var k = sim.controls
		hints = [[k.pair(0),"Вдоль фасада"],[k.pair(2),"Приблизить / отдалить"],[k.label(4),"Ускориться"],[k.label(5),"Отметить гостя"],[k.label(6),"Вне подозрений"],[k.label(7),"Удерживать для обвинения"],[k.label(8),"Очистить отметки"],[k.label(9),"Взгляд прямо"]]
		note = ["Удерживай прицел на одном персонаже.","Следи за жестами и слушай звуки."]
	elif sim.in_match():
		note = ["%s   ·   Цепочки %d / %d" % [spy_clock(),sim.run.completed_chains(),sim.run.required],"Срыв задания выдаст тебя кашлем."]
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
	if not join: music_bar()
	draw_set_transform(Vector2.ZERO)

func plan() -> void:
	preload("res://src/floor_plan.gd").draw(self,sim)

const INTERVIEW_SIZE := Vector2(1056,604)
const CHECK_BUTTON := Rect2(371,539,383,43)
const ANSWER_ROWS := 7
var answer_scroll := 0
var answer_count := 0

func scroll_answers(step:int) -> void:
	answer_scroll = clampi(answer_scroll+step,0,maxi(0,sim.duel.history.size()-ANSWER_ROWS))

func check_latest() -> void:
	if answer_scroll==0 and sim.scope: sim.duel.check_answer()

const ACCUSE_BUTTON := Rect2(40,539,307,43)
const RELEASE_BUTTON := Rect2(777,539,239,43)

func question_box(i:int) -> Rect2:
	return Rect2(38,134+i*43,464,39)

func answer_box(value:int) -> Rect2:
	return Rect2(561+(1-value)*235,438,217,47)

func interview_click(pos:Vector2) -> void:
	var d = sim.duel
	if d.interview<0: return
	var p := pos-(size-INTERVIEW_SIZE)*.5
	var pending:bool = d.question>=0 and d.reply<0
	if sim.scope:
		if d.decision_left>0 and ACCUSE_BUTTON.has_point(p):
			d.accuse_guest()
		elif RELEASE_BUTTON.has_point(p):
			if d.decision_left>0: d.release_guest()
			else: d.end_questions()
		elif CHECK_BUTTON.has_point(p): check_latest()
		elif not pending and d.interview_left>=4:
			for i in d.QUESTIONS.size():
				if question_box(i).has_point(p): d.ask(i)
	elif pending and d.interview==d.spy_index:
		for value in 2:
			if answer_box(value).has_point(p): d.choose(value)

func interview_panel() -> void:
	var d = sim.duel
	var guest:int = sim.scope.number(d.interview) if sim.scope else d.interview+1
	var pending:bool = d.question>=0 and d.reply<0
	var can_ask:bool = sim.scope!=null and not pending and d.interview_left>=4
	var offset := (size-INTERVIEW_SIZE)*.5
	var mouse := get_local_mouse_position()-offset
	draw_rect(Rect2(Vector2.ZERO,size),Color("050c1baa"))
	draw_set_transform(offset)
	draw_rect(Rect2(Vector2.ZERO,INTERVIEW_SIZE),Color("0f1d2bfa"))
	draw_rect(Rect2(528,91,520,432),Color("162636"))
	draw_rect(Rect2(8,8,1040,588),Color("ceaa705c"),false,1)
	for x in [8,1048]:
		for y in [8,596]:
			draw_line(Vector2(x,y),Vector2(x+30*signi(528-x),y),GOLD,2)
			draw_line(Vector2(x,y),Vector2(x,y+30*signi(302-y)),GOLD,2)
	var deciding:bool = d.decision_left>0
	var clock:float = d.decision_left if deciding else d.interview_left
	var limit:float = d.DECISION_SECONDS if deciding else d.config.duration
	line_at(40,56,"Р Е Ш Е Н И Е" if deciding else "Д О П Р О С",GOLD,17)
	line_at(191,58,"Гость № %02d" % guest,LIGHT,28)
	line_at(562,55,"До освобождения гостя" if deciding else "Осталось вызовов   %d" % d.calls_left,MUTED,16)
	line_at(938,58,"%02d с" % ceili(clock),CORAL if clock<6 else MINT,26)
	draw_rect(Rect2(40,80,976,3),Color("334253"))
	draw_rect(Rect2(40,80,976*clock/limit,3),GOLD)
	if deciding:
		line_at(40,117,"ДОПРОС ЗАВЕРШЁН",GOLD,14)
		draw_rect(Rect2(38,134,464,372),Color("142738"))
		draw_rect(Rect2(38,134,3,372),GOLD)
		if sim.scope:
			line_at(65,185,"Обвинить гостя № %02d?" % guest,LIGHT,26)
			line_at(65,222,"Осталось попыток   %d из %d" % [d.attempts_left,d.config.attempts],GOLD,16)
			line_at(65,277,"ОБВИНИТЬ",CORAL,15)
			line_at(65,309,"Если это шпион, вы победите.",LIGHT,17)
			var risk := "Ошибка стоит одной попытки."
			if d.attempts_left==1: risk = "При ошибке вы проиграете матч."
			elif d.attempts_left==d.config.attempts and not d.final_phase:
				risk = "Ошибка даст шпиону ещё минуту."
			line_at(65,338,risk,MUTED,16)
			line_at(65,396,"ОТПУСТИТЬ",MINT,15)
			line_at(65,428,"Гость вернётся в зал без потери попытки.",LIGHT,16)
			line_at(65,457,"Если время истечёт, гость уйдёт сам.",MUTED,16)
		else:
			line_at(65,205,"Оперативник выбирает" if d.config.mode else "Снайпер выбирает",LIGHT,25)
			line_at(65,247,"Обвинить гостя или отпустить его?",GOLD,18)
			line_at(65,300,"До решения время матча остановлено.",MUTED,16)
	else:
		line_at(40,117,"ВОПРОСЫ    /    С НАЧАЛА РАУНДА",GOLD,14)
		for i in d.QUESTIONS.size():
			var box := question_box(i)
			var selected:bool = i==d.question
			var hover:bool = can_ask and box.has_point(mouse)
			draw_rect(box,Color("284855") if hover else (Color("1f4246") if selected else Color("182b3c")))
			if selected: draw_rect(Rect2(box.position,Vector2(3,39)),MINT)
			line_at(53,box.position.y+25,str(i+1),GOLD if can_ask else MUTED,15)
			line_at(87,box.position.y+25,question_label(i),MINT if selected else LIGHT,16)
	line_at(562,117,"ПРОТОКОЛ",GOLD,14)
	if d.history.is_empty():
		line_at(562,158,"Ответов пока нет",MUTED,16)
	if answer_count!=d.history.size():
		answer_scroll = 0
		answer_count = d.history.size()
	var last := answer_count-answer_scroll
	var first := maxi(0,last-ANSWER_ROWS)
	if answer_count>ANSWER_ROWS:
		line_at(743,117,"Колесо мыши    %d–%d из %d" % [first+1,last,answer_count],MUTED,14)
	for i in range(first,last):
		var item = d.history[i]
		var y:int = 157+(i-first)*30
		line_at(562,y,str(item[0]+1),GOLD,14)
		line_at(590,y,question_label(item[0]),LIGHT,14)
		if sim.scope and d.verified.has(i):
			var truth:bool = d.verified[i]==1
			line_at(882,y,"Правда" if truth else "Ложь",MINT if truth else CORAL,14)
		line_at(973,y,"Да" if item[1]==1 else "Нет",MINT,15)
	draw_line(Vector2(562,365),Vector2(1014,365),Color("ffffff33"))
	if sim.scope:
		line_at(562,395,"НАБЛЮДЕНИЯ",GOLD,14)
		var y := 426
		for entry in sim.scope.journal.entries:
			if entry[1]!=d.interview: continue
			line_at(562,y,sim.review.stamp(entry[0]),MUTED,14)
			line_at(632,y,entry[2],LIGHT,14)
			line_at(794,y,entry[3],MINT,14)
			y+=29
			if y>484: break
		if y==426: line_at(562,y,"Гостя ещё нет в журнале",MUTED,15)
		draw_rect(RELEASE_BUTTON,Color("2a4252") if RELEASE_BUTTON.has_point(mouse) else Color("203041"))
		if deciding:
			line_at(807,566,"F10    Отпустить гостя",MINT,16)
			draw_rect(ACCUSE_BUTTON,Color("844043") if ACCUSE_BUTTON.has_point(mouse) else Color("502d37"))
			draw_rect(ACCUSE_BUTTON,Color("f9968255"),false,1)
			line_at(57,566,"Пробел    Обвинить гостя № %02d" % guest,CORAL,16)
		else:
			line_at(794,566,"Дождитесь ответа" if pending else "F10    Завершить допрос",MUTED if pending else GOLD,16)
	elif d.interview==d.spy_index and pending:
		line_at(562,395,"ВАШ ОТВЕТ",GOLD,14)
		line_at(562,423,"Можно изменить выбор до конца отсчёта",MUTED,15)
		for value in 2:
			var box := answer_box(value)
			var selected:bool = d.choice==value
			var truthful:bool = d.answer_truth==bool(value)
			draw_rect(box,MINT if selected else (Color("324d60") if box.has_point(mouse) else Color("23384c")))
			line_at(box.position.x+22,468,("1    Да" if value else "2    Нет")+("    ·    Правда" if truthful else "    ·    Ложь"),PANEL if selected else LIGHT,16)
	else:
		line_at(562,395,"УЧАСТИЕ",GOLD,14)
		line_at(562,433,"Вас допрашивают" if d.interview==d.spy_index else "Вы наблюдаете за допросом гостя",LIGHT,17)
		line_at(562,466,"Во время допроса движение и задания недоступны",MUTED,15)
	var other := "Оперативник" if d.config.mode else "Снайпер"
	var hint := other+" выбирает вопрос"
	if deciding: hint = other+" принимает решение"
	elif pending: hint = "Ответ через %.1f с" % d.answer_left
	elif d.interview_left<4: hint = "На новый вопрос не хватит времени"
	elif can_ask: hint = "1–9    Задать вопрос"
	if not deciding or not sim.scope: line_at(40,566,hint,MINT,17)
	if sim.scope:
		var active:bool = d.can_check() and answer_scroll==0
		var caption := "Детектор отключён"
		var ink := MUTED
		if d.config.checks>0:
			caption = "Проверок осталось   %d" % d.checks_left
			if answer_scroll>0: caption = "Прокрутите к последнему ответу"
			elif d.verdict>=0:
				ink = MINT if d.verdict==1 else CORAL
				caption = ("Правда" if d.verdict==1 else "Ложь")+"    ·    "+caption
			elif active:
				ink = GOLD
				caption = "Enter    Проверить ответ    ·    %d из %d" % [d.checks_left,d.config.checks]
		draw_rect(CHECK_BUTTON,Color("284855") if active and CHECK_BUTTON.has_point(mouse) else Color("182b3c"))
		line_at(391,566,caption,ink,16)
	else:
		line_at(466,566,spy_clock()+"  ·  Пауза",MUTED,15)
	if pending: draw_rect(Rect2(40,578,280*clampf(d.answer_left/4.0,0,1),2),MINT)
	draw_set_transform(Vector2.ZERO)

func question_label(i:int) -> String:
	if sim.house.terrace and i<6:
		return ["Вы были у розы ветров?","Вы были на причале?","Вы были в диспетчерской?","Вы были на бельведере?","Вы были на радиопосту?","Вы были в кафе?"][i]
	return sim.duel.QUESTIONS[i]
