extends Node3D
# The physical lenses use the exact same optical centres as the tablet feeds.
const Tablet = preload("res://src/tablet.gd")
const MATTE := "111b28"
const IVORY := "f3e5c4"
const FEET := [Vector3(6,0,5),Vector3(-6,0,1),Vector3(5,0,11),Vector3(-5,0,9)]
const POLES := [0,1,0,2,2,3]

func build(h) -> void:
	process_priority = 100
	if h.terrace:
		# Set into existing planters so the masts cannot obstruct footpaths.
		for foot in FEET:
			h.instance(foot+Vector3.UP*2.35,Vector3(.126,4.7,.126),MATTE,Basis.IDENTITY,"round")
			for y in [1.01,1.14,3.54,4.45,4.63]:
				h.instance(foot+Vector3.UP*y,Vector3(.168,.063,.168),h.BRASS,Basis.IDENTITY,"round")
			h.instance(foot+Vector3.UP*4.74,Vector3(.195,.17,.195),"cove",Basis.IDENTITY,"leaf")
	for i in Tablet.MOUNTS.size():
		var lens:Vector3 = Tablet.MOUNTS[i]
		var f := lens.direction_to(Tablet.LOOK[i])
		var pivot := lens-f*.29
		var top := Vector3(pivot.x,4.5 if h.terrace else 4.99,pivot.z)
		if h.terrace:
			var base:Vector3 = FEET[POLES[i]]+Vector3.UP*top.y
			link(h,base,top,.09,MATTE)
			var brace := base.lerp(top,.34)
			link(h,base-Vector3.UP*.48,brace,.055,h.BRASS)
		link(h,top,pivot,.079,MATTE)
		h.instance(top-Vector3.UP*.052,Vector3(.242,.107,.242),h.BRASS,Basis.IDENTITY,"round")
	h.bake(self)
	for i in Tablet.MOUNTS.size():
		var shell := Node3D.new()
		add_child(shell)
		heads.append(shell)
		var lens:Vector3 = Tablet.MOUNTS[i]
		var axis := Basis.looking_at(Tablet.LOOK[i]-lens)
		h.instance(lens+axis.z*.31,Vector3(.34,.235,.41),IVORY,axis)
		h.instance(lens+axis.z*.32+axis.y*.128,Vector3(.381,.052,.555),MATTE,axis)
		h.instance(lens+axis.z*.398,Vector3(.345,.241,.045),h.BRASS,axis)
		var rotor := axis*Basis(Vector3.RIGHT,PI*.5)
		for row in [[.112,.245,.11,MATTE],[.068,.217,.024,h.BRASS],[.033,.194,.058,MATTE],[.005,.148,.014,"ice"]]:
			h.instance(lens+axis.z*row[0],Vector3(row[1],row[2],row[1]),row[3],rotor,"round")
		for s in [-1,1]:
			for j in 3:
				h.instance(lens+axis*Vector3(.172*s,.024,.422+.026*j),Vector3(.013,.079,.011),MATTE,axis)
			h.instance(lens+axis*Vector3(.174*s,.004,.217),Vector3(.023,.055,.055),"beacon",axis,"leaf")
		h.bake(shell)

var heads: Array[Node3D] = []

# Hide only the housing around the active feed. Restores it on leaving PTZ.
func _process(_dt:float) -> void:
	if not visible: return
	var camera := get_viewport().get_camera_3d()
	if camera:
		for i in heads.size():
			heads[i].visible = camera.global_position.distance_squared_to(Tablet.MOUNTS[i])>.32

static func link(h,a:Vector3,b:Vector3,width:float,dye:String) -> void:
	var axis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	h.instance((a+b)*.5,Vector3(width,a.distance_to(b),width),dye,axis,"round")
