extends Node

# Shared room tone and local interface feedback. Never play a private spy cue
# on the sniper's machine, including when both roles run in a solo round.
var music := AudioStreamPlayer.new()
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
	var track := "res://audio/noir.ogg"
	var jazz:AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(track) if FileAccess.file_exists(track) else load(track)
	jazz.loop = true
	music.stream = jazz
	music.volume_db = -80
	add_child(music)
	if audible:
		hall.play()
		music.play()
		music.stream_paused = true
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

func music_gain(game) -> float:
	if game.screen!="front" and not game.settings.play_music: return 0.0
	# Half volume matches the original menu mix. Leave space for the cough.
	return game.settings.music*.01*db_to_linear(-3.0)

func mix_room(game,dt:float) -> void:
	if not audible: return
	var target := music_gain(game)
	var gain := lerpf(music.volume_linear,target,1.0-exp(-10*dt))
	if absf(gain-target)<.001: gain = target
	music.volume_linear = gain
	if music.stream_paused!=(gain==0.0): music.stream_paused = gain==0.0
	var level := -10.0
	if game.screen=="front": level = -24
	elif game.paused: level = -80
	elif game.scope: level = -12 if game.scope.optics else -16
	elif game.player and not game.viewer:
		level = -18.0 if game.player.hub>=0 and game.player.voice in ["talk","listen"] else -80.0
	hall.volume_db = lerpf(hall.volume_db,level,1.0-exp(-8*dt))
