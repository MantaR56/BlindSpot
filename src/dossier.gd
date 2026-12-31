extends RefCounted

const Training = preload("res://src/training.gd")
const Estate = preload("res://src/estate.gd")
const Plan = preload("res://src/floor_plan.gd")

# Physical station order. Routes can change the name and order of actions,
# but each prop always carries the same visible trace (estate.apply_traces).
const MANSION := [
	["Витрина","Золотое кольцо","Серебристое, наклон изменён"],
	["Средняя бутылка","Светлая этикетка","Тёмная с красной точкой"],
	["Папки","Высокая стопка бумаг","Три папки и красная печать"],
	["Семафор у окна","Светлый флажок внизу","Красный флажок наверху"],
	["Ноты","Открыты, закладка слева","Закрыты, закладка справа"],
	["Стол со свечами","Конверт к северу от свечей","Конверт к югу от свечей"],
	["Подставка","Золотая копия кольца","Серебристая, наклон изменён"],
	["Радиоприёмник","Антенна наклонена на запад","Антенна наклонена на восток"],
	["Чемодан","Конверт у северного края","Конверт у южного края"],
	["Лампа","Светлый абажур","Зелёный абажур"],
	["Кодовый диск","Белая точка на юго-западе","Белая точка на юго-востоке"],
	["Почтовый ящик","Красный рычаг опущен","Красный рычаг поднят"]
]
const TERRACE := [
	["Компас","Красная стрелка","Стрелка зелёная, повёрнута"],
	["Груз","Красная пломба на ящике","Пломба исчезла"],
	["Расписание","Красная метка на западе","Зелёная метка на востоке"],
	["Дозор","Красный ободок трубы","Поворот, зелёный ободок"],
	["Ключ Морзе","Красный индикатор","Зелёный индикатор"],
	["Столик","Конверт на северной стороне","Конверт на южной стороне"],
	["Антенна","Красный центр тарелки","Поворот, зелёный центр"],
	["Сигнальный буй","Светлая крышка","Тёмная крышка"],
	["Карта","Красная метка на западе","Зелёная метка на востоке"],
	["Флагшток","Красный вымпел внизу","Зелёный вымпел наверху"],
	["Насос","Красный диск клапана","Диск зелёный, ручка повёрнута"],
	["Журнал","Четыре слоя бумаги","Осталась тёмная обложка"]
]
static var _cache := {}

# Read-only previews. Never consult the spy's secret route draw or live state.
static func get_map(venue:int,mask:int=0) -> Dictionary:
	var key := Vector2i(venue,mask)
	if _cache.has(key): return _cache[key]
	var run := Training.new()
	var house := Estate.new()
	house.terrace = venue==1
	if house.terrace: run.use_port()
	run.configure_routes(mask)
	var points:Array = Training.Port.POINTS if house.terrace else house.targets + house.extra_targets
	var traces := TERRACE if house.terrace else MANSION
	var base := Training.Port.JOBS if house.terrace else Training.JOBS
	var variants := Training.Port.ALT if house.terrace else Training.ALT_JOBS
	var zones := []
	for zone in Plan.ROOMS:
		zones.append([house.label(zone[0]),zone[1]])
	var chains := []
	for start in Training.CHAINS:
		var pair := []
		for id in [start,run.destinations[start]]:
			var alt := ""
			if id>=Training.CHAINS:
				alt = variants[id-Training.CHAINS] if run.labels[id]==base[id] else base[id]
			var trace:Array = traces[id]
			pair.append({"id":id,"job":run.labels[id],"room":house.label(run.rooms[id]),
				"prop":trace[0],"before":trace[1],"after":trace[2],"point":points[id],
				"cover":run.covers[id],"alt":alt})
		chains.append(pair)
	house.free()
	var data := {
		"title":"Лунная терраса" if venue else "Особняк",
		"description":"Над заливом. У перил легко попасть на глаза." if venue else "Закрытый приём. Из галереи видны входы в залы.",
		"bounds":Rect2(-13,-9,26,26),"zones":zones,"chains":chains
	}
	_cache[key] = data
	return data
