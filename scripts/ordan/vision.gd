extends RefCounted
## Local presentation only. The normal palette remains the data source for
## spells, the grimoire, cast recognition and every network snapshot.
const MODES := ["standard","deutan","protan","tritan","contrast"]
const LABELS := ["Color aid off","Color aid · Deuteranopia","Color aid · Protanopia",
	"Color aid · Tritanopia","Color aid · High contrast"]
const RIM := Color("070a13")
# Cool and warm inks chosen as pairs, with independent value steps.
# Each is tested under its own Machado transform and under greyscale.
const INKS := {
	"deutan": [Color("60aaff"),Color("ffdc73")],
	"protan": [Color("39b3f4"),Color("fff46a")],
	"tritan": [Color("9af5df"),Color("ff7e7a")],
	"contrast": [Color("adadad"),Color.WHITE]
}
static var _paths := {}
static var _school_inks := {}


static func clean(value: Variant) -> String:
	return value if value is String and value in MODES else MODES[0]


static func read(prefs: Variant) -> String:
	return clean(prefs.get("color_vision")) if prefs is Dictionary else MODES[0]


static func mode() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var save := tree.root.get_node_or_null("Save") if tree != null else null
	return read(save.get_value("settings",{})) if save != null else MODES[0]


static func caption(prefs: Variant) -> String:
	# An English key as expected by HubUI._menu_button.
	return LABELS[MODES.find(read(prefs))]


static func next_mode(value: Variant) -> String:
	return MODES[(MODES.find(clean(value))+1)%MODES.size()]


static func tone(profile: String, warm: bool, original: Color) -> Color:
	if not INKS.has(profile):
		return original
	return Color(INKS[profile][int(warm)],original.a)


## Project chroma (a*, b*) onto the two distinguishable inks for this
## profile. The simulation only selects an authored ink. Never display
## the simulation itself. Keep some of the original school colour and
## lift dark strokes away from their black edge. Glyphs carry identity.
static func school_ink(profile: String, id: String) -> Color:
	if profile=="contrast":
		return Color.WHITE
	var key := profile+"/"+id
	if _school_inks.has(key):
		return _school_inks[key]
	var color := GlyphBank.color_of(str(Grammar.school(id).get("symbol","")))
	if not INKS.has(profile):
		return color
	var first: Color = INKS[profile][0]
	var second: Color = INKS[profile][1]
	var cold := _chroma(first,profile)
	var axis := _chroma(second,profile)-cold
	var position := (_chroma(color,profile)-cold).dot(axis)/maxf(1.0,axis.length_squared())
	var ink := first.lerp(second,smoothstep(0.22,0.78,position))
	var mixed := color.lerp(ink,0.56).lerp(Color.WHITE,0.23)
	_school_inks[key] = mixed
	return mixed


static func _chroma(color: Color, profile: String) -> Vector2:
	var lab := VfxPalette.lab(VfxPalette.simulate(color,profile))
	return Vector2(lab.y,lab.z)


static func order_of(primary: String, payload := "", third := "") -> Array:
	var result := []
	for id: String in [primary,payload,third]:
		if not id.is_empty() and not path(id).is_empty():
			result.append(id)
	return result


## Unit-width template in the same screen coordinates as the local pen.
## Shared and immutable. Skip tiny segments, keep corners and endpoints.
static func path(id: String) -> PackedVector2Array:
	if _paths.has(id):
		return _paths[id]
	var symbol := str(Grammar.school(id).get("symbol",""))
	var reduced := PackedVector2Array()
	if symbol=="" or not GlyphShapes.has(symbol):
		return reduced
	var dense := GlyphShapes.build(symbol)
	var box := Rect2(dense[0],Vector2.ZERO)
	for p in dense:
		box = box.expand(p)
	var span := maxf(0.001,maxf(box.size.x,box.size.y))
	for i in dense.size():
		var p := (dense[i]-box.get_center())/span
		if reduced.is_empty() or p.distance_to(reduced[-1])>0.045 or i+1==dense.size():
			reduced.append(p)
	_paths[id] = reduced
	return reduced


static func held(canvas: CanvasItem, profile: String, schools: Array, centre: Vector2, span: float) -> void:
	if profile == "standard" or schools.is_empty():
		return
	var width := maxf(1.65,span*0.108)
	var stride := 1.52*span
	for i in schools.size():
		var id: String = schools[i]
		var origin := centre + Vector2.RIGHT*stride*(i-(schools.size()-1)*0.5)
		var points := Transform2D(0.0,Vector2.ONE*span,0.0,origin)*path(id)
		if points.size()<2:
			continue
		canvas.draw_polyline(points,RIM,width+maxf(2.3,span*0.15),true)
		canvas.draw_polyline(points,school_ink(profile,id),width,true)
		if i+1<schools.size():
			var p := origin+Vector2.RIGHT*stride*0.5
			canvas.draw_circle(p,width+0.65,RIM)
			canvas.draw_circle(p,width*0.61,Color.WHITE)
