extends RefCounted

# A replay contains data only. No Variant deserialization or resource paths.
const Audience = preload("res://src/audience.gd")
const PATH := "user://last.bsr"
const MAGIC := 0x33525342
const V2 := 0x32525342 # BSR2
const OLD_MAGIC := 0x31525342 # BSR1
const OLD_STREAM := 0x33565342 # BSV3
const MAX_FRAMES := 9600
const MAX_NOTES := 8192
const MAX_LABEL := 512

static func exists() -> bool:
	return FileAccess.file_exists(PATH)

static func save(review) -> bool:
	var n:int = review.times.size()
	if n<1 or n>MAX_FRAMES or review.notes.size()>MAX_NOTES: return false
	if review.frames.size()!=n or review.poses.size()!=n or review.aims.size()!=n: return false
	var count:int = review.frames[0].size()
	if count<1 or count>61 or review.spy<0 or review.spy>=count: return false
	var file := FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_32(MAGIC)
	file.store_16(n)
	file.store_16(review.notes.size())
	file.store_8(count)
	file.store_8(review.spy)
	for i in n:
		if review.frames[i].size()!=count or review.poses[i].size()!=Audience.HEADER+Audience.ROW*count: return false
		file.store_double(review.times[i])
		var aim:Vector3 = review.aims[i]
		file.store_float(aim.x)
		file.store_float(aim.y)
		file.store_float(aim.z)
		file.store_buffer(review.frames[i].to_byte_array())
		file.store_buffer(review.poses[i])
	for note in review.notes:
		var label:PackedByteArray = note[2].to_utf8_buffer()
		if label.size()>MAX_LABEL or note[1]<-1 or note[1]>=count: return false
		file.store_double(note[0])
		file.store_8(note[1]+1)
		file.store_16(label.size())
		file.store_buffer(label)
	file.flush()
	if file.get_error()!=OK: return false
	file.close()
	var path := ProjectSettings.globalize_path(PATH)
	return DirAccess.rename_absolute(path+".tmp",path)==OK

static func load_into(review) -> bool:
	var file := FileAccess.open(PATH,FileAccess.READ)
	if not file or file.get_length()<10: return false
	var version := file.get_32()
	if version not in [MAGIC,V2,OLD_MAGIC]: return false
	var n := file.get_16()
	var entries := file.get_16()
	var count := file.get_8()
	var spy := file.get_8()
	if n<1 or n>MAX_FRAMES or entries>MAX_NOTES or count<1 or count>61 or spy>=count: return false
	var packet_size := Audience.HEADER+Audience.ROW*count-int(version==OLD_MAGIC)-int(version!=MAGIC)
	var min_bytes := 10+n*(20+count*8+packet_size)+entries*11
	var length := file.get_length()
	if length<min_bytes or length>min_bytes+entries*MAX_LABEL: return false
	var times := PackedFloat64Array()
	var frames := []
	var aims := []
	var poses := []
	var notes := []
	for i in n:
		var t := file.get_double()
		if not is_finite(t) or t<0 or t>4294967 or (i>0 and t<times[-1]): return false
		var aim := Vector3(file.get_float(),file.get_float(),file.get_float())
		if aim!=Vector3.INF and (not aim.is_finite() or aim.length_squared()>1000000): return false
		var points := file.get_buffer(count*8).to_vector2_array()
		if points.size()!=count: return false
		for point in points:
			if not point.is_finite() or point.length_squared()>4096: return false
		var data := file.get_buffer(packet_size)
		if data.size()!=packet_size or data[4]!=count or ((data[5]&~96)>>3)>2: return false
		if version==OLD_MAGIC:
			# BSV3 only recorded the swapped ring in flag bit 2.
			if data.decode_u32(0)!=OLD_STREAM: return false
			data.insert(10,(data[5]>>2)&1)
			data[5] &= ~4
			data.encode_u32(0,Audience.MAGIC)
		if version!=MAGIC:
			if version==V2 and data.decode_u32(0)!=0x34565342: return false
			data.insert(11,0)
			data.encode_u32(0,Audience.MAGIC)
		if data.decode_u32(0)==0x35565342: data.encode_u32(0,Audience.MAGIC)
		if data.decode_u32(0)!=Audience.MAGIC or data.decode_u16(10)>4095: return false
		for off in range(Audience.HEADER,data.size(),Audience.ROW):
			if data[off+9]>=Audience.ACTS.size() or data[off+10]>=Audience.ROLES.size() or data[off+13]>10: return false
		times.append(t)
		frames.append(points)
		poses.append(data)
		aims.append(aim)
	for i in entries:
		if file.get_position()+11>length: return false
		var t := file.get_double()
		var id := file.get_8()-1
		var size := file.get_16()
		if not is_finite(t) or t<0 or t>4294967 or id>=count or size>MAX_LABEL or file.get_position()+size>length: return false
		var bytes := file.get_buffer(size)
		var label := bytes.get_string_from_utf8()
		if label.to_utf8_buffer()!=bytes: return false
		notes.append([t,id,label])
	if file.get_position()!=length or file.get_error()!=OK: return false
	# Only replace a valid current recording after validating the whole file.
	review.times = times
	review.frames.assign(frames)
	review.poses.assign(poses)
	review.aims.assign(aims)
	review.notes.assign(notes)
	review.spy = spy
	return true
