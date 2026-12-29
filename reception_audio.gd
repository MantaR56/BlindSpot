extends Node

# Shared room tone and local interface feedback. Never play a private spy cue
# on the sniper's machine, including when both roles run in a solo round.
var hall := AudioStreamPlayer.new()
var effects := {}
var audible := false

func _ready() -> void:
	audible = AudioServer.get_driver_name()!="Dummy"
	var file := "res://audio/hall.ogg"
	var room:AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(file) if FileAccess.file_exists(file) else load(file)
	room.loop = true
	hall.stream = room
	hall.volume_db = -20
	add_child(hall)
	if audible: hall.play()
	for id in ["click","focus","mark","release"]:
		var path := "res://audio/%s.wav" % id
		var cue := AudioStreamPlayer.new()
		cue.stream = AudioStreamWAV.load_from_file(path) if FileAccess.file_exists(path) else load(path)
		cue.max_polyphony = 2
		add_child(cue)
		effects[id] = cue

func play(id:String,pitch:=1.0,level:=-6.0) -> void:
	if not audible: return
	var cue:AudioStreamPlayer = effects[id]
	cue.pitch_scale = pitch
	cue.volume_db = level
	cue.play()

func mix_room(game,dt:float) -> void:
	if not audible: return
	var level := -10.0
	if game.screen=="front": level = -14
	elif game.paused: level = -23
	elif game.scope: level = -12 if game.scope.optics else -16
	elif game.player and not game.viewer:
		level = -18.0 if game.player.hub>=0 and game.player.voice in ["talk","listen"] else -80.0
	hall.volume_db = lerpf(hall.volume_db,level,1.0-exp(-8*dt))
