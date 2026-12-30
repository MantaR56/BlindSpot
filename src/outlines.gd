extends RefCounted

# A second camera sees the same animated meshes, but no walls, other guests,
# contact shadows or HUD. The main camera still draws the scene normally.
const LAYER_NUMBER := 17
const EDGE = preload("res://shaders/outlines.gdshader")
var mask:SubViewport
var lens:Camera3D
var overlay:TextureRect
var selected := {}

func setup(game) -> void:
	if is_instance_valid(mask): return
	mask = SubViewport.new()
	mask.transparent_bg = true
	mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mask.positional_shadow_atlas_size = 0
	mask.world_3d = game.get_world_3d()
	game.add_child(mask)
	lens = Camera3D.new()
	lens.cull_mask = 1 << (LAYER_NUMBER-1)
	lens.environment = Environment.new()
	mask.add_child(lens)
	lens.current = true
	overlay = TextureRect.new()
	overlay.hide()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	overlay.texture = mask.get_texture()
	var material := ShaderMaterial.new()
	material.shader = EDGE
	overlay.material = material
	# Draw below the HUD CanvasLayer, including the scope's lens mask.
	game.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func flag(body:Node,enabled:bool) -> void:
	if not is_instance_valid(body): return
	for part in body.find_children("*","MeshInstance3D",true,false):
		if part.mesh is PlaneMesh: continue
		part.set_layer_mask_value(LAYER_NUMBER,enabled)

func sync(game,marks:Dictionary,_aim:int) -> void:
	if not is_instance_valid(mask): setup(game)
	for id in selected.keys():
		if not marks.has(id) or id>=game.people.size() or selected[id]!=game.people[id].body:
			flag(selected[id],false)
			selected.erase(id)
	for id in marks:
		if id<0 or id>=game.people.size(): continue
		var body = game.people[id].body
		if not selected.has(id):
			flag(body,true)
			selected[id] = body
		# Hand-held props can be created long after the guest was marked.
		if body.prop and not body.prop.get_layer_mask_value(LAYER_NUMBER):
			body.prop.set_layer_mask_value(LAYER_NUMBER,true)
	var active:bool = not selected.is_empty() and not game.paused and not game.end_screen() and not Input.is_physical_key_pressed(KEY_TAB)
	if active!=overlay.visible:
		overlay.visible = active
		mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active: return
	var target:Vector2i = Vector2i(game.hud.size.round())
	if mask.size!=target: mask.size = target
	lens.global_transform = game.camera.global_transform
	lens.fov = game.camera.fov
	lens.near = game.camera.near
	lens.far = game.camera.far

func clear_all(_game) -> void:
	for body in selected.values(): flag(body,false)
	selected.clear()
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
	if is_instance_valid(mask):
		mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
		mask.queue_free()
	mask = null
	lens = null
	overlay = null
