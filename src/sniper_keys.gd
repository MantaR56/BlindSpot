extends RefCounted

# A physical key or a negative mouse button, one binding per action.
const DEFAULTS := [KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT,-1,-2,KEY_SPACE,KEY_R,-3]
const LABELS := ["Влево","Вправо","Приблизить","Отдалить","Ускориться","Под наблюдение","Вне подозрений","Обвинить","Очистить отметки","Взгляд прямо"]
const FILE := "user://sniper.cfg"
var keys := DEFAULTS.duplicate()

func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE)!=OK: return
	var saved = cfg.get_value("sniper","keys",[])
	if not saved is Array or saved.size()!=DEFAULTS.size(): return
	for k in saved:
		if typeof(k)!=TYPE_INT or not valid(k) or saved.count(k)!=1: return
	keys = saved

func valid(k:int) -> bool:
	return k in [-1,-2,-3,KEY_SHIFT,KEY_SPACE,KEY_CTRL,KEY_ALT] or (k>=KEY_A and k<=KEY_Z and k!=KEY_H) or (k>=KEY_0 and k<=KEY_9)

func assign(index:int,code:int) -> void:
	if index<0: keys = DEFAULTS.duplicate()
	else:
		if not valid(code): return
		var previous := keys.find(code)
		if previous>=0: keys[previous] = keys[index]
		keys[index] = code
	var cfg := ConfigFile.new()
	cfg.set_value("sniper","keys",keys)
	if cfg.save(FILE)!=OK: push_warning("Управление изменено до перезапуска")

func label(index:int) -> String:
	var k:int = keys[index]
	match k:
		-1: return "ЛКМ"
		-2: return "ПКМ"
		-3: return "СКМ"
		KEY_SPACE: return "Пробел"
	return OS.get_keycode_string(k)

func pair(i:int) -> String:
	return label(i)+" "+label(i+1)

func down(i:int) -> bool:
	var k:int = keys[i]
	return Input.is_mouse_button_pressed(-k) if k<0 else Input.is_physical_key_pressed(k)

func code(e:InputEvent) -> int:
	if e is InputEventKey and e.pressed and not e.echo: return e.physical_keycode
	if e is InputEventMouseButton and e.pressed: return -e.button_index
	return 0
