extends RefCounted
const Caps = preload("res://src/keycaps.gd")

# A single offscreen contact sheet, refreshed only when the visible rows change.
# Its models share the geometry cache but never enter the match's physics world.
const Model = preload("res://src/guest_model.gd")
const ROWS := 5
const PIXELS := 112
const SPAN := .66
var atlas:SubViewport
var portraits := {}
var visible_ids := []
var order := []
var first := 0
var muted := {}
var prop_gray := StandardMaterial3D.new()

func setup(_game) -> void:
	prop_gray.albedo_color = Color("48545f")
	prop_gray.roughness = .9

func studio(game) -> void:
	atlas = SubViewport.new()
	atlas.size = Vector2i(PIXELS*ROWS,PIXELS)
	atlas.own_world_3d = true
	atlas.transparent_bg = true
	atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	atlas.positional_shadow_atlas_size = 0
	game.add_child(atlas)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SPAN
	camera.position = Vector3(0,1.515,2)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("dde9ff")
	camera.environment.ambient_light_energy = .66
	atlas.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-31,32,0)
	key.light_color = Color("fff0d6")
	key.light_energy = 1.7
	atlas.add_child(key)

func page(step:int) -> void:
	if order.size()>ROWS:
		first = posmod(first+step*ROWS,ceili(float(order.size())/ROWS)*ROWS)

func update_portraits(game,marks:Dictionary) -> void:
	var ids := marks.keys()
	if ids!=order:
		for id in ids:
			if not order.has(id): first = 0
		order = ids
		first = mini(first,maxi(order.size()-1,0)/ROWS*ROWS)
	var wanted := []
	for i in range(first,mini(first+ROWS,order.size())):
		wanted.append(order[order.size()-1-i])
	if wanted==visible_ids: return
	for id in portraits.keys():
		if not wanted.has(id):
			portraits[id].free()
			portraits.erase(id)
	visible_ids = wanted
	if wanted.is_empty(): return
	if not atlas: studio(game)
	for i in wanted.size():
		var id:int = wanted[i]
		var actor = game.people[id]
		if not portraits.has(id):
			var model := Model.new()
			atlas.add_child(model)
			model.setup(actor.appearance,actor.role)
			model.rotation.y = PI+.28
			portraits[id] = model
		portraits[id].position.x = (i-(ROWS-1)*.5)*SPAN
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE

func dim(body,enabled:bool) -> void:
	if not is_instance_valid(body): return
	for part in body.find_children("*","MeshInstance3D",true,false):
		if part.material_override is ShaderMaterial:
			part.set_instance_shader_parameter("lowlight",enabled)
	if body.prop: body.prop.material_override = prop_gray if enabled else null

func sync(game,marks:Dictionary,cleared:Dictionary) -> void:
	for id in muted.keys():
		if not cleared.has(id) or id>=game.people.size() or muted[id]!=game.people[id].body:
			dim(muted[id],false)
			muted.erase(id)
	for id in cleared:
		if id<0 or id>=game.people.size(): continue
		var body = game.people[id].body
		if not muted.has(id):
			dim(body,true)
			muted[id] = body
		elif body.prop and body.prop.material_override!=prop_gray:
			body.prop.material_override = prop_gray
	update_portraits(game,marks)

func draw(hud,game) -> void:
	if visible_ids.is_empty(): return
	var y := 126
	var paged := order.size()>ROWS
	var h := 38+60*visible_ids.size()+(25 if paged else 0)
	hud.draw_rect(Rect2(24,y,194,h),Color("0a1727ee"))
	hud.draw_rect(Rect2(24,y,2,h),hud.GOLD)
	hud.line_at(37,y+22,"ПОД НАБЛЮДЕНИЕМ",hud.GOLD,13)
	y += 31
	for i in visible_ids.size():
		var id:int = visible_ids[i]
		var p:Vector3 = game.people[id].position
		var room:String = game.house.zone(Vector2(p.x,p.z))
		var active:bool = game.scope.aim==id
		hud.draw_rect(Rect2(34,y,176,56),Color("284842") if active else Color("152737"))
		var rect := Rect2(36,y+2,52,52)
		hud.draw_rect(rect,Color("28404a"))
		hud.draw_texture_rect_region(atlas.get_texture(),rect,Rect2(i*PIXELS,0,PIXELS,PIXELS))
		hud.line_at(96,y+23,"№ %02d" % game.scope.number(id),hud.MINT if active else hud.LIGHT,17)
		hud.line_at(96,y+43,game.house.label(room),hud.MUTED,12)
		y += 60
	if paged: Caps.row(hud,38,y+16,[["Колесо","Листать"]],hud.MUTED,13)

func clear_all(_game) -> void:
	for body in muted.values(): dim(body,false)
	muted.clear()
	portraits.clear()
	order.clear()
	visible_ids.clear()
	first = 0
	if is_instance_valid(atlas): atlas.queue_free()
	atlas = null
