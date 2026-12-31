extends RefCounted

# The host runs the lobby. The current spy runs the simulation and clock. Only public
# actor rows go to the other player. No RPC, object decoding or client clock.
const Audience = preload("res://src/audience.gd")
const PORT := 28732
const MAGIC := 0x49445342 # BSDI
const HEADER := 7
const Security = preload("res://src/security.gd")
const SECURITY_OFFSET := 84
const MODE_OFFSET := SECURITY_OFFSET + Security.BYTES
const STATE_BYTES := MODE_OFFSET + 8
var report_id := -1
var report_left := 0.0
const AGENT_PID := 2
var agent_index := -1
var agent_motion := Vector2.ZERO
var agent_tablet := false
var agent_timeout := 0.0
var agent_reach := Callable()
var security := Security.new()
const MAX_FRAME := STATE_BYTES + Audience.HEADER + 61*Audience.ROW
const QUEUE_LIMIT := 49152
const TIMEOUT := 8.0
const DEFAULTS := {"npc":30,"minutes":15,"attempts":2,"spectators":1,"cough":0,"chains":5,"calls":2,"duration":60,"checks":2,"lies":1,"mode":0,"routes":1,"venue":0,"stress":1,"staff":2}
# Presets set the pace. The venue, mode and independent modifiers stay as chosen.
const PRESET_NAMES := ["Быстрая","Классическая","Длинная","Своя"]
const PRESETS := [
	{"minutes":7,"chains":3,"npc":20,"attempts":1,"calls":1,"duration":30,"checks":1},
	{"minutes":DEFAULTS.minutes,"chains":DEFAULTS.chains,"npc":DEFAULTS.npc,"attempts":DEFAULTS.attempts,"calls":DEFAULTS.calls,"duration":DEFAULTS.duration,"checks":DEFAULTS.checks},
	{"minutes":22,"chains":6,"npc":42,"attempts":3,"calls":3,"duration":60,"checks":2},
]
const CUSTOM := 3
const CUSTOM_FLAG := 1 << 5
const KEYS := ["npc","minutes","attempts","spectators","cough","chains","calls","duration","checks","lies","mode","routes","venue","stress","staff"]
const RULE_OFFSETS := [8,9,10,11,12,75,76,77,78,79,MODE_OFFSET,MODE_OFFSET+2,MODE_OFFSET+3,MODE_OFFSET+4,MODE_OFFSET+5]
const LOW := [8,1,1,0,0,1,0,30,0,0,0,0,0,0,0]
const HIGH := [60,30,5,1,2,6,4,60,4,1,1,1,1,1,3]
const PHASES := ["lobby","playing","result"]
const OUTCOMES := ["","Шпион раскрыт","Время вышло","Попытки исчерпаны","Шпион сохранил прикрытие"]
enum { HELLO, HEARTBEAT, STATE, RULE, READY, ACCUSE, REMATCH, RETURN_VOTE, AIM, LOG_PAGE, CALL_GUEST, RELEASE_GUEST, ASK, CHECK_ANSWER, DECIDE, END_QUESTIONS, SECURITY_ORDER, WALK }

var phase := "idle"
var is_host := false
var connected := false
var error := ""
var addresses := PackedStringArray()
var config := DEFAULTS.duplicate()
var _custom_selected := false
var _saved_custom := {}
var revision := 1
var host_ready := false
var guest_ready := false
var host_back := false
var guest_back := false
var round_id := 0
var time_left := 0.0
var attempts_left := 0
var final_phase := false
var final_left := -1.0
var winner := ""
var reason := ""
var spy_index := -1
var last_miss := -1
const PREVIEW := 10.0
var warmup := PREVIEW
var interview := -1
var interview_left := 0.0
const DECISION_SECONDS := 10.0
var decision_left := 0.0
var calls_left:int = DEFAULTS.calls
var checks_left := 0
var verdict := -1
var origin := Vector3.INF
var aim := Vector3.INF
var _aim_delay := 0.0

var listener := TCPServer.new()
var _peer: StreamPeerTCP
var _hello_sent := false
var _idle := 0.0
var _heartbeat := 0.0
var _frame_delay := 0.0
var _in := PackedByteArray()
var _out := PackedByteArray()
var _latest := PackedByteArray()
var _outcome := 0

# Series slots follow the connection, independent of the current role.
var host_spy := true
var wins := [0,0]
var shots := [0,0]
var hits := [0,0]
var best_ms := [0,0]
var elapsed := 0.0

func is_spy() -> bool:
	return is_host==host_spy

func _reset_series() -> void:
	host_spy = true
	for pair in [wins,shots,hits,best_ms]: pair.fill(0)

const MARKS := ["Метка снята","Под наблюдением","Вне подозрений","Сброс всех меток"]
const Missions = preload("res://src/training.gd")
const TASKS := Missions.JOBS + Missions.ALT_JOBS + Missions.Port.JOBS + Missions.Port.ALT
var remote_notes := []
var notes_sent := false
var notes_done := false
var received_count := 0

# Only reveal tasks and private observations after the identity is public.
func exchange_notes(notes:Array) -> void:
	if phase!="result" or notes_sent or not connected: return
	notes_sent = true
	var page := PackedByteArray()
	page.resize(5)
	page.encode_u32(0,round_id)
	for entry in notes:
		var code:int = (TASKS if is_spy() else MARKS).find(entry[2])
		if code<0: continue
		var offset := page.size()
		page.resize(offset+6)
		page.encode_u32(offset,roundi(entry[0]*1000))
		page[offset+4] = spy_index+1 if is_spy() else entry[1]+1
		page[offset+5] = code
		if page.size()>=605:
			_send(LOG_PAGE,page)
			page.resize(5)
	page[4] = 1
	_send(LOG_PAGE,page)

func _log_page(data:PackedByteArray) -> bool:
	if data.size()<5 or (data.size()-5)%6!=0: return false
	if data.decode_u32(0)!=round_id or phase=="lobby": return true
	if phase!="result" or notes_done or data[4]>1: return false
	var labels:Array = MARKS if is_spy() else TASKS
	for offset in range(5,data.size(),6):
		var id := data[offset+4]-1
		var code := data[offset+5]
		received_count += 1
		if received_count>4096 or id>config.npc or code>=labels.size(): return false
		if not is_spy() and id!=spy_index: return false
		remote_notes.append([data.decode_u32(offset)*.001,id,labels[code]])
	notes_done = data[4]==1
	return true

const Testimony = preload("res://src/testimony.gd")
const QUESTIONS = Testimony.QUESTIONS
const ANSWER_SECONDS := 4.0
var facts := Testimony.new()
var public_order := []
var question := -1
var reply := -1
var choice := -1
var answer_truth := false
var answer_left := 0.0
var history := []
var verified := {}
var _fallback := 0

func _reset_dialogue() -> void:
	decision_left = 0.0
	checks_left = 0
	verdict = -1
	question = -1
	reply = -1
	choice = -1
	answer_truth = false
	answer_left = 0.0
	history.clear()
	verified.clear()

func ask(q:int) -> void:
	if interview<0 or answer_left>0 or interview_left<ANSWER_SECONDS or q<0 or q>=QUESTIONS.size(): return
	if phase=="practice": _ask(q)
	elif phase=="playing" and not is_spy():
		# Bind the click to this interview and completed answer count.
		_command(ASK,q,calls_left*16+history.size())

func _ask(q:int) -> void:
	if interview<0 or answer_left>0 or interview_left<ANSWER_SECONDS or q<0 or q>=QUESTIONS.size(): return
	var id:int = interview if phase=="practice" or public_order.is_empty() else public_order[interview]
	question = q
	verdict = -1
	reply = -1
	choice = -1
	answer_left = ANSWER_SECONDS
	answer_truth = facts.truth(id,q)
	_fallback = int(facts.npc_answer(id,q) if config.lies==1 else answer_truth)
	_state()

func can_check() -> bool:
	return interview>=0 and checks_left>0 and verdict<0 and reply>=0 and answer_left<=0 and not history.is_empty()

func check_answer() -> void:
	if not can_check(): return
	if phase=="practice": _check_answer()
	elif phase=="playing" and not is_spy():
		# A 60-second interview fits at most 15 complete four-second answers.
		_command(CHECK_ANSWER,interview,calls_left*16+history.size())

func _check_answer() -> void:
	if not can_check(): return
	checks_left -= 1
	verdict = int(reply==int(answer_truth))
	verified[history.size()-1] = verdict
	_state()

func choose(value:int) -> void:
	if phase!="playing" or not is_spy() or interview<0 or interview!=spy_index: return
	if answer_left>0 and value in [0,1]:
		# Never transmit the private selection or the moment it was made.
		choice = value

func stop_agent() -> void:
	agent_motion = Vector2.ZERO
	agent_tablet = false
	agent_timeout = 0

func _clear_match() -> void:
	stop_agent()
	agent_index = -1
	agent_reach = Callable()
	security = Security.new()
	report_id = -1
	report_left = 0.0
	facts = Testimony.new()
	public_order = []
	_reset_dialogue()
	warmup = PREVIEW
	interview = -1
	interview_left = 0.0
	calls_left = config.calls
	origin = Vector3.INF
	remote_notes.clear()
	notes_sent = false
	notes_done = false
	received_count = 0
	aim = Vector3.INF
	_aim_delay = 0.0
	elapsed = 0.0
	host_back = false
	guest_back = false
	host_ready = false
	guest_ready = false
	time_left = 0.0
	attempts_left = 0
	final_phase = false
	final_left = -1.0
	winner = ""
	reason = ""
	spy_index = -1
	last_miss = -1
	_outcome = 0
	_frame_delay = 0.0
	_latest = PackedByteArray()

func _drop() -> void:
	if _peer: _peer.disconnect_from_host()
	_peer = null
	connected = false
	_idle = 0.0
	_heartbeat = 0.0
	_hello_sent = false
	_in.clear()
	_out.clear()

func close() -> void:
	listener.stop()
	_drop()
	config = DEFAULTS.duplicate()
	_custom_selected = false
	_saved_custom.clear()
	_clear_match()
	phase = "idle"
	is_host = false
	error = ""
	addresses.clear()
	revision = 1
	round_id = 0
	_reset_series()

func _fail(message:String) -> void:
	_drop()
	error = message
	host_ready = false
	guest_ready = false
	if is_host and phase=="lobby" and listener.is_listening():
		_reset_series()
		revision += 1
		return
	listener.stop()
	# A peer may leave as soon as the scoreboard appears. Keep the final score.
	if phase!="result": phase = "error"

func host(bind_ip := "*",port := PORT) -> bool:
	close()
	is_host = true
	if listener.listen(port,bind_ip)!=OK:
		_fail("Не удалось открыть TCP %d. Возможно, порт занят." % port)
		return false
	addresses = Audience.local_ips()
	phase = "lobby"
	return true

func join(ip:String,port := PORT) -> bool:
	close()
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address() or ip.contains(":"):
		_fail("Укажи IPv4 ведущего")
		return false
	phase = "connecting"
	_peer = StreamPeerTCP.new()
	if _peer.connect_to_host(ip,port)!=OK:
		_fail("Не удалось подключиться к лобби")
		return false
	return true

func preset_index() -> int:
	if _custom_selected: return CUSTOM
	for i in PRESETS.size():
		var matches := true
		for key in PRESETS[i]:
			if config[key]!=PRESETS[i][key]:
				matches = false
				break
		if matches: return i
	return CUSTOM

func set_preset(index:int) -> void:
	if phase!="lobby" or index<0 or index>CUSTOM or index==preset_index(): return
	if not is_host:
		# One revision-bound request instead of a burst of stale per-rule edits.
		_command(RULE,KEYS.size(),index)
		return
	if preset_index()==CUSTOM:
		for key in PRESETS[0]: _saved_custom[key] = config[key]
	_custom_selected = index==CUSTOM
	config.merge(_saved_custom if _custom_selected else PRESETS[index],true)
	_rules_changed()

func set_rule(key:String,value:int) -> void:
	var i := KEYS.find(key)
	if phase!="lobby" or i<0 or value<LOW[i] or value>HIGH[i] or config[key]==value: return
	if key=="duration" and value%15!=0: return
	if not is_host:
		_command(RULE,i,value)
		return
	config[key] = value
	if PRESETS[0].has(key): _custom_selected = true
	_rules_changed()

func _rules_changed() -> void:
	calls_left = config.calls
	revision += 1
	host_ready = false
	guest_ready = false
	_state()

func toggle_ready() -> void:
	if phase!="lobby" or not connected: return
	if not is_host:
		_command(READY,int(not guest_ready))
		return
	host_ready = not host_ready
	_check_ready()

func _check_ready() -> void:
	if host_ready and guest_ready:
		phase = "playing"
		round_id += 1
		time_left = config.minutes*60.0
		attempts_left = config.attempts
	_state()

# Offline training reuses the same judgment and outcome rules, without a peer.
func start_practice(count:int) -> void:
	calls_left = config.calls
	phase = "practice"
	config.npc = count
	config.minutes = DEFAULTS.minutes
	attempts_left = config.attempts
	time_left = config.minutes*60.0
	spy_index = 0

func local_tick(dt:float) -> void:
	if warmup>0:
		warmup = maxf(0,warmup-dt)
	elif decision_left>0:
		decision_left = maxf(0,decision_left-dt)
		if decision_left<=0: _end_interview()
	elif interview>=0:
		interview_left = maxf(0,interview_left-dt)
		if answer_left>0:
			answer_left = maxf(0,answer_left-dt)
			if answer_left<=0:
				reply = choice if choice>=0 else _fallback
				history.append([question,reply])
				if interview_left>0: _state()
		if interview_left<=0: _begin_decision()

func call_guest(index:int) -> void:
	if warmup>0 or interview>=0 or calls_left<=0 or index<0 or index>config.npc: return
	if phase=="practice":
		if reachable(index): _begin_interview(index)
	elif phase=="playing" and not is_spy():
		_command(CALL_GUEST,index,calls_left)

func end_questions() -> void:
	if interview<0 or decision_left>0 or answer_left>0: return
	if phase=="practice": _begin_decision()
	elif phase=="playing" and not is_spy(): _command(END_QUESTIONS,interview,calls_left)

func _begin_decision() -> void:
	if interview<0 or decision_left>0 or answer_left>0: return
	interview_left = 0.0
	decision_left = DECISION_SECONDS
	_state()

func accuse_guest() -> void:
	if interview<0 or decision_left<=0: return
	if phase=="practice": _end_interview(true)
	elif phase=="playing" and not is_spy(): _command(DECIDE,interview,calls_left)

func release_guest() -> void:
	if interview<0 or decision_left<=0: return
	if phase=="practice":
		_end_interview()
	elif phase=="playing" and not is_spy():
		_command(RELEASE_GUEST,interview,calls_left)

func _begin_interview(index:int) -> void:
	if warmup>0 or interview>=0 or calls_left<=0 or index>config.npc or spy_index<0: return
	_reset_dialogue()
	stop_agent()
	calls_left -= 1
	interview = index
	interview_left = config.duration
	checks_left = config.checks
	_state()

func _end_interview(accused:=false) -> void:
	var target := interview
	_reset_dialogue()
	interview = -1
	interview_left = 0.0
	if accused: _judge(target)
	else: _state()

func practice_tick(dt:float,run) -> void:
	if phase!="practice" or warmup>0 or interview>=0: return
	final_phase = run.final_left>=0
	final_left = run.final_left
	if run.finished:
		_finish(4)
	elif not final_phase:
		time_left = maxf(0,time_left-dt)
		if time_left<=0: _finish(2)

func accuse(index:int) -> void:
	if warmup>0 or interview>=0: return
	if phase=="practice" and index>=0 and index<=config.npc:
		if reachable(index): _judge(index)
		return
	if is_spy() or phase!="playing" or index<0 or index>config.npc: return
	# Include the expected remaining attempts to avoid duplicate clicks.
	_command(ACCUSE,index,attempts_left)

func _judge(index:int) -> void:
	if warmup>0 or interview>=0 or spy_index<0 or index>config.npc: return
	if index==spy_index:
		_finish(1)
		return
	last_miss = index
	attempts_left -= 1
	if attempts_left==0:
		_finish(3)
		return
	if attempts_left==config.attempts-1 and not final_phase: time_left += 60.0
	_state()

func _finish(code:int,snapshot := PackedByteArray()) -> void:
	if phase not in ["playing","practice"]: return
	if phase=="playing":
		var sniper := int(host_spy)
		wins[sniper if code<=2 else 1-sniper] += 1
		shots[sniper] += config.attempts-attempts_left
		if code==1:
			shots[sniper] += 1
			var ms := roundi(elapsed*1000)
			if hits[sniper]==0 or ms<best_ms[sniper]: best_ms[sniper] = ms
			hits[sniper] += 1
	phase = "result"
	_outcome = code
	winner = "sniper" if code<=2 else "spy"
	reason = OUTCOMES[code]
	_state(snapshot)

func wants_lobby(local:bool) -> bool:
	return host_back if local==is_host else guest_back

func vote_lobby() -> void:
	if phase!="playing" or not connected: return
	if not is_spy():
		_command(RETURN_VOTE,int(not wants_lobby(true)))
		return
	if is_host: host_back = not host_back
	else: guest_back = not guest_back
	_check_votes()

func _check_votes() -> void:
	if host_back and guest_back: _back_to_lobby()
	else: _state()

func rematch() -> void:
	if phase!="result" or not connected: return
	if not is_spy():
		_command(REMATCH)
		return
	_back_to_lobby()

func _back_to_lobby() -> void:
	if phase=="result": host_spy = not host_spy
	_clear_match()
	revision += 1
	phase = "lobby"
	_state()

func snapshot_due() -> bool:
	return _frame_delay<=0

func publish(snapshot:PackedByteArray,index:int,final:bool,spy_finished:bool,final_seconds:float=-1) -> void:
	if not is_spy() or phase!="playing": return
	if index<0 or index>config.npc or (spy_index>=0 and spy_index!=index):
		_fail("Изменился состав участников матча")
		return
	spy_index = index
	if final and warmup<=0 and interview<0:
		if final_seconds>=0: final_left = final_seconds
		elif not final_phase: final_left = 20.0
		final_phase = true
	if spy_finished and warmup<=0 and interview<0:
		_finish(4,snapshot)
	elif _frame_delay<=0:
		_state(snapshot)
		_frame_delay = fmod(_frame_delay,Audience.RATE)+Audience.RATE

func take_snapshot() -> PackedByteArray:
	var snapshot := _latest
	_latest = PackedByteArray()
	return snapshot

# Fixed binary payloads. Control packets carry both the rule revision and
# round number so a delayed click cannot affect another lobby or match.
func _command(kind:int,a:=0,b:=0) -> void:
	var data := PackedByteArray()
	data.resize(10)
	data.encode_u32(0,revision)
	data.encode_u32(4,round_id)
	data[8] = a
	data[9] = b
	_send(kind,data)

func _state(snapshot := PackedByteArray()) -> void:
	if not connected: return
	var data := PackedByteArray()
	data.resize(STATE_BYTES)
	data.encode_u32(0,revision)
	data.encode_u32(4,round_id)
	for i in KEYS.size(): data[RULE_OFFSETS[i]] = config[KEYS[i]]
	data[13] = PHASES.find(phase)
	data[14] = int(host_ready) | int(guest_ready)<<1 | int(final_phase)<<2 | int(host_back)<<3 | int(guest_back)<<4
	if _custom_selected: data[14] |= CUSTOM_FLAG
	data[15] = attempts_left
	data[16] = last_miss+1
	data[17] = _outcome
	data[18] = spy_index+1 if phase=="result" else 0
	data.encode_u32(19,roundi(time_left*1000))
	data.encode_u32(23,roundi(maxf(0,final_left)*1000))
	data[27] = int(host_spy)
	var stats := [wins,shots,hits,best_ms]
	for i in stats.size():
		for player in 2: data.encode_u32(28+i*8+player*4,stats[i][player])
	data.encode_u32(60,roundi(elapsed*1000))
	data.encode_u16(64,ceili(warmup*1000))
	data[66] = interview+1
	data[67] = calls_left
	data.encode_u16(68,ceili(interview_left*1000))
	data[70] = question+1
	data[71] = reply+1
	data.encode_u16(72,ceili(answer_left*1000))
	data[74] = history.size()
	data[80] = checks_left
	data[81] = verdict+1
	data.encode_u16(82,ceili(decision_left*1000))
	security.write(data,SECURITY_OFFSET)
	data[MODE_OFFSET+1] = agent_index+1
	if phase=="playing" and report_left>0 and report_id>=0:
		data[MODE_OFFSET+6] = report_id+1
		data[MODE_OFFSET+7] = ceili(report_left*20)
	data.append_array(snapshot)
	_send(STATE,data)

func _apply(data:PackedByteArray) -> bool:
	if data.size()<STATE_BYTES or data[13]>=PHASES.size() or data[17]>=OUTCOMES.size(): return false
	for i in KEYS.size():
		if data[RULE_OFFSETS[i]]<LOW[i] or data[RULE_OFFSETS[i]]>HIGH[i]: return false
	var incoming:String = PHASES[data[13]]
	if data[27]>1 or (data[18]!=0)!=(incoming=="result") or (data[17]!=0)!=(incoming=="result"): return false
	if phase=="connecting":
		if incoming!="lobby": return false
	else:
		var swap := phase=="result" and incoming=="lobby"
		if bool(data[27])!=(host_spy!=swap): return false
		if phase=="result" and not swap: return false
		if phase=="lobby" and incoming=="result": return false
		var starting := phase=="lobby" and incoming=="playing"
		if data.decode_u32(4)!=round_id+int(starting): return false
		if phase!="lobby":
			if data.decode_u32(0)!=revision+int(incoming=="lobby"): return false
			for i in KEYS.size():
				if data[RULE_OFFSETS[i]]!=config[KEYS[i]]: return false
	var count := data[8]+1
	var report:int = data[MODE_OFFSET+6]-1
	var ticks:int = data[MODE_OFFSET+7]
	if report>=count or ticks>60 or (report<0)!=(ticks==0): return false
	if ticks and (incoming!="playing" or data[MODE_OFFSET]!=0 or data[MODE_OFFSET+5]==0): return false
	report_id = report
	report_left = ticks*.05
	var index:int = data[MODE_OFFSET+1]-1
	if index>=count or (index>=0 and data[MODE_OFFSET]==0): return false
	if data[MODE_OFFSET]==1 and data.size()>STATE_BYTES and index<0: return false
	if agent_index>=0 and incoming!="lobby" and index!=agent_index: return false
	agent_index = index
	if not security.read(data,SECURITY_OFFSET,count): return false
	if data.decode_u16(64)>PREVIEW*1000 or data[66]>count or data[67]>data[76] or data.decode_u16(68)>data[77]*1000: return false
	var decision_ms := data.decode_u16(82)
	if decision_ms>DECISION_SECONDS*1000 or (decision_ms>0 and data.decode_u16(68)>0): return false
	if (data[66]>0)!=(data.decode_u16(68)>0 or decision_ms>0): return false
	if data[66]>0 and (incoming!="playing" or data.decode_u16(64)>0 or data[67]==data[76]): return false
	if data[77]%15!=0 or data[80]>data[78] or data[81]>2: return false
	if data[66]==0 and (data[80]!=0 or data[81]!=0): return false
	if data[81]>0 and (data[71]==0 or data[80]>=data[78]): return false
	if data[70]>QUESTIONS.size() or data[71]>2 or data[74]*ANSWER_SECONDS>data[77]: return false
	if data[71]>0 and data[74]==0: return false
	if data[66]>0 and data[78]-data[80]>data[74]: return false
	if data.decode_u16(72)>ANSWER_SECONDS*1000 or data.decode_u16(72)>data.decode_u16(68): return false
	if data[70]==0:
		if data[71]!=0 or data.decode_u16(72)!=0 or data[74]!=0: return false
	elif data[66]==0 or (data[71]==0)!=(data.decode_u16(72)>0): return false
	if data[16]>count or data[18]>count or data[15]>data[10]: return false
	if data.size()>STATE_BYTES:
		if data.size()!=STATE_BYTES+Audience.HEADER+count*Audience.ROW: return false
		if data.decode_u32(STATE_BYTES)!=Audience.MAGIC or data[STATE_BYTES+4]!=count or data.decode_u16(STATE_BYTES+10)>4095: return false
		for off in range(STATE_BYTES+Audience.HEADER,data.size(),Audience.ROW):
			if data[off+9]>=Audience.ACTS.size() or data[off+10]>=Audience.ROLES.size(): return false
		_latest = data.slice(STATE_BYTES)
	host_spy = bool(data[27])
	var stats := [wins,shots,hits,best_ms]
	for i in stats.size():
		for player in 2: stats[i][player] = data.decode_u32(28+i*8+player*4)
	elapsed = data.decode_u32(60)*.001
	warmup = data.decode_u16(64)*.001
	if calls_left!=data[67] or interview!=data[66]-1: _reset_dialogue()
	checks_left = data[80]
	verdict = data[81]-1
	question = data[70]-1
	reply = data[71]-1
	answer_left = data.decode_u16(72)*.001
	if data[74]==history.size()+1 and reply>=0: history.append([question,reply])
	if data[74]!=history.size(): return false
	if verdict>=0: verified[history.size()-1] = verdict
	interview = data[66]-1
	calls_left = data[67]
	interview_left = data.decode_u16(68)*.001
	decision_left = decision_ms*.001
	revision = data.decode_u32(0)
	round_id = data.decode_u32(4)
	for i in KEYS.size(): config[KEYS[i]] = data[RULE_OFFSETS[i]]
	phase = PHASES[data[13]]
	if phase=="lobby":
		_clear_match()
	if not is_host: _custom_selected = (data[14]&CUSTOM_FLAG)!=0
	host_ready = (data[14]&1)!=0
	guest_ready = (data[14]&2)!=0
	final_phase = (data[14]&4)!=0
	host_back = (data[14]&8)!=0
	guest_back = (data[14]&16)!=0
	attempts_left = data[15]
	last_miss = data[16]-1
	_outcome = data[17]
	reason = OUTCOMES[_outcome]
	winner = ("sniper" if _outcome<=2 else "spy") if phase=="result" else ""
	spy_index = data[18]-1
	time_left = data.decode_u32(19)*.001
	final_left = data.decode_u32(23)*.001 if final_phase else -1.0
	connected = true
	return true

# Centimetre coordinates only. Keep the sniper's marks and target ID private.
# The operative sends intentions. The spy simulation owns collisions and reach.
func walk(direction:Vector2,tablet:bool) -> void:
	if not config.mode or phase!="playing" or is_spy() or interview>=0 or agent_index<0: return
	if _aim_delay>0 and direction==agent_motion and tablet==agent_tablet: return
	_aim_delay = Audience.RATE
	agent_motion = direction.limit_length()
	agent_tablet = tablet
	var data := PackedByteArray()
	data.resize(11)
	data.encode_u32(0,revision)
	data.encode_u32(4,round_id)
	data[8] = roundi(agent_motion.x*100)+100
	data[9] = roundi(agent_motion.y*100)+100
	data[10] = int(tablet)
	_send(WALK,data)

func reachable(index:int) -> bool:
	if not config.mode: return true
	return not agent_tablet and agent_index>=0 and index!=agent_index and agent_reach.is_valid() and agent_reach.call(index)

func send_aim(point:Vector3,source:=Vector3.ZERO) -> void:
	if config.mode: return
	if not source.is_finite() or source.length_squared()>6400: return
	if not point.is_finite() or point.length_squared()>6400: return
	if phase=="practice":
		origin = source
		aim = point
		return
	if phase!="playing" or is_spy() or not connected: return
	origin = source
	aim = point
	if _aim_delay>0: return
	_aim_delay = fmod(_aim_delay,Audience.RATE)+Audience.RATE
	var data := PackedByteArray()
	data.resize(20)
	data.encode_u32(0,revision)
	data.encode_u32(4,round_id)
	for axis in 3: data.encode_s16(8+axis*2,roundi(point[axis]*100))
	for axis in 3: data.encode_s16(14+axis*2,roundi(source[axis]*100))
	_send(AIM,data)

func _receive(kind:int,data:PackedByteArray) -> bool:
	if kind==WALK:
		if not connected or data.size()!=11 or data[8]>200 or data[9]>200 or data[10]>1: return false
		if phase!="playing" or not is_spy() or not config.mode or interview>=0: return true
		if data.decode_u32(0)!=revision or data.decode_u32(4)!=round_id: return true
		agent_timeout = .35
		agent_tablet = data[10]==1
		agent_motion = Vector2.ZERO if agent_tablet else (Vector2(data[8]-100,data[9]-100)*.01).limit_length()
		return true
	if kind==AIM:
		if config.mode: return true
		if not connected or data.size()!=20: return false
		if phase!="playing" or not is_spy(): return true
		if data.decode_u32(0)!=revision or data.decode_u32(4)!=round_id: return true
		var point := Vector3.ZERO
		for axis in 3: point[axis] = data.decode_s16(8+axis*2)*.01
		var source := Vector3.ZERO
		for axis in 3: source[axis] = data.decode_s16(14+axis*2)*.01
		if point.length_squared()>6400 or source.length_squared()>6400: return false
		origin = source
		aim = point
		return true
	if kind==LOG_PAGE: return _log_page(data)
	if kind==HEARTBEAT: return connected and data.is_empty()
	if kind==STATE:
		if phase in ["playing","result"]:
			if is_spy(): return false
		elif is_host: return false
		return _apply(data)
	if not connected:
		if not is_host or kind!=HELLO or not data.is_empty(): return false
		connected = true
		error = ""
		_state()
		return true
	if kind<RULE or kind>SECURITY_ORDER or data.size()!=10: return false
	if data.decode_u32(0)!=revision or data.decode_u32(4)!=round_id: return true
	if kind in [RULE,READY]:
		if not is_host or phase!="lobby": return true
	elif not is_spy(): return true
	match kind:
		RULE:
			if data[8]<KEYS.size(): set_rule(KEYS[data[8]],data[9])
			elif data[8]==KEYS.size(): set_preset(data[9])
		READY:
			if phase=="lobby" and data[8]<=1:
				guest_ready = data[8]==1
				_check_ready()
		ASK:
			if phase=="playing" and data[9]==calls_left*16+history.size(): _ask(data[8])
		CHECK_ANSWER:
			if phase=="playing" and data[8]==interview and data[9]==calls_left*16+history.size(): _check_answer()
		CALL_GUEST:
			if phase=="playing" and data[9]==calls_left and reachable(data[8]): _begin_interview(data[8])
		SECURITY_ORDER:
			if phase=="playing" and data[8] in [Security.DOC,Security.GUARD]:
				_authorize_order(data[8],data[9])
		END_QUESTIONS:
			if phase=="playing" and data[8]==interview and data[9]==calls_left: _begin_decision()
		RELEASE_GUEST, DECIDE:
			if phase=="playing" and decision_left>0 and data[8]==interview and data[9]==calls_left:
				_end_interview(kind==DECIDE)
		ACCUSE:
			if phase=="playing" and data[9]==attempts_left and reachable(data[8]): _judge(data[8])
		REMATCH: rematch()
		RETURN_VOTE:
			if phase=="playing" and data[8]<=1:
				if is_host: guest_back = data[8]==1
				else: host_back = data[8]==1
				_check_votes()
	return true

func _send(kind:int,data := PackedByteArray()) -> void:
	if not _peer: return
	if _out.size()+HEADER+data.size()>QUEUE_LIMIT:
		_fail("Соединение слишком медленное")
		return
	var off := _out.size()
	_out.resize(off+HEADER)
	_out.encode_u32(off,MAGIC)
	_out.encode_u16(off+4,data.size())
	_out[off+6] = kind
	_out.append_array(data)
	_heartbeat = 0.0

func _read() -> bool:
	var available := _peer.get_available_bytes()
	if available>0:
		var result := _peer.get_partial_data(mini(available,4096))
		if result[0]!=OK: return false
		_in.append_array(result[1])
	var off := 0
	while _in.size()-off>=HEADER:
		var length := _in.decode_u16(off+4)
		if _in.decode_u32(off)!=MAGIC or length>MAX_FRAME: return false
		if _in.size()-off<HEADER+length: break
		if not _receive(_in[off+6],_in.slice(off+HEADER,off+HEADER+length)): return false
		if not _peer: return true
		_idle = 0.0
		off += HEADER+length
	if off: _in = _in.slice(off)
	return true

func tick(dt:float) -> void:
	if phase=="playing" and not is_spy(): _aim_delay -= dt
	if is_host and listener.is_listening() and listener.is_connection_available():
		var incoming := listener.take_connection()
		if _peer: incoming.disconnect_from_host()
		else:
			_peer = incoming
			_peer.set_no_delay(true)
	if not _peer: return
	_peer.poll()
	var status := _peer.get_status()
	_idle += dt
	if _idle>TIMEOUT:
		_fail("Нет ответа от второго игрока")
		return
	if status==StreamPeerTCP.STATUS_CONNECTING: return
	if status!=StreamPeerTCP.STATUS_CONNECTED:
		_fail("Лобби недоступно или уже занято" if phase=="connecting" else "Второй игрок отключился")
		return
	if not is_host and not _hello_sent:
		_peer.set_no_delay(true)
		_send(HELLO)
		_hello_sent = true
	if not _read():
		_fail("Несовместимая версия игры или ошибка связи")
		return
	if not _peer: return
	if is_spy() and phase=="playing" and spy_index>=0:
		_frame_delay -= dt
		if warmup>0 or interview>=0:
			local_tick(dt)
			if warmup<=0 and interview<0: _state()
		else:
			security.tick(dt)
			elapsed += dt
			if final_phase: final_left = maxf(0,final_left-dt)
			else:
				time_left = maxf(0,time_left-dt)
				if time_left<=0: _finish(2)
	_heartbeat += dt
	if connected and _heartbeat>=1.0: _send(HEARTBEAT)
	if _out.is_empty(): return
	var sent := _peer.put_partial_data(_out)
	if sent[0]!=OK:
		_fail("Не удалось передать данные")
		return
	if sent[1]>0: _out = _out.slice(sent[1])

func order(action:int,target:int) -> void:
	if not config.mode: return
	if warmup>0 or interview>=0 or target<0 or target>config.npc: return
	if action==Security.DIVERT:
		if phase=="idle" or (phase=="playing" and is_spy()):
			_authorize_order(action,target)
	elif action in [Security.DOC,Security.GUARD]:
		if phase=="practice": _authorize_order(action,target)
		elif phase=="playing" and not is_spy(): _command(SECURITY_ORDER,action,target)

func _authorize_order(action:int,target:int) -> void:
	if not config.mode or (action==Security.DOC and not reachable(target)): return
	if warmup>0 or interview>=0: return
	if security.request(self,action,target): _state()
