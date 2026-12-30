extends RefCounted

# Private, round-long facts indexed by local actor ID, never by public number.
const QUESTIONS := [
	"Вы были в галерее?",
	"Вы были в баре?",
	"Вы были в библиотеке?",
	"Вы были в зимнем саду?",
	"Вы были в музыкальном зале?",
	"Вы были в салоне?",
	"Вы участвовали в беседе?",
	"Вы сидели за столом?",
	"Вы кашляли?"
]
const ROOMS := {"Галерея":0,"Бар":1,"Библиотека":2,"Зимний сад":3,"Музыкальный зал":4,"Салон":5}
const TALK := 1 << 6
const SEATED := 1 << 7
const COUGH := 1 << 8
const ACTIONS := {
	"talk":TALK, "listen":TALK, "sit_talk":SEATED|TALK, "sit_listen":SEATED|TALK,
	"sit":SEATED, "sit_read":SEATED, "sit_note":SEATED, "cough":COUGH, "sit_cough":SEATED|COUGH
}
# Chance of having a single topic the guest will lie about all evening.
const EVASIVE := {"talk":40, "inspect":20, "idle":15, "drink":35}
var _facts := PackedInt32Array()
var _lies := PackedInt32Array()

func clear() -> void:
	_facts.clear()
	_lies.clear()

func observe(game) -> void:
	if _facts.size()!=game.people.size():
		clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = game.seed_value + 7819
		_facts.resize(game.people.size())
		_lies.resize(game.people.size())
		for actor in game.people:
			if rng.randi_range(0,99)<EVASIVE.get(actor.preference,25):
				_lies[actor.pid] = 1 << rng.randi_range(0,QUESTIONS.size()-1)
	for actor in game.people:
		var flags:int = ACTIONS.get(actor.action,0)
		var room:int = ROOMS.get(actor.room,-1)
		if room>=0: flags |= 1 << room
		if actor.chair>=0: flags |= SEATED
		_facts[actor.pid] |= flags

func truth(local_id:int,q:int) -> bool:
	if local_id<0 or local_id>=_facts.size() or q<0 or q>=QUESTIONS.size(): return false
	return bool(_facts[local_id] & (1 << q))

func npc_answer(local_id:int,q:int) -> bool:
	if local_id<0 or local_id>=_facts.size() or q<0 or q>=QUESTIONS.size(): return false
	return bool((_facts[local_id] ^ _lies[local_id]) & (1 << q))
