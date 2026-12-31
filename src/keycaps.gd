extends RefCounted

# Each entry is [binding, action]. Multiple physical keys have separate caps.
const GOLD := Color("f6c477")
const PANEL := Color("101928")
const GAP := 16.
const CAP_FONT := 12

static func measure(t:String,px:int) -> float:
	return ThemeDB.fallback_font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x

static func cap_width(key:String) -> float:
	return maxf(19.,measure(key,CAP_FONT)+12.)

static func keys(binding:String) -> PackedStringArray:
	return binding.replace("/"," ").split(" ",false)

static func width(items:Array,px:=14) -> float:
	var total := GAP*maxi(0,items.size()-1)
	for item in items:
		var caps := keys(item[0])
		for key in caps: total += cap_width(key)+3
		if caps.size(): total += 4 if item[1] else -3
		total += measure(item[1],px)
	return total

static func row(canvas:Control,x:float,y:float,items:Array,tint:Color,px:=14,align:=HORIZONTAL_ALIGNMENT_LEFT,invert:=false) -> void:
	if align==HORIZONTAL_ALIGNMENT_CENTER: x -= width(items,px)*.5
	elif align==HORIZONTAL_ALIGNMENT_RIGHT: x -= width(items,px)
	var font := ThemeDB.fallback_font
	var mid := roundf(y-px*.36)
	var fill := PANEL if invert else GOLD
	for i in items.size():
		if i: x += GAP
		var item:Array = items[i]
		var caps := keys(item[0])
		for key in caps:
			var length := cap_width(key)
			var r := Rect2(roundf(x),mid-9,length,18)
			canvas.draw_rect(Rect2(r.position+Vector2(1,1),r.size-Vector2(2,0)),Color("ae7749"))
			canvas.draw_rect(r.grow_individual(-1,0,-1,0),fill)
			canvas.draw_rect(r.grow_individual(0,-1,0,-1),fill)
			canvas.draw_string(font,Vector2(r.position.x,mid+4),key,HORIZONTAL_ALIGNMENT_CENTER,length,CAP_FONT,GOLD if invert else PANEL)
			x += length+3
		if caps.size(): x += 4 if item[1] else -3
		if item[1]:
			canvas.draw_string(font,Vector2(x,y).round(),item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)
			x += measure(item[1],px)
