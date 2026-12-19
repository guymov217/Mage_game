extends CanvasLayer
## Trial-only cues. Glyph examples come straight from the recognizer bank.
const GOLD := Color("eace94")
const INK := Color("10182dee")
const WHITE := Color("ffefd3")
const MINT := Color("90dccc")
var d
var _ui: Control
var _font: Font
var _text := {}
var _glyphs := {}
var _reward_marks: Array[Dictionary] = []
var _school_colors := {}
var _tones := {}
var _ward: MeshInstance3D
var _ink_cfg := {}
var _ink_left := 0.0
var _next_drip := 0.0
var _bead: BoxMesh
var _pigment: Color

static func strings() -> Dictionary:
	var lang := SpellNames.current_code()
	if lang == "en":
		return {}
	var path := "res://i18n/creatures/%s.json" % lang
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}


func _ready() -> void:
	layer = 6
	_text = strings()
	_font = OrdanFonts.name_font()
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)
	_ui.draw.connect(_paint)
	_ward = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.025
	disc.top_radius = 0.94
	disc.bottom_radius = 0.94
	disc.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.23, 0.78, 1.0, 0.19)
	disc.material = mat
	_ward.mesh = disc
	_ward.visible = false
	d.add_child(_ward)


func _process(_dt: float) -> void:
	_ui.queue_redraw()
	if d.has_effect("ink") or _ink_left > 0.0:
		_show_ink()
	_ward.visible = d.warded()
	if _ward.visible:
		_ward.global_position = d.player() + d.aim() * 0.85
		_ward.global_basis = Basis(Quaternion(Vector3.UP, d.aim().normalized()))


func _show_ink() -> void:
	if _ink_cfg.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/ink_drops.json"))
		_ink_cfg = raw.disrupt
		_pigment = Color(raw.look.palette.trace_blot)
		_bead = BoxMesh.new()
		_bead.size = Vector3(0.035, 0.057, 0.035)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(raw.look.palette.body)
		mat.roughness = 0.16
		_bead.material = mat
	_ink_left = clampf(d.effect_left("ink") / Tuning.f("creature.ink.accuracy_s"), 0.0, 1.0)
	var trace: WandTrace = d.yard.caster.last_trace
	if is_instance_valid(trace):
		var lengths: Array = _ink_cfg.trace_blot_len_m.value
		var blot := Vector3(_ink_cfg.trace_blot_every_m.value, lengths[0] * _ink_left, lengths[1] * _ink_left)
		trace.set_ink_blot(blot if _ink_left > 0.0 else Vector3.ZERO, _pigment)
	if _ink_left <= 0.0:
		_next_drip = 0.0
		return
	if d.clock < _next_drip or d.wizard.held_wand() == null:
		return
	_next_drip = d.clock + float(_ink_cfg.wand_drip_s.value)
	var drip := MeshInstance3D.new()
	drip.mesh = _bead
	drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(drip)
	# Even with full mana the bead starts entirely below the reading light.
	drip.global_position = d.hand() - Vector3.UP * (Tuning.f("wizard.wand_orb_radius_m") + _bead.size.y * 0.5)
	drip.reset_physics_interpolation()
	var fall := sqrt(2.0 * maxf(0.0, drip.global_position.y) / float(ProjectSettings.get_setting("physics/3d/default_gravity")))
	var tween := drip.create_tween()
	tween.tween_property(drip, "global_position:y", 0.008, fall).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(drip, "scale", Vector3(3.5, 0.15, 3.5), 0.06)
	tween.tween_property(drip, "scale", Vector3.ZERO, 1.0)
	tween.tween_callback(drip.queue_free)


func word(s: String) -> String:
	return _text.get(s, s)


func _label(s: String, p: Vector2, sz: int, tint: Color = WHITE, width := -1.0) -> void:
	# Fit long translated school names and notices in their existing bounds.
	if width > 0.0:
		var required := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		if required > width:
			sz = maxi(12, floori(sz * width / required))
	var align := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	_ui.draw_string_outline(_font,p,s,align,width,sz,5,Color("080c1fde"))
	_ui.draw_string(_font,p,s,align,width,sz,tint)


func _icon(school: String, origin: Vector2) -> void:
	if not _glyphs.has(school):
		var path := GlyphBank.canonical_path(d.glyph(school))
		if path.is_empty():
			return
		var bounds := Rect2(path[0], Vector2.ZERO)
		for point in path:
			bounds = bounds.expand(point)
		var factor := 42.0 / maxf(bounds.size.x, maxf(0.001, bounds.size.y))
		var points := PackedVector2Array()
		for point in path:
			points.append((point - bounds.get_center()) * factor)
		_glyphs[school] = points
		_school_colors[school] = Wizard.school_color(school).lightened(0.27)
	var line: PackedVector2Array = _glyphs[school]
	_ui.draw_set_transform(origin)
	_ui.draw_polyline(line, _school_colors[school], 3.0, true)
	_ui.draw_circle(line[0], 3.5, GOLD)
	_ui.draw_set_transform(Vector2.ZERO)
	_label(word(school.capitalize()),origin + Vector2(-60,49),17,WHITE,120)


func _paint() -> void:
	var size := _ui.size
	var row: Dictionary = d.encounters()[d.room]
	var top := Vector2(28,26)
	if d.has_effect("dark"):
		_ui.draw_rect(Rect2(Vector2.ZERO, size), Color(0.001,0.004,0.012,0.89))
		for a in d.active:
			var camera: Camera3D = d.yard.magister
			if not camera.is_position_behind(a.pos()):
				var where := camera.unproject_position(a.pos()+Vector3.UP*a.extent.y*0.23)
				for dx in [-5,5]:
					_ui.draw_circle(where+Vector2(dx,0),3.2,Color("ffb53d"))
	if d.has_effect("ink") and d.drawing():
		for i in 4:
			var pen: Vector2 = d.yard.caster.pen
			_ui.draw_circle(pen + Vector2.from_angle(i*2.4)*(4+i*5), (4+i)*_ink_left, Color("0b0c24da"))
	_ui.draw_rect(Rect2(top, Vector2(330,86)), INK)
	_ui.draw_rect(Rect2(top, Vector2(3,86)), GOLD)
	_label("%s   /   %02d     ·     %02d / %02d" % [word("Academy trials"),int(row.stats.chapter.value),d.room+1,d.encounters().size()],top+Vector2(18,29),19,GOLD)
	var title := word(d.label_for(row.id))
	if d.mixed:
		title = word("Ink Drops") + " + " + word("Foldling")
	elif d.active.size() == 1 and row.id == "foldling_crane":
		title += "  ·  " + word(String(d.active[0].model_id).trim_prefix("foldling_").capitalize())
	elif d.active.size() == 1 and row.id == "ink_drops":
		title = word("Great Ink Drop" if d.active[0].model_id == "great_ink_drop" else "Ink Drop")
	elif d.active.size() > 1:
		title += "  ×%d" % d.active.size()
	_label(title,top+Vector2(12,65),28,WHITE,306)
	var keys := "Tab   ·   %s      PgUp / PgDn   ·   %s / %s      Home   ·   %s      B   ·   %s" % [word("Bestiary"),word("Previous"),word("Next"),word("Retry"),word("Return")]
	_label(keys,Vector2(28,size.y-28),18,WHITE,size.x-56)
	if d.finished:
		var x := size.x * 0.5 - 230
		_ui.draw_rect(Rect2(x, size.y*0.35, 460,130),INK)
		_label(word("Clear" if d.victory else "Defeat"), Vector2(x,size.y*0.35+53),37,GOLD,460)
		_label("Enter   ·   "+word("Next" if d.victory else "Retry"),Vector2(x,size.y*0.35+98),21,WHITE,460)
	else:
		var note: String = d.status if d.status_until > d.clock else word(row.lesson)
		if is_instance_valid(d.held):
			note = word("Q  Squeeze     ·     E  Throw")
		_label(note, Vector2(0, size.y-82),22,GOLD if d.status_until > d.clock else WHITE,size.x)
		var right := size.x - 28
		var hints: Array = ["fire", "earth", "air", "water"] if d.mixed else row.hints
		var n: int = hints.size()
		_ui.draw_rect(Rect2(right-116*n,26,116*n,107),INK)
		for i in n:
			_icon(hints[i], Vector2(right-116*n+116*i+58,63))
		var left_hand: bool = d.yard.caster.wand_hand() == Stroke.Hand.LEFT
		_label("%s   %s      ·      %s   %s" % ["LMB" if left_hand else "RMB",word("Draw"),"RMB" if left_hand else "LMB",word("Ward")],Vector2(right-332,162),18,MINT,332)
		if d.warded() or d.ward_strength < Tuning.f("defense.ward_durability"):
			var bar := Rect2(size.x*0.5-75,size.y*0.5+56,150,5)
			_ui.draw_rect(bar, INK)
			bar.size.x *= d.ward_strength / Tuning.f("defense.ward_durability")
			_ui.draw_rect(bar, MINT)
	for i in range(_reward_marks.size()-1,-1,-1):
		var item: Dictionary = _reward_marks[i]
		var f := minf(1.0, (Time.get_ticks_msec() - int(item.t))/800.0)
		if f >= 1.0:
			_reward_marks.remove_at(i)
			continue
		var point: Vector2 = item.pos.lerp(top+Vector2(18,26),f*f)
		_ui.draw_circle(point,8 if item.boss else 4,GOLD)
		_ui.draw_arc(point,9+10*f,0,TAU,24,Color(GOLD,1.0-f),1.8)


func collect(at: Vector3, _id: String, boss: bool) -> void:
	_reward_marks.append({"t":Time.get_ticks_msec(),"pos":d.yard.magister.unproject_position(at),"boss":boss})
	_cue(at,880 if boss else 660,0.4)


func spark(at: Vector3, color: Color, size: float) -> void:
	var fx := CastFlash.spawn(d,at,color,0 if size<0.3 else (1 if size<0.7 else 2),Vector3.UP)
	fx.scale *= clampf(size / maxf(0.01,fx.radius),0.5,2.3)


# Locally synthesized attack and collection cues. No streamed files or global RNG.
func _cue(at: Vector3, hz: int, duration: float) -> void:
	if not _tones.has(hz):
		var rate := 22050
		var count := int(duration*rate)
		var samples := PackedByteArray()
		samples.resize(count*2)
		for i in count:
			var u := float(i)/count
			var a := TAU*hz*duration*(u+0.24*u*u)
			var envelope := minf(1.0,u*50) * pow(1.0-u,2.0)
			samples.encode_s16(i*2,int(9200.0*envelope*(sin(a)+0.21*sin(2.01*a))))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.data = samples
		_tones[hz] = stream
	var voice := AudioStreamPlayer3D.new()
	voice.stream = _tones[hz]
	voice.unit_size = 6
	voice.finished.connect(voice.queue_free)
	d.add_child(voice)
	voice.global_position = at
	voice.play()
