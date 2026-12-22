extends Control
## Lessons are drawn in the same ink as the live dial. Never read the
## bot's plan or a future cast. Only a visible ribbon, a charged orb,
## our own Ward and the result of a real collision can update the tip.
const Reader := preload("res://scripts/duel/bot/rector_eyes.gd")
const Flock := preload("res://scripts/duel/rector_summons.gd")
const Exam := preload("res://scripts/duel/bot/rector.gd")
const GOLD := Color("e7bd76")
const MINT := Color("93efd4")
const WARNING := Color("ff997f")

var duel: DuelMatch
var rector: Exam
var _reader: Reader
var _line: Label
var _heading: Label
var _answer := ""
var _saw := ""
var _call_seen := false
var _last := ""
var _until := -1.0
var _flash := -1.0
var _next := 0.0
var _k := 1.0
var _symbol := ""
var _shape := PackedVector2Array()
var _active := false
var _urgent := false


static func attach(m: DuelMatch) -> Control:
	if not m.rector or not m.bot is Exam:
		return null
	var hud := m.court.hud
	if hud.has_node("RectorView"):
		return hud.get_node("RectorView") as Control
	var view := new()
	view.name = "RectorView"
	view.duel = m
	view.rector = m.bot
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(view)
	return view


static func lesson(round_i: int, swapped: bool) -> String:
	if round_i==1:
		return Loc.t("Hold the %s mouse button to raise your Ward.") % (Loc.t("left") if swapped else Loc.t("right"))
	if round_i==2:
		return Loc.t("Hold your Ward and draw the counter glyph before the Bolt hits.")
	return Loc.t("Draw a Beasts Bolt to call moths, then a crane.")


static func moth_warning(court: Courtyard) -> bool:
	var flock := court.get_node_or_null("OpenCreatures")
	if flock!=null:
		for actor: Creature in flock.active:
			if actor.alive and actor.cid=="glyph_moth" and actor.memory.get("target_slot")==0 and actor.telegraph>0.0:
				return true
	return false


func _label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.add_theme_font_override("font",OrdanFonts.name_font(Loc.code()))
	label.add_theme_color_override("font_outline_color",OrdanHud.rim(0.94))
	label.add_theme_color_override("font_color",OrdanHud.ink())
	label.add_theme_constant_override("outline_size",4)
	add_child(label)
	return label


func _ready() -> void:
	_reader = Reader.new(0.0,GlyphShapes.all_symbols(),0.60)
	_heading = _label()
	_line = _label()
	get_viewport().size_changed.connect(_fit)
	_heading.minimum_size_changed.connect(_layout)
	_line.minimum_size_changed.connect(_layout)
	rector.counters.deflected.connect(_reflected)
	_fit()
	hide()


func _reflected(_slot: int, _school: String, _point: Vector3) -> void:
	_flash = duel.clock+0.92


func _fit() -> void:
	var screen := get_viewport_rect().size
	_k = clampf(minf(screen.x/1240.0,screen.y/825.0),0.74,2.1)
	position = Vector2(27,29)*_k
	size = Vector2(minf(screen.x*0.405,406.0*_k),196*_k)
	_heading.add_theme_font_size_override("font_size",roundi(17*_k))
	_line.add_theme_font_size_override("font_size",roundi(20*_k))
	_layout()


func _layout() -> void:
	if _line==null:
		return
	var offset := (84.0 if _symbol!="" else 0.0)*_k
	var width := maxf(110.0,size.x-offset)
	_heading.position = Vector2(offset,0)
	_heading.size = Vector2(width,0.0)
	_line.position = Vector2(offset,maxf(20*_k,_heading.size.y)+3*_k)
	_line.size = Vector2(width,0.0)
	queue_redraw()


func _read() -> void:
	var cam := duel.court.magister
	var glyph := ""
	var trace := rector.input.trace
	if is_instance_valid(trace) and trace.part_count()==1 and trace.is_visible_in_tree() \
			and duel.court.can_read_trace(duel.wizard(0),rector.wizard) and _reader.visible(cam,trace.global_position):
		glyph = _reader.read_path(trace.pts)
	elif rector.caster.charge!=null and _reader.visible(cam,rector.wizard.tip()):
		glyph = rector.caster.charge.seen().school
	if glyph!="":
		# Keep the sighting attached to this cast through its short fade.
		# The second call spends the last slot when the crane appears.
		_call_seen = false
		if glyph=="beasts" and duel.round_i==3:
			var flock := duel.court.get_node_or_null("OpenCreatures") as Flock
			_call_seen = flock!=null and flock.calls_left(1)
		_saw = glyph
		_answer = Grammar.school(glyph).get("counter","")
		_until = duel.clock+0.78


func _hint() -> Dictionary:
	if duel.round_i==3 and moth_warning(duel.court):
		return {"line":Loc.t("Release now. The moth will bite!"),"urgent":true}
	if duel.phase=="final_test":
		return {}
	if duel.clock<_flash:
		return {"line":Loc.t("Bolt reflected!"),"active":true}
	var prepared: Dictionary = rector.counters.charges[0]
	var pen := duel.court.caster
	var opening := duel.clock<5.2
	var visible_ink := duel.round_i>=2 and duel.clock<_until
	# A visible change of colour replaces the previous advice even on a
	# bluff. No reading of a paid spec, target, timing or bot intention.
	if visible_ink and _saw=="chaos":
		return {"line":Loc.t("Dash to dodge"),"urgent":true,"hazard":"chaos"}
	if visible_ink and _call_seen:
		return {"line":lesson(3,pen.swap_buttons),"school":"beasts"}
	var known := visible_ink and _answer!=""
	if not prepared.is_empty():
		if known and prepared.school!=_answer:
			return {"line":Loc.t("Counter glyph")+"   "+Loc.t(_answer.capitalize()),
				"urgent":true,"source":_saw,"school":_answer}
		return {"line":Loc.t("Counter ready"),"active":true,"school":prepared.school}
	if known:
		return {"line":lesson(2,pen.swap_buttons),"source":_saw,"school":_answer}
	if not opening:
		return {}
	if duel.round_i==2:
		# Round two has no fixed opener. Only _read can suggest a counter.
		return {"line":lesson(2,pen.swap_buttons)}
	if duel.round_i==3:
		return {"line":lesson(3,pen.swap_buttons),"school":"beasts"}
	return {"line":lesson(1,pen.swap_buttons)}


func _process(dt: float) -> void:
	if not is_instance_valid(duel) or duel._building or not is_instance_valid(rector) \
			or duel.phase not in ["bow","fight","final_test"]:
		hide()
		return
	if duel.phase=="fight" and duel.round_i>=2 and duel.clock>=_next:
		_next = duel.clock+0.06
		_read()
	var info := _hint()
	modulate.a = move_toward(modulate.a,0.0 if info.is_empty() else 1.0,dt*8.0)
	if info.is_empty():
		visible = modulate.a>0.01 and _last!=""
		return
	show()
	_active = info.get("active",false)
	_urgent = info.get("urgent",false)
	var source := str(info.get("source",""))
	var school := str(info.get("school",""))
	var title := Loc.t("Academy Rector")
	if info.has("hazard"):
		title = Loc.t(str(info.hazard).capitalize())
	elif source!="":
		title = Loc.t(source.capitalize())+"   ›   "+Loc.t(school.capitalize())
	elif school=="beasts":
		title = Loc.t("Beasts")+"   /   "+Loc.t("Bolt")
	var id := title+" "+str(info.line)+" "+school
	if id!=_last:
		_last = id
		_symbol = str(Grammar.school(school).get("symbol",""))
		_heading.text = title
		_heading.add_theme_color_override("font_color",WARNING if _urgent else MINT if _active else GOLD)
		_line.text = info.line
		_shape = _curve(_symbol)
		_layout()
	if not _shape.is_empty():
		queue_redraw()


static func _curve(symbol: String) -> PackedVector2Array:
	if symbol=="":
		return PackedVector2Array()
	var path := GlyphShapes.build(symbol)
	if path.is_empty():
		return path
	var box := Rect2(path[0],Vector2.ZERO)
	for p in path:
		box = box.expand(p)
	for i in path.size():
		path[i] = (path[i]-box.get_center())/maxf(0.01,maxf(box.size.x,box.size.y))
	return path


func _draw() -> void:
	if _shape.size()<2:
		return
	var points := PackedVector2Array()
	var center := Vector2(36,45)*_k
	for p in _shape:
		points.append(center+p*57.0*_k)
	var ink := OrdanHud.ink()
	var rim := OrdanHud.rim(0.96)
	draw_polyline(points,rim,8*_k,true)
	draw_polyline(points,Color(ink,0.48),3*_k,true)
	var f := 1.0 if _active else minf(1.0,fposmod(rector.clock,1.6)/1.22)
	var count := clampi(roundi(f*points.size()),2,points.size())
	draw_polyline(points.slice(0,count),MINT if _active else WARNING if _urgent else ink,4*_k,true)
	draw_circle(points[0],4.6*_k,GOLD,true,-1.0,true)
	draw_circle(points[count-1],3.5*_k,ink,true,-1.0,true)
	if _active and not rector.counters.charges[0].is_empty():
		var left := clampf((float(rector.counters.charges[0].until)-rector.counters.clock)/Tuning.f("defense.counter_window_s"),0,1)
		draw_arc(center,38*_k,-PI/2,-PI/2+left*TAU,40,MINT,2.4*_k,true)
