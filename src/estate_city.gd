extends RefCounted

# A separate RNG keeps the skyline independent of spawn order and match seeds.
static func build(h,environment:Environment) -> void:
	var sky := Sky.new()
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://shaders/estate_dusk.gdshader")
	sky.sky_material = dusk
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.fog_sky_affect = 0.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 192906
	# All towers share one multimesh. The lower storeys of the mansion
	# continue below the playable floor so it never floats over the city.
	h.box(Vector3(0,-29.3,4),Vector3(26,58,26),"tower")
	h.box(Vector3(0,-59,4),Vector3(510,1,510),"tower")
	for ring in 6:
		var radius := (62.0 if h.terrace else 43.0)+ring*30
		var count := int(TAU*radius/23)
		for j in count:
			var a := TAU*(j+rng.randf_range(-.12,.12))/count+ring*.47
			var p := Vector3(sin(a),0,cos(a))*radius+Vector3(0,0,4)
			var width := rng.randf_range(10,17)
			var depth := rng.randf_range(10,15)
			var top := rng.randf_range(-25,7)+ring*3
			if h.terrace and ring<2 and p.z>0: top -= 12
			if j%4==0: top += rng.randf_range(7,18)
			h.box(p+Vector3.UP*(top-59)*.5,Vector3(width,top+59,depth),"tower")
			for k in rng.randi_range(0,3):
				var ht := rng.randf_range(2,5)
				width *= .72
				depth *= .72
				h.box(p+Vector3.UP*(top+.5*ht),Vector3(width,ht,depth),"tower")
				top += ht
			if j%4==0:
				h.box(p+Vector3.UP*(top+3),Vector3(.32,6,.32),"tower")
				h.box(p+Vector3.UP*(top+6.1),Vector3(.52,.39,.52),"beacon")
