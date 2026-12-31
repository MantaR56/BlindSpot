extends Node3D
# Light the exhibits independently of the shared architecture. No additional
# shadow maps. The grade is rendered below the menu, reticle and HUD.
var scene_light: DirectionalLight3D
var bounce := DirectionalLight3D.new()
var wash := CanvasLayer.new()
var grade := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var environment: Environment
var sunset := false
var studio := Node3D.new()

func setup(house:Node3D) -> void:
	sunset = house.terrace
	for node in house.get_children():
		if node is WorldEnvironment: environment = node.environment
		elif node is DirectionalLight3D: scene_light = node
		elif node is OmniLight3D:
			lamps.append(node)
			node.light_energy *= .74
	environment.ambient_light_color = Color("c2cdf3")
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 5.0
	environment.fog_depth_end = 31.0
	environment.fog_depth_curve = 1.65
	environment.fog_density = .31
	environment.fog_light_color = Color("384065")
	scene_light.rotation_degrees = Vector3(-65,-28,0)
	scene_light.light_color = Color("ffdbb0")
	scene_light.light_specular = .45
	scene_light.shadow_opacity = .8
	scene_light.shadow_normal_bias = .55
	add_child(bounce)
	bounce.rotation_degrees = Vector3(-24,142,0)
	bounce.light_color = Color("94bcff")
	bounce.light_energy = .23
	bounce.light_specular = .55
	if sunset:
		# The harbour sun sets behind the lighthouse. Long shadows cast towards the quay.
		scene_light.rotation_degrees = Vector3(-26,22,0)
		scene_light.light_color = Color("ffc18b")
		scene_light.shadow_opacity = .7
		scene_light.directional_shadow_max_distance = 48
		environment.ambient_light_color = Color("bbcef5")
		environment.fog_depth_begin = 20.
		environment.fog_depth_end = 122.
		environment.fog_light_color = Color("f5a492")
		environment.fog_density = .55
		bounce.rotation_degrees = Vector3(-27,-157,0)
		bounce.light_color = Color("b4c6ff")
		for p in house.targets + house.extra_targets:
			var q := Vector3(p.x,1,p.y)
			spot(self,q+Vector3(.32,2.7,.64),q,36,.69,4.2,"ffdda2")
	else:
		for x in [-3,0,3]:
			spot(self,Vector3(x,4.52,-6.8),Vector3(x,2.4,-8.9),32,1.25,4.65)
		for p in [Vector3(-10,1,-5.5),Vector3(10,1,5.5),Vector3(0,1,-3)]:
			spot(self,p+Vector3(.4,3.55,1.25),p,29,1.62,5.6)
		for x in [-9.5,0,9.5]:
			spot(self,Vector3(x,4.38,14.85),Vector3(x,1,12.7),39,1.45,6.1)
		# Cool window light falls across the two outer galleries.
		for side in [-1,1]:
			for z in [-2,6]:
				spot(self,Vector3(12.6*side,3.98,z),Vector3(8.7*side,.12,z+1.6),40,1.22,8.7,"7fc9fb")
	add_child(studio)
	studio.hide()
	spot(studio,Vector3(-1.28,2.5,3.45),Vector3(0,1.35,1.75),37,.76,4.0)
	spot(studio,Vector3(1.2,2.25,.78),Vector3(0,1.4,1.75),33,1.55,3.2,"ffb067")
	wash.layer = 0
	add_child(wash)
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.shader = preload("res://shaders/nocturne.gdshader")
	surface.material = grade
	wash.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func spot(parent:Node3D, at:Vector3, target:Vector3, angle:float, energy:float, radius:float, tint:="ffda9d") -> void:
	var l := SpotLight3D.new()
	parent.add_child(l)
	l.position = at
	l.look_at(target)
	l.light_color = Color(tint)
	l.light_energy = energy
	l.spot_range = radius
	l.spot_angle = angle
	l.spot_angle_attenuation = 1.48
	l.light_specular = .58

func quality(level:int) -> void:
	for node in get_children():
		if node is SpotLight3D: node.visible = level==2
	for l in lamps: l.visible = level>0
	scene_light.shadow_enabled = level>0
	scene_light.light_energy = [.93,.79,.69][level] if sunset else [.69,.57,.49][level]
	environment.ambient_light_energy = [.72,.59,.56][level] if sunset else [.62,.51,.46][level]
	environment.fog_enabled = level>0
	bounce.visible = level>0
	wash.visible = level==2
