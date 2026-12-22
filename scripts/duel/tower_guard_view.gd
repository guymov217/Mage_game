extends Control
## The lesson shows the response rather than another firing gesture.
## The pale arc counts down. Gold prompts release. Mint is the real Ward window.
const Hints := preload("res://scripts/duel/rector_view.gd")
const GOLD := Color("ffc765")
const MINT := Color("83ffe3")
var guard: Node
var duel: DuelMatch
var shape := PackedVector2Array()
var scale_ui := 1.0
var caption: Label
var heading: Label
var tint := Color.WHITE
var fraction := 0.0
var armed := false


func prepare(counter: Node, m: DuelMatch) -> void:
	guard = counter
	duel = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape = Hints._curve(Grammar.school(counter.answer).symbol)
	tint = Caster.school_color(counter.answer).lerp(Color.WHITE,0.5)
	heading = _label(GOLD)
	caption = _label(Color("fff4d8"))
	heading.text = Loc.t(counter.lesson.subject.capitalize())+"   ›   "+Loc.t(counter.answer.capitalize())


func _label(color: Color) -> Label:
	var note := Label.new()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_override("font",HubFonts.face(true))
	note.add_theme_color_override("font_color",color)
	note.add_theme_constant_override("outline_size",2)
	add_child(note)
	return note


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var vp := get_viewport_rect().size
	scale_ui = clampf(minf(vp.x/1280.0,vp.y/720.0),0.7,1.8)
	position = Vector2(20,24)*scale_ui
	size = Vector2(minf(396*scale_ui,vp.x*0.42),132*scale_ui)
	for n: Label in [heading,caption]:
		n.position.x = 112*scale_ui
		n.size = Vector2(size.x - 122*scale_ui,0.0)
		n.add_theme_font_size_override("font_size",roundi((18 if n==heading else 17)*scale_ui))
	heading.position.y = 12*scale_ui


func _process(_dt: float) -> void:
	if not is_instance_valid(guard) or not is_instance_valid(duel) or duel.phase not in ["bow","fight"] \
			or duel.court != guard.court or (guard.last_hit>=0 and duel.clock>=guard.last_hit+1.65) \
			or (guard.lesson.finished and guard.last_hit<0):
		queue_free()
		return
	var ci: CasterInput = duel.inputs[0]
	var charge: Dictionary = guard.charges[0]
	var left: float = guard.fire_at - duel.clock
	var done: bool = guard.last_hit >= 0
	armed = not charge.is_empty() and charge.school==guard.answer
	var hint := Hints.lesson(1,ci.swap_buttons)
	if done:
		hint = Loc.t("Bolt reflected!")
	elif armed:
		hint = Loc.t("Counter ready")
	elif ci.state()=="ward":
		hint = Loc.t("Draw with %s. Release on gold. Keep your Ward up.") % (Loc.t("right") if ci.swap_buttons else Loc.t("left"))
	if caption.text != hint:
		caption.text = hint
	caption.position.y = heading.position.y + heading.size.y + 4*scale_ui
	size.y = maxf(132*scale_ui,caption.position.y + caption.size.y + 16*scale_ui)
	fraction = clampf(left/guard.TELL,0.0,1.0)
	if armed:
		fraction = clampf((charge.until-guard.clock)/Tuning.f("defense.counter_window_s"),0.0,1.0)
	if done:
		armed = true
		fraction = 1.0
	queue_redraw()


func _draw() -> void:
	if shape.size()<2 or not is_instance_valid(guard):
		return
	var k := scale_ui
	var center := Vector2(56*k,size.y*0.5)
	var cue: bool = not armed and guard.fire_at>0.0 and absf(duel.clock-guard.fire_at-0.12)<=0.20
	var color := MINT if armed else (GOLD if cue else tint)
	var panel := Rect2(Vector2.ZERO,size)
	draw_rect(panel,Color("0e1425ed"))
	draw_rect(panel,Color(color,0.8),false,1.5*k)
	draw_arc(center,43*k,0.0,TAU,48,Color(GOLD,0.25),3*k,true)
	if fraction>0.0:
		draw_arc(center,43*k,-PI/2,-PI/2+TAU*fraction,52,color,4*k,true)
	var mark := center + Vector2.UP * 43*k
	var reach := Vector2.ONE * (7.0 if cue else 3.5) * k
	if cue:
		draw_circle(mark,14*k,Color(GOLD,0.28))
	draw_rect(Rect2(mark-reach,reach*2),color)
	var pts := Transform2D(0.0,Vector2.ONE*55*k,0.0,center)*shape
	var progress := minf(1.0,fposmod(guard.clock,1.8)/1.22)
	if armed or (guard.fire_at>0 and duel.clock<=guard.fire_at+0.5):
		progress = 1.0 if armed else clampf((duel.clock-guard.fire_at+1.0),0.0,1.0)
	var count := clampi(ceili(progress*pts.size()),2,pts.size())
	draw_polyline(pts,Color(tint,0.38),3*k,true)
	draw_polyline(pts.slice(0,count),MINT if armed else tint,3.5*k,true)
	draw_circle(pts[0],4.4*k,color)
	draw_circle(pts[count-1],3.5*k,Color.WHITE)
