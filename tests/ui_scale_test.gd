extends SceneTree
const Game = preload("res://src/main.gd")

func _initialize():
	var failures := 0
	for check in [
		[Vector2i(1280,720),1080,Vector2i(1280,720)],
		[Vector2i(1920,1080),1080,Vector2i(1920,1080)],
		[Vector2i(2560,1440),1440,Vector2i(1920,1080)],
		[Vector2i(3440,1440),1440,Vector2i(2580,1080)],
		[Vector2i(3840,2160),2160,Vector2i(1920,1080)],
		[Vector2i(960,540),1080,Vector2i(1280,720)]
	]:
		if Game.canvas_size(check[0],check[1])!=check[2]:
			printerr("Unexpected UI size for ",check)
			failures += 1
	print("UI size: failures=",failures)
	quit(int(failures>0))
