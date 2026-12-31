extends SceneTree

const Estate = preload("res://src/estate.gd")
const Tablet = preload("res://src/tablet.gd")
var failures := 0

func expect(ok:bool,what:String):
	if not ok:
		printerr("FAIL: ",what)
		failures += 1

func _initialize():
	call_deferred("test")

func test():
	for terrace in [false,true]:
		var h = Estate.new()
		root.add_child(h)
		h.setup(terrace)
		var camera := Camera3D.new()
		h.add_child(camera)
		camera.current = true
		var obstacles:int = h.walls.size()
		expect(h.cameras==null,"no rig in other modes")
		h.set_cameras(true)
		var rig = h.cameras
		expect(rig.heads.size()==Tablet.MOUNTS.size(),"one housing per feed")
		for i in Tablet.MOUNTS.size():
			camera.position = Tablet.MOUNTS[i]
			await process_frame
			await process_frame
			for j in rig.heads.size():
				expect(rig.heads[j].visible==(i!=j),"housing visibility %d/%d"%[i,j])
		camera.position = Vector3(0,2,4)
		await process_frame
		await process_frame
		expect(rig.heads.all(func(head): return head.visible),"physical heads restored")
		h.set_cameras(false)
		expect(not rig.visible,"hidden after role change")
		h.set_cameras(true)
		expect(h.cameras==rig and rig.visible and obstacles==h.walls.size(),"reuse without changing routes")
		h.queue_free()
		await process_frame
	print("Camera rig: failures=",failures)
	quit(int(failures>0))
