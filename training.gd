extends RefCounted

const JOBS := ["Подменить кольцо","Оставить жучок","Забрать досье"]
const ROOMS := ["Галерея","Бар","Библиотека"]
const COVERS := ["Осмотреть","Взять бокал","Изучить бумаги"]
const ACTS := ["inspect","drink","inspect"]
const DURATION := 2.4
const RECOVERY := 1.25
var cough_left := 0.0
var failures := 0
var release_required := false
var done := [false,false,false]
var elapsed := 0.0
var final_left := -1.0
var finished := false
var progress := 0.0
var active := -1
var events: Array[Dictionary] = []
var serial := 0

func record(pid:int,kind:String,detail:String) -> void:
	serial+=1
	events.append({"n":serial,"ms":roundi(elapsed*1000),"id":pid,"event":kind,"value":detail})
	if events.size()>4096: events.pop_front()

func update(delta:float, station:int, held:bool, allowed := true) -> bool:
	if finished: return false
	elapsed+=delta
	if final_left>=0:
		final_left = maxf(0,final_left-delta)
		if final_left<=0:
			finished = true
			record(0,"finish","training")
		return false
	if not held: release_required = false
	cough_left = maxf(0.0, cough_left-delta)
	if active>=0 and (not held or not allowed or station!=active):
		record(0,"interrupted",JOBS[active])
		failures += 1
		cough_left = RECOVERY
		release_required = held
		active = -1
		progress = 0.0
		return false
	if cough_left>0 or release_required or not allowed or not held or station<0 or done[station]:
		return false
	active = station
	progress+=delta
	if progress<DURATION: return false
	done[station]=true
	record(0,"task",JOBS[station])
	progress = 0
	active = -1
	if done.count(true)==3: final_left = 20.0
	return true
