extends RefCounted

# One-way protocol. No RPC, commands, scene paths or Variant deserialization.
const PORT := 28731
const LIMIT := 8
const MAGIC := 0x36565342 # BSV6
const HEADER := 12
const ROW := 14
const RATE := 1.0/20.0
const ACTS := ["idle","walk","listen","talk","drink","inspect","cough","swap","bug","file","look","score","read","watch","wave","sit","sit_talk","sit_listen","sit_note","sit_read","sit_cough","replica","tune","stash","lamp","dial","mail","tablet"]
const ROLES := ["guest","staff","vip","guard"]
var listener := TCPServer.new()
var clients: Array[StreamPeerTCP] = []
var order: Array = []
# When the lobby creator is the sniper, preserve the spy's public actor order.
var relay := PackedByteArray()
var delay := 0.0
var link: StreamPeerTCP
var buffer := PackedByteArray()
var idle := 0.0
var error := ""
var addresses := PackedStringArray()

static func local_ips() -> PackedStringArray:
	var ips := PackedStringArray()
	for ip in IP.get_local_addresses():
		if ip.contains(":"): continue
		var second := int(ip.get_slice(".",1))
		if ip.begins_with("192.168.") or ip.begins_with("10.") or (ip.begins_with("172.") and second in range(16,32)) or (ip.begins_with("100.") and second in range(64,128)):
			ips.append(ip)
	return ips

func host(count:int, bind_ip := "*", port := PORT) -> bool:
	stop_host()
	error = ""
	if listener.listen(port,bind_ip)!=OK:
		error = "Не удалось открыть TCP %d" % port
		return false
	addresses.clear()
	addresses = local_ips()
	order = range(count)
	order.shuffle()
	delay = 0.0
	return true

func stop_host() -> void:
	relay = PackedByteArray()
	listener.stop()
	for c in clients: c.disconnect_from_host()
	clients.clear()

func close() -> void:
	stop_host()
	if link: link.disconnect_from_host()
	link = null
	buffer.clear()

func snapshot(game) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(HEADER+ROW*order.size())
	data.encode_u32(0,MAGIC)
	data[4] = order.size()
	data[5] = int(game.paused and not game.in_match()) | (int(game.run.finished or game.duel.phase=="result")<<1)
	# Send one global voice rule. Do not send a spy-specific gender flag.
	data[5] |= game.duel.config.cough<<3
	data[5] |= int(game.house.terrace)<<5
	data[5] |= int(game.duel.config.mode)<<6
	data.encode_u32(6,roundi(game.run.elapsed*1000))
	data.encode_u16(10,game.house.trace_mask)
	var off := HEADER
	for index in order:
		var actor = game.people[index]
		data.encode_s16(off,roundi(actor.position.x*1000))
		data.encode_s16(off+2,roundi(actor.position.z*1000))
		data.encode_s16(off+4,roundi(wrapf(actor.body.rotation.y,-PI,PI)*10000))
		data.encode_u16(off+6,roundi(fposmod(actor.phase,TAU)*10000))
		data[off+8] = 0 if actor.velocity==Vector3.ZERO else clampi(roundi(actor.get_real_velocity().length()*100),0,200)
		data[off+9] = ACTS.find(actor.action)
		data[off+10] = ROLES.find(actor.role)
		data.encode_u16(off+11,actor.appearance)
		data[off+13] = actor.hub+1
		off += ROW
	return data

func broadcast(game,dt:float) -> void:
	if not listener.is_listening(): return
	delay -= dt
	if delay>0: return
	delay = fmod(delay,RATE)+RATE
	for i in LIMIT:
		if not listener.is_connection_available(): break
		var c := listener.take_connection()
		if clients.size()>=LIMIT:
			c.disconnect_from_host()
		else:
			c.set_no_delay(true)
			clients.append(c)
	if clients.is_empty(): return
	var bytes := snapshot(game) if relay.is_empty() else relay
	if not relay.is_empty() and game.duel.phase=="result" and (relay[5]&2)==0:
		bytes = relay.duplicate()
		bytes[5] |= 2
	for i in range(clients.size()-1,-1,-1):
		var c := clients[i]
		c.poll()
		if c.get_status()==StreamPeerTCP.STATUS_CONNECTED and c.get_available_bytes()==0:
			var sent := c.put_partial_data(bytes)
			if sent[0]==OK and sent[1]==bytes.size(): continue
		c.disconnect_from_host()
		clients.remove_at(i)

func join(ip:String,port := PORT) -> void:
	close()
	error = ""
	idle = 0.0
	if not ip.is_valid_ip_address() or ip.contains(":"):
		error = "Укажи IPv4 ведущего"
		return
	link = StreamPeerTCP.new()
	if link.connect_to_host(ip,port)!=OK: fail("Нет соединения с ведущим")

func fail(reason:String) -> PackedByteArray:
	error = reason
	close()
	return PackedByteArray()

func poll(dt:float) -> PackedByteArray:
	var latest := PackedByteArray()
	if not link: return latest
	idle += dt
	link.poll()
	if idle>5.0: return fail("Ведущий не отвечает")
	if link.get_status()==StreamPeerTCP.STATUS_CONNECTING: return latest
	if link.get_status()!=StreamPeerTCP.STATUS_CONNECTED: return fail("Трансляция недоступна")
	var n := link.get_available_bytes()
	if n>0:
		var read := link.get_partial_data(mini(n,32768))
		if read[0]!=OK: return fail("Связь прервана")
		buffer.append_array(read[1])
	while buffer.size()>=HEADER:
		if buffer.decode_u32(0)!=MAGIC or buffer[4]<9 or buffer[4]>61 or buffer.decode_u16(10)>4095:
			return fail("Несовместимая трансляция")
		var length := HEADER+buffer[4]*ROW
		if buffer.size()<length: break
		latest = buffer.slice(0,length)
		buffer = buffer.slice(length)
		idle = 0.0
	for off in range(HEADER,latest.size(),ROW):
		if latest[off+9]>=ACTS.size() or latest[off+10]>=ROLES.size():
			return fail("Ошибка данных трансляции")
	return latest
