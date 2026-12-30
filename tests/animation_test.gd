extends SceneTree
const Model = preload("res://src/guest_model.gd")
const Jobs = preload("res://src/training.gd")
const Stream = preload("res://src/audience.gd")
var failures := 0

func expect(ok:bool,label:String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func _initialize() -> void:
	var gestures := Jobs.ACTS+["tablet","talk","listen","sit_talk","sit_listen"]
	for look in [1,4,12,23]:
		var m = Model.new()
		root.add_child(m)
		m.setup(look,"guest")
		for action in gestures:
			expect(Stream.ACTS.has(action),"network pose "+action)
			var showed := false
			var first := Vector3.ZERO
			var moved := false
			for i in 168:
				m.animate(0,0,action,1./60)
				for joint in [m.torso,m.head]+m.arms+m.elbows:
					if not joint.transform.is_finite():
						expect(false,"invalid joint "+action)
						break
				var palm:Vector3 = m.arms[1].transform*m.elbows[1].transform*m.PALM
				if i==18: first = palm
				if i>18 and first.distance_to(palm)>.08: moved = true
				if m.prop and m.prop.visible:
					showed = true
					expect(m.prop.mesh!=null and m.prop.transform.is_finite(),"hand prop "+action)
			if action in ["talk","sit_talk"]: expect(moved,"expressive speech")
			expect(showed==(action in ["swap","replica","bug","file","stash","score","sit_note","mail","tablet"]),"prop "+action)
			m.animate(0,0,"idle",.05)
			expect(not m.prop or not m.prop.visible,"hide on cancellation")
		m.free()
	print("Guest gestures and props: failures=",failures)
	quit(int(failures>0))
