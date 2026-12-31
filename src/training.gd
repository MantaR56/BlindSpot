extends RefCounted

const JOBS := ["Подменить кольцо","Оставить жучок","Забрать досье","Заметить сигнал","Сверить шифр","Передать записку","Заменить копию","Настроить радио","Спрятать досье","Ответить лампой","Выставить код","Забрать ответ"]
# Only the destinations change. Station IDs still identify physical props,
# animation clips and persistent trace bits on all peers.
const ALT_JOBS := ["Оставить лист","Принять передачу","Спрятать кольцо","Подать сигнал","Открыть тайник","Забрать ключ"]
const PAIRS := [[0,2],[1,3],[4,5]]
var destinations := [6,7,8,9,10,11]
const Port = preload("res://src/port_jobs.gd")
var labels := JOBS.duplicate()
var rooms := ROOMS
var covers := COVERS
var outdoor := false

func use_port():
	outdoor = true
	labels = Port.JOBS.duplicate()
	rooms = Port.ROOMS
	covers = Port.COVERS

func configure_routes(mask:int) -> void:
	for i in PAIRS.size():
		var pair:Array = PAIRS[i]
		var swap := (mask & (1<<i))!=0
		for j in 2:
			var start:int = pair[j]
			destinations[start] = CHAINS + int(pair[1-j if swap else j])
			labels[start+CHAINS] = (Port.ALT if outdoor else ALT_JOBS)[start] if swap else (Port.JOBS if outdoor else JOBS)[start+CHAINS]

const ROOMS := ["Галерея","Бар","Библиотека","Зимний сад","Музыкальный зал","Салон","Салон","Музыкальный зал","Бар","Библиотека","Галерея","Зимний сад"]
const COVERS := ["Осмотреть","Взять бокал","Изучить бумаги","Полюбоваться видом","Посмотреть ноты","Почитать меню","Осмотреть","Слушать","Проверить замок","Осмотреть","Осмотреть","Читать почту"]
const ACTS := ["swap","bug","file","look","score","sit_note","replica","tune","stash","lamp","dial","mail"]
const MASKS := ["inspect","drink","read","look","read","sit_read","inspect","inspect","read","inspect","inspect","read"]
const WINDOW := 3
const PIANO := 4
const TABLE := 5
var required := 5
const CHAINS := 6
const DURATION := 2.4
const TIMES := [2.4,2.1,2.55,3.0,3.0,2.65,2.6,2.4,2.8,2.2,2.6,2.4]
const RECOVERY := 1.25
const GAP := .42
const DEADLINE := 2.4
var stress = preload("res://src/stress.gd").new()
var stress_enabled := true
var stress_cough := false
var cough_left := 0.0
var failures := 0
var release_required := false
var done := [false,false,false,false,false,false,false,false,false,false,false,false]
var elapsed := 0.0
var final_left := -1.0
var finished := false
var progress := 0.0
var active := -1
var events: Array[Dictionary] = []
var serial := 0
var last_press := -1.0
var was_held := false
var completed := -1
var reward_left := 0.0

func completed_chains() -> int:
	return done.slice(CHAINS).count(true)

func step_for(chain:int) -> int:
	return destinations[chain] if done[chain] else chain

func available(id:int) -> bool:
	return id>=0 and id<done.size() and not done[id] and (id<CHAINS or done[destinations.find(id)])

func record(pid:int,kind:String,detail:String) -> void:
	serial+=1
	events.append({"n":serial,"ms":roundi(elapsed*1000),"id":pid,"event":kind,"value":detail})
	if events.size()>4096: events.pop_front()

func update(delta:float, station:int, held:bool, allowed := true) -> bool:
	if finished: return false
	var pressed := held and not was_held
	was_held = held
	elapsed+=delta
	reward_left = maxf(0,reward_left-delta)
	if final_left>=0:
		final_left = maxf(0,final_left-delta)
		if final_left<=0:
			finished = true
			record(0,"finish","training")
		return false
	if not held: release_required = false
	cough_left = maxf(0.0, cough_left-delta)
	var lost := elapsed-last_press>DEADLINE if active==PIANO else not held
	if active>=0 and (lost or not allowed or station!=active):
		record(0,"interrupted",labels[active])
		failures += 1
		if stress_enabled: stress.raise_by(32)
		stress_cough = false
		cough_left = RECOVERY
		release_required = held
		active = -1
		progress = 0.0
		return false
	if cough_left>0 or release_required or not allowed or not held or not available(station):
		return false
	if station==PIANO:
		if not pressed or elapsed-last_press<GAP: return false
		progress += 1
		last_press = elapsed
	else:
		progress += delta
	active = station
	if progress<TIMES[station]: return false
	done[station]=true
	if stress_enabled: stress.raise_by(22)
	record(0,"task",labels[station])
	progress = 0
	active = -1
	completed = station
	reward_left = 1.65
	if completed_chains()==required: final_left = 20.0
	return true
