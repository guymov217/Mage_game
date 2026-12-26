extends CanvasLayer
## Trial-only cues. Glyph examples come straight from the recognizer bank.
const GOLD := Color("eace94")
const INK := Color("10182dee")
const WHITE := Color("ffefd3")
const MINT := Color("90dccc")
const PANEL := Vector2(460, 130)
const Weather := preload("res://scripts/creatures/storm_boss.gd")
var d
var _ui: Control
var _font: Font
var _text := {}
var _glyphs := {}
const AtlasCoach := preload("res://scripts/creatures/atlas_coach.gd")
const ChapterDuel := preload("res://scripts/ordan/hub/chapter_duel.gd")
var _snake_coach: AtlasCoach
var _lesson := {}
var _beat := 0.0
var _mantle_stroke: Stroke
var _mantle_stop := Vector2.ZERO
var _mantle_size := 0.0
var _mantle_time := 0.0
var _hand_message_until := -1.0
var _reward_marks: Array[Dictionary] = []
var _school_colors := {}
var _tones := {}
var _ward: MeshInstance3D
var _ink_cfg := {}
var _ink_left := 0.0
var _next_drip := 0.0
var _bead: BoxMesh
var _flash_cfg := {}
var _view_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/trial_view.json"))
var _end_age := -1.0  # game seconds since the room ended (frame time, so a slowed or recorded run waits as long)
var _flash_mesh: SphereMesh
var _spark_mesh: BoxMesh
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


func _physics_process(_dt: float) -> void:
	# The course adds its metadata after this view has entered the tree.
	# The coach traces cover in the physics tick, never during canvas draw.
	if _snake_coach != null:
		_snake_coach.update()
	if d.has_meta("course_step") and not d.finished:
		_watch_paper_hit()


# A Foldling interrupt changes the sampled line while leaving the cursor
# under player control. Keep a short explanation after the actual shake,
# without suggesting a fizzle on a clean stroke or an unrelated injury.
func _watch_paper_hit() -> void:
	if d.drawing() and d.yard.caster.trial_tremor > 0.0 and d.has_effect("tremor"):
		for actor: Creature in d.active:
			if actor.alive and actor.cid == "foldling_crane":
				_hand_message_until = d.clock + 1.2
				return


func _hand_message(danger: bool) -> bool:
	return not danger and not d.finished and d.clock < _hand_message_until \
			and not d.has_effect("silence") and not is_instance_valid(d.held) \
			and not d.yard.caster.charged() and not d.warded()


func _process(dt: float) -> void:
	_ui.queue_redraw()
	if d.has_meta("course_step") and not d.finished:
		if _snake_coach == null and d.get_meta("story_beat", -1) == AtlasCoach.STORY_BEAT:
			_snake_coach = AtlasCoach.attach(d) as AtlasCoach
		_beat += dt
		# A bite starts during a stroke. Do not suppress its release cue
		# just because the pen is still held or its orb is charged.
		var moving_gate: bool = d.activity=="koi_whale" and d.active.is_empty()
		moving_gate = moving_gate or (_boss() and _boss().memory.has("pod"))
		moving_gate = moving_gate or _root_lesson()!=null or _story_bell()!=null
		# The eye can open or close while a Bolt is already on the wand.
		if _snake_coach != null or _mother() or _double() or _lecturer() or _storm() or moving_gate or (_atlas() and _atlas().memory.has("fold")) or (not d.drawing() and not d.yard.caster.charged()):
			var plan := _guide()
			if plan != _lesson:
				_beat = 0.0
				_lesson = plan
	if d.finished:
		_end_age = maxf(_end_age, 0.0) + dt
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


# Advice follows the live form rather than the encounter name. A close Burst
# is useful only inside the cone's reach. The box resists an Earth chunk.
static func lesson(model: String, close: bool, mixed: bool, wet := false) -> Dictionary:
	var school := "fire"
	var bolt := not close
	var goal := ""
	match model:
		"great_ink_drop":
			goal = Loc.t("Split the big drop with an Earth Bolt.")
			school = "earth"
			bolt = true
		"ink_drop":
			goal = Loc.t("Dry the ink first. The paper reads your strokes.") if mixed else Loc.t("Dry nearby drops before they merge.")
		"foldling_crane":
			goal = Loc.t("Lead the crane. Aim for a wing.")
			bolt = true
		"foldling_frog":
			goal = Loc.t("Catch the frog with a close Burst.")
			bolt = false
		"foldling_box":
			goal = Loc.t("Bait the box. Blow it open with air.")
			school = "air"
		"foldling_sheet":
			goal = Loc.t("Burn the open sheet before it folds.")
		_:
			return {}
	# Wet paper cannot ignite. Keep the existing encounter lesson until dry.
	return {} if wet and school == "fire" else {"goal":goal, "school":school, "bolt":bolt}


static func controls(plan: Dictionary, swapped: bool, charge_mode: bool, charged: bool, ward: bool) -> String:
	var hand := Loc.t("right") if swapped else Loc.t("left")
	if plan.get("release",false):
		return ""
	if ward:
		return Loc.t("Lower your Ward to cast.")
	if charged and plan.get("imbue",false):
		return Loc.t("Click to fire. Try again with a smaller hook after M.")
	if charged and plan.get("beam",false):
		return Loc.t("Aim at the lens and hold the %s mouse button.") % hand
	if charged:
		return Loc.t("Aim now. Click the %s mouse button to fire.") % hand
	if plan.is_empty() or plan.get("discharge",false):
		return ""
	if charge_mode and single_shock(plan):
		if plan.get("beam",false):
			return Loc.t("Draw Z. Pause briefly, then flick up and right. Hold still until the ring fills, then release.")
		return Loc.t("Draw Z. Pause briefly at the bottom right. Flick up and right and release immediately.")
	if plan.get("beam",false):
		return Loc.t("Draw, then flick up and left. Hold still at the tip until the ring fills, then release.")
	if plan.get("combo",false):
		if plan.has("payload") and (plan.school != "fire" or plan.payload != "water"):
			return Loc.t("Draw %s. Hold until the ring fills. Draw %s, flick up and left, then release.") % [Loc.t(String(plan.school).capitalize()),Loc.t(String(plan.payload).capitalize())]
		return Loc.t("Draw Fire. Pause until the ring fills. Keep holding and draw Water, flick up and left, then release.")
	if plan.get("imbue",false):
		return Loc.t("Draw M and pause briefly. Still holding, go halfway up, curl right and pull below M. Release.")
	if plan.get("raise",false):
		return Loc.t("Draw a square, flick straight up and release. Aim at the gold seal.")
	if plan.get("rune",false):
		return Loc.t("Draw Fire, flick straight down and release. Aim at the gold seal.")
	if plan.get("wall",false):
		return Loc.t("Draw a square. Finish with a long horizontal line. Release, aim and click to place the Wall.")
	if plan.get("nova",false):
		return Loc.t("Hold the %s mouse button. Draw an M, circle it once and release.") % hand
	if not plan.bolt:
		if plan.school == "air":
			return Loc.t("Trace a spiral. Release at the end for an Air Burst.")
		return Loc.t("Hold the %s mouse button. Draw an M from the lower left and release for a close Burst.") % hand
	if plan.school == "blades" and charge_mode:
		return Loc.t("Curve up-left. Go halfway back to the dot. Flick up-right and release.")
	if charge_mode:
		return Loc.t("Hold the %s mouse button. Draw, flick up and left, then release. Aim and click.") % hand
	return Loc.t("Aim first. Hold the %s mouse button, draw, flick up and left, then release.") % hand


func _choose_lesson() -> Dictionary:
	var nearest: Creature
	var best := INF
	var ink := false
	var drops := 0
	for a: Creature in d.active:
		if not a.alive or a.memory.state == "dried":
			continue
		var drop := a.cid == "ink_drops"
		if drop:
			drops += 1
		if ink and not drop:
			continue
		var gap := a.pos().distance_to(d.hand()) - float(a.cfg.radius)
		if gap < best or (drop and not ink):
			nearest = a
			best = gap
			ink = drop
	if nearest == null:
		return {}
	var wet := nearest.age < float(nearest.memory.get("wet", 0.0))
	if d.challenge and not wet and d.Chapter.banking(nearest) and not nearest.moves.busy():
		var tip := Loc.t("The drops split. Step closer or aim a Fire Bolt.") if ink else Loc.t("The crane turns wide. Aim a Fire Bolt at its wing.")
		return {"school":"fire","bolt":true,"goal":tip}
	# A drop can sit below the steepest camera ray. Prefer a centred wave
	# while it is at the player's feet and keep the old lesson farther out.
	var gap_xz: float = (nearest.pos()-d.player()).slide(Vector3.UP).length()
	# Teach the centred wave before the swarm merges. Allow a player to
	# begin drawing the M on approach, not only once the camera loses it.
	if d.get_meta("story_beat",-1)==1 and drops>1 and not wet and gap_xz>=2.18:
		return {"school":"fire", "bolt":false, "nova":true,
				"goal":Loc.t("Fire Nova hits nearby drops. Release when they get close.")}
	if nearest.cid=="ink_drops" and gap_xz<2.18 and not wet:
		return {"school":"fire", "bolt":false, "nova":true, "goal":Loc.t("Dry the ink at your feet with a Fire Nova.")}
	return lesson(nearest.model_id, best <= Tuning.f("spell.radius_m.burst"), d.mixed, wet)


const NOVA_TURN := 1.50
const NOVA_RELEASE := 2.27


static func nova_nib(line: PackedVector2Array, ring: PackedVector2Array, at: float) -> Vector2:
	var path := line if at < NOVA_TURN else ring
	var phase := at/1.40 if at < NOVA_TURN else (at-NOVA_TURN)/(NOVA_RELEASE-NOVA_TURN)
	var f := clampf(phase,0.0,1.0)*(path.size()-1)
	return path[floori(f)].lerp(path[ceili(f)],f-floorf(f))


static func nova_ring(start: Vector2) -> PackedVector2Array:
	var ring := PackedVector2Array([start])
	for i in range(1,49):
		var u := i/48.0
		var radius := lerpf(start.length(),33.0,minf(1.0,5*u))
		ring.append(Vector2.from_angle(start.angle()+u*TAU*1.045)*radius)
	return ring


## Same pen in the illustrated lesson and real CasterInput regression.
## A short rise, a small clockwise bend, then a long straight return.
const M_END := 1.40
const M_PAUSE := 0.20
const M_LIFT := M_END + M_PAUSE
const M_RELEASE := M_LIFT + 0.45


static func mantle_nib(line: PackedVector2Array, at: float) -> Vector2:
	if at <= M_END:
		var f := clampf(at / M_END,0.0,1.0)*(line.size()-1)
		return line[floori(f)].lerp(line[ceili(f)],f-floorf(f))
	if at <= M_LIFT:
		return line[-1]
	return _hook_point(line[-1],_mantle_box(line).size.length(),at-M_LIFT)


static func _mantle_box(line: PackedVector2Array) -> Rect2:
	var box := Rect2(line[0],Vector2.ZERO)
	for point in line:
		box = box.expand(point)
	return box


static func _hook_point(stop: Vector2, diag: float, elapsed: float) -> Vector2:
	var peak := stop+Vector2.UP*0.30*diag
	if elapsed < 0.15:
		return stop.lerp(peak,clampf(elapsed/0.15,0.0,1.0))
	if elapsed < 0.25:
		var angle := PI*(elapsed-0.15)/0.10
		return peak+Vector2(1.0-cos(angle),-sin(angle))*0.06*diag
	return peak+Vector2.RIGHT*0.12*diag+Vector2(-0.12,0.55)*diag*clampf((elapsed-0.25)/0.20,0.0,1.0)


## The orange stroke, the magnified detail and the player's guide all
## use the exact same hook. The return must pass below the base of M.
func _hook_guide(stop: Vector2, diag: float, elapsed: float, live := false) -> void:
	var hook := PackedVector2Array()
	for i in 28:
		hook.append(_hook_point(stop,diag,0.45*i/27.0))
	var tip := hook[-1]
	var alpha := 0.65 if live else 0.50
	_ui.draw_polyline(hook,Color(INK,0.78),5.0,true)
	_ui.draw_polyline(hook.slice(0,16),Color(MINT,alpha),2.6,true)
	_ui.draw_polyline(hook.slice(15),Color(GOLD,alpha),2.6,true)
	if not live and elapsed>0.0:
		var n := mini(28,1+floori(elapsed*60.0))
		if n>=2:
			_ui.draw_polyline(hook.slice(0,mini(16,n)),MINT,3.5,true)
		if n>16:
			_ui.draw_polyline(hook.slice(15,n),GOLD,3.5,true)
	var back := tip.direction_to(hook[-2])*7.0
	var edge := back.orthogonal()*0.66
	_ui.draw_polyline([tip+back+edge,tip,tip+back-edge],GOLD,2.4,true)
	if elapsed>=-M_PAUSE and elapsed<=0.05:
		_hold_ring(stop,1.0+elapsed/M_PAUSE)


func _mantle_card(right: float) -> void:
	var top := Vector2(right-256,26)
	_ui.draw_rect(Rect2(top,Vector2(256,107)),INK)
	_ui.draw_rect(Rect2(top+Vector2(0,105),Vector2(256,2)),GOLD)
	var phase := fposmod(_beat,2.85)
	if not _glyphs.has("fire"):
		_glyphs.fire = icon_line(GlyphShapes.build("M"))
		_school_colors.fire = Wizard.school_color("fire").lightened(0.27)
	var line := PackedVector2Array()
	for pos: Vector2 in _glyphs.fire:
		line.append(top+Vector2(43,39)+pos*1.45)
	var stop := line[-1]
	var tint: Color = _school_colors.fire
	var step := floori(minf(1.0,phase/M_END)*(line.size()-1))
	_ui.draw_polyline(line,Color(tint,0.49),3.0,true)
	if step>0:
		_ui.draw_polyline(line.slice(0,step+1),tint,3.6,true)
	_ui.draw_circle(line[0],3.6,GOLD)
	_hook_guide(stop,_mantle_box(line).size.length(),phase-M_LIFT)
	_ui.draw_circle(mantle_nib(line,phase),4.0,WHITE)
	# Keep the release arrow clear of the spell name. Enlarge the
	# turn beside the pause bars so its proportions are easy to copy.
	_ui.draw_line(top+Vector2(100,10),top+Vector2(100,95),Color(GOLD,0.43),1.0)
	_label(Loc.t("Fire")+" · "+Loc.t("Imbue"),top+Vector2(106,25),18,GOLD,144)
	var pause := top+Vector2(142,58)
	var waiting := phase>=M_END and phase<M_LIFT
	_ui.draw_arc(pause,16,0,TAU,32,Color(WHITE,0.27),2.5,true)
	if phase>M_END:
		var fill := clampf((phase-M_END)/M_PAUSE,0.0,1.0)
		_ui.draw_arc(pause,16,-PI/2,-PI/2+TAU*fill,32,GOLD if waiting else MINT,2.5,true)
	if phase>=M_LIFT:
		_ui.draw_polyline([pause+Vector2(-8,0),pause+Vector2(-3,5),pause+Vector2(8,-6)],MINT,3,true)
	else:
		for dx: float in [-4.0,4.0]:
			_ui.draw_line(pause+Vector2(dx,-7),pause+Vector2(dx,7),WHITE if waiting else MINT,3.0)
	var detail := top+Vector2(207,70)
	_hook_guide(detail,109.0,phase-M_LIFT)
	_ui.draw_circle(_hook_point(detail,109.0,phase-M_LIFT),3.8,WHITE)


## A visual aid only. It never edits or resubmits the player's stroke.
## Two peaks and a lower-right stop prevent a prompt at the valley.
static func mantle_span(points: PackedVector2Array) -> float:
	if points.size()<5:
		return 0.0
	var box := _mantle_box(points)
	if box.size.x<12.0 or box.size.y<12.0:
		return 0.0
	var tip := (points[-1]-box.position)/box.size
	if tip.x<0.82 or tip.y<0.81:
		return 0.0
	var phase := 0
	for p in points:
		var y := (p.y-box.position.y)/box.size.y
		if phase==1 and y>0.46:
			phase = 2
		elif phase!=1 and y<0.30:
			phase += 1
			if phase==3:
				return box.size.length()
	return 0.0


func _live_mantle(ci: CasterInput) -> void:
	if not ci.drawing or ci.stroke==null:
		_mantle_stroke = null
		return
	if _mantle_stroke!=ci.stroke:
		if ci.stroke_time()-ci.stroke.times[-1]<0.045:
			return
		var span := mantle_span(ci.stroke.points)
		if span<=0.0:
			return
		_mantle_stroke = ci.stroke
		_mantle_stop = ci.pen
		_mantle_time = ci.stroke.times[-1]
		_mantle_size = span
	_hook_guide(_mantle_stop,_mantle_size,ci.stroke_time()-_mantle_time-M_PAUSE,true)


func _trace(line: PackedVector2Array, tint: Color, bolt: bool, second := false) -> void:
	# The white nib draws in screen space. The gold tail is part of the
	# same stroke and demonstrates the form ending.
	var phase := fposmod(_beat, 2.4)
	var chain: bool = _lesson.get("combo",false)
	if chain:
		phase = fposmod(_beat,4.2)-(1.9 if second else 0.0)
	var end := int(clampf(phase / 1.4, 0.0, 1.0) * (line.size() - 1))
	_ui.draw_polyline(line, Color(tint, 0.38), 3.0, true)
	if end > 0:
		_ui.draw_polyline(line.slice(0, end + 1), tint, 3.5, true)
	var nib := line[end]
	if _lesson.get("nova",false):
		var loop := nova_ring(line[-1])
		var k := int(clampf((phase-NOVA_TURN)/(NOVA_RELEASE-NOVA_TURN),0.0,1.0)*(loop.size()-1))
		_ui.draw_polyline(loop,Color(GOLD,0.42),2.0,true)
		if k>0:
			_ui.draw_polyline(loop.slice(0,k+1),GOLD,2.7,true)
		nib=nova_nib(line,loop,phase)
		var arrow := loop[15]
		var along := loop[14].direction_to(loop[16])
		var edge := arrow-along*6.0
		_ui.draw_polyline([edge+along.orthogonal()*4.0,arrow,edge-along.orthogonal()*4.0],GOLD,2.4,true)
	elif _lesson.get("wall",false):
		var finish := line[-1]+Vector2(32,0)
		_ui.draw_line(line[-1],finish,GOLD,2.5,true)
		if phase>1.4:
			nib = line[-1].lerp(finish,minf(1.0,(phase-1.4)/0.23))
	elif _lesson.get("rune",false) or _lesson.get("raise",false):
		var sign_y := -1.0 if _lesson.get("raise",false) else 1.0
		var tip := line[-1]+Vector2(0,16*sign_y)
		_ui.draw_line(line[-1],tip,GOLD,2.4,true)
		_ui.draw_polyline([tip+Vector2(-5,-6*sign_y),tip,tip+Vector2(5,-6*sign_y)],GOLD,2.0,true)
		if phase>1.4:
			nib = line[-1].lerp(tip,minf(1.0,(phase-1.4)/0.16))
	elif bolt:
		var tip := line[-1] + Vector2(-20, -20)
		_ui.draw_line(line[-1], tip, Color(GOLD, 0.7), 2.0, true)
		_ui.draw_polyline([tip+Vector2(0,8),tip,tip+Vector2(8,0)], GOLD, 2.0, true)
		if phase > 1.4:
			nib = line[-1].lerp(tip, minf(1.0, (phase - 1.4) / 0.16))
			_ui.draw_line(line[-1], nib, GOLD, 3.0, true)
	if phase<0.0:
		return
	if chain and not second and phase>1.4:
		_hold_ring(nib,(phase-1.4)/0.5)
	if _lesson.get("beam",false) and phase>1.55:
		_hold_ring(nib,(phase-1.55)/0.5)
	_ui.draw_circle(nib, 4.0, WHITE)


# Flicking back across the Z can close an hourglass. Keep the tail
# outside the glyph and the stop shorter than a dot or a second glyph.
const SHOCK_STOP := 1.40
const SHOCK_FLICK := 1.50
const SHOCK_TIP := 1.64
const SHOCK_HOLD := 0.50


static func single_shock(plan: Dictionary) -> bool:
	return plan.get("school","") == "lightning" and not plan.get("combo",false) \
			and (plan.get("bolt",false) or plan.get("beam",false))


static func shock_nib(line: PackedVector2Array, at: float) -> Vector2:
	if at >= SHOCK_STOP:
		var tail := Vector2(20, -20)
		return line[-1] + tail * clampf((at - SHOCK_FLICK) / (SHOCK_TIP - SHOCK_FLICK), 0.0, 1.0)
	var u := clampf(at / SHOCK_STOP, 0.0, 1.0) * (line.size() - 1)
	return line[floori(u)].lerp(line[ceili(u)], u - floorf(u))


func _shock_demo(line: PackedVector2Array, tint: Color) -> void:
	var phase := fposmod(_beat, 2.55)
	var nib := shock_nib(line, phase)
	var stop := line[-1]
	var tip := shock_nib(line, SHOCK_TIP)
	var step := floori(minf(1.0, phase / SHOCK_STOP) * (line.size() - 1))
	_ui.draw_polyline(line, Color(tint, 0.4), 3.0, true)
	if step > 0:
		_ui.draw_polyline(line.slice(0, step+1), tint, 3.5, true)
	_ui.draw_line(stop, tip, Color(GOLD, 0.55), 2.0, true)
	_ui.draw_polyline([tip+Vector2(-8,0),tip,tip+Vector2(0,8)], GOLD, 2.4, true)
	# Two short bars identify the stop. Only a Beam gets the separate
	# hold ring, at the arrow tip, after the fast movement.
	var waiting := phase >= SHOCK_STOP and phase < SHOCK_FLICK
	var pause_ink := WHITE if waiting else MINT
	_ui.draw_arc(stop, 6.5 if waiting else 5.0, 0.0, TAU, 20, pause_ink, 1.6, true)
	for x: float in [-2.0, 2.0]:
		_ui.draw_line(stop+Vector2(x,9), stop+Vector2(x,15), pause_ink, 2.0, true)
	if phase > SHOCK_FLICK:
		_ui.draw_line(stop, nib, GOLD, 3.0, true)
	if _lesson.get("beam",false) and phase >= SHOCK_TIP:
		_hold_ring(tip, (phase-SHOCK_TIP)/SHOCK_HOLD)
	_ui.draw_circle(nib, 4.0, WHITE)


# The canonical blade ends halfway back along the cut. A flick up-left
# would obscure the short return line. Use the other Bolt diagonal and
# share this exact timed path with the real hand-input regression.
const BLADE_TURN := 1.0
const BLADE_FLICK := 1.4
const BLADE_RELEASE := 1.56


static func blade_corner(line: PackedVector2Array) -> int:
	var corner := 0
	for i in line.size():
		if line[i].y < line[corner].y:
			corner = i
	return corner


static func blade_nib(line: PackedVector2Array, corner: int, seconds: float) -> Vector2:
	if seconds >= BLADE_FLICK:
		var span := line[0].y - line[corner].y
		var tail := Vector2(0.64, -0.64) * span
		return line[-1] + tail * clampf((seconds - BLADE_FLICK) / (BLADE_RELEASE - BLADE_FLICK), 0.0, 1.0)
	var u := clampf(seconds / BLADE_TURN, 0.0, 1.0) * corner
	if seconds > BLADE_TURN:
		u = lerpf(float(corner), float(line.size() - 1), (seconds - BLADE_TURN) / (BLADE_FLICK - BLADE_TURN))
	return line[floori(u)].lerp(line[ceili(u)], u - floorf(u))


func _blade_demo(line: PackedVector2Array, tint: Color) -> void:
	var corner := blade_corner(line)
	var phase := fposmod(_beat, 2.45)
	var nib := blade_nib(line, corner, phase)
	var tip := blade_nib(line, corner, BLADE_RELEASE)
	var curve := line.slice(0, corner + 1)
	_ui.draw_polyline(curve, Color(tint,0.40), 3.0, true)
	var step := floori(minf(phase / BLADE_TURN, 1.0) * corner)
	if step > 0:
		_ui.draw_polyline(curve.slice(0,step+1), tint, 3.4, true)
	# A filled arrow marks the return. The gold open arrow is the separate
	# final movement, with the same start dot and white nib as other icons.
	var back := line[corner].direction_to(line[-1])
	var side := back.orthogonal() * 3.5
	var end := line[-1]
	var shaft := end - back * 7
	var ink := MINT if phase >= BLADE_TURN else Color(MINT,0.45)
	_ui.draw_line(line[corner], shaft, INK, 5.5, true)
	_ui.draw_line(line[corner], shaft, ink, 2.5, true)
	_ui.draw_colored_polygon([shaft-side, end, shaft+side], ink)
	_ui.draw_line(end, tip, INK, 5.0, true)
	_ui.draw_line(end, tip, Color(GOLD,0.6), 2.0, true)
	if phase >= BLADE_FLICK:
		_ui.draw_line(end, nib, GOLD, 3.0, true)
	_ui.draw_polyline([tip+Vector2(-8,0), tip, tip+Vector2(0,8)], GOLD, 2.5, true)
	_ui.draw_circle(nib, 4.0, WHITE)


func _hold_ring(pos: Vector2, fraction: float) -> void:
	_ui.draw_arc(pos,10.0,0,TAU,24,Color(WHITE,0.27),2.5,true)
	_ui.draw_arc(pos,10.0,-PI/2,-PI/2+TAU*clampf(fraction,0,1),24,MINT if fraction>=1.0 else GOLD,2.5,true)


static func icon_line(path: PackedVector2Array) -> PackedVector2Array:
	var bounds := Rect2(path[0], Vector2.ZERO)
	for point in path:
		bounds = bounds.expand(point)
	var factor := 42.0 / maxf(bounds.size.x, maxf(0.001, bounds.size.y))
	var points := PackedVector2Array()
	for point in path:
		points.append((point - bounds.get_center()) * factor)
	return points


func _icon(school: String, origin: Vector2) -> void:
	if not _glyphs.has(school):
		var path := GlyphShapes.build(d.glyph(school)) if d.has_meta("course_step") else GlyphBank.canonical_path(d.glyph(school))
		if path.is_empty():
			return
		_glyphs[school] = icon_line(path)
		_school_colors[school] = Wizard.school_color(school).lightened(0.27)
	var line: PackedVector2Array = _glyphs[school]
	_ui.draw_set_transform(origin)
	var chain: bool = _lesson.get("combo",false)
	var second: bool = chain and school==_lesson.get("payload","water")
	var active: bool = _lesson.get("school","") == school or second
	if active:
		if _lesson.get("nova",false):
			_ui.draw_set_transform(origin,0.0,Vector2.ONE*0.82)
		if school == "blades" and not chain and _lesson.get("bolt",false) and d.caster.draw_then_aim:
			_blade_demo(line, _school_colors[school])
		elif single_shock(_lesson) and d.caster.draw_then_aim:
			_shock_demo(line, _school_colors[school])
		else:
			_trace(line, _school_colors[school], second or _lesson.get("beam",false) or (_lesson.bolt and not chain), second)
	else:
		_ui.draw_polyline(line, _school_colors[school], 3.0, true)
	_ui.draw_circle(line[0], 3.5, GOLD)
	_ui.draw_set_transform(Vector2.ZERO)
	var name_text := Loc.t(school.capitalize()) if _snake_coach != null or d.yard.name in ["MirrorHall","LectureHall"] else word(school.capitalize())
	if active:
		if chain:
			name_text = ("2   " if second else "1   ")+name_text
		if second or not chain:
			var form := Loc.t("Bolt") if _lesson.bolt else Loc.t("Burst")
			if _lesson.get("nova",false):
				form = Loc.t("Nova")
			if _lesson.get("rune",false):
				form = Loc.t("Rune")
			if _lesson.get("raise",false):
				form = Loc.t("Raise")
			if _lesson.get("wall",false):
				form = Loc.t("Wall")
			if _lesson.get("beam",false):
				form = Loc.t("Beam")
			name_text += " · " + form
	_label(name_text,origin + Vector2(-55,49),17,GOLD if active else WHITE,110)


# Reserve the corners for the wand meters. The backing follows the
# translated strings and disappears between lessons, including the reveal.
func _instruction(size: Vector2, goal: String, action: String, hot: bool) -> void:
	if goal.is_empty() and action.is_empty():
		return
	var goal_width := _font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	var action_width := _font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var width := minf(size.x - 60.0, maxf(370.0, maxf(goal_width, action_width) + 68.0))
	var both := not goal.is_empty() and not action.is_empty()
	var height := 82.0 if both else 51.0
	var pos := Vector2(roundf((size.x - width) * 0.5), size.y - height - 49.0)
	var panel := Rect2(pos, Vector2(width, height))
	_ui.draw_rect(panel, Color("0b1227dc"))
	_ui.draw_rect(panel, Color("aa894aab"), false, 1.0)
	var accent := GOLD if hot else MINT
	for x: float in [pos.x, panel.end.x]:
		var p := Vector2(x, panel.get_center().y)
		_ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-5,0), p+Vector2(0,-8),
			p+Vector2(5,0), p+Vector2(0,8)]), accent)
	if not goal.is_empty():
		_label(goal, pos + Vector2(20,33), 25, GOLD if hot else WHITE, width-40)
	if not action.is_empty():
		_label(action, pos + Vector2(20,64 if both else 32), 21, MINT, width-40)


func result_action(course: bool, step: int, total: int) -> String:
	if not d.finished:
		return ""
	var last: bool = course and step == d.get_meta("course_end",total)
	var action := word(("Return" if last else "Next") if d.victory else "Retry")
	if d.victory and last and d.has_meta("story_beat"):
		var course_node: Node = d.yard.get_parent()
		if course_node.has_signal("rector_requested") and not course_node.get_signal_connection_list("rector_requested").is_empty():
			action = Loc.t("Enter the duel")
	return "Enter   ·   "+action


func result_footer(advance: String) -> String:
	var controls := "Home   ·   "+word("Retry")+"      Esc   ·   "+word("Return")
	# Keep Enter discoverable during the shatter. When the chapter card
	# takes over, leave the meters clear and show each choice just once.
	if d.victory and d.has_meta("chapter_duel") and _end_age >= float(_view_cfg.panel_delay_s.value):
		return controls
	return advance+"      "+controls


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
	var course: bool = d.has_meta("course_step")
	var step: int = d.get_meta("course_step") if course else d.room+1
	var total: int = d.get_meta("course_total") if course else d.encounters().size()
	var heading := "%s   /   %02d     ·     %02d / %02d" % [Loc.t("Master trials") if d.challenge else word("Academy trials"),int(row.stats.chapter.value),step,total]
	if d.activity=="seminar":
		heading = "%s    ·    %d / %d" % [Loc.t("Library masterclass"),step,total]
	elif d.has_meta("sky_seminar"):
		heading = "%s    ·    %d / %d" % [Loc.t("Storm masterclass"),step,total]
	elif d.has_meta("ink_seminar"):
		heading = "%s    ·    %d / %d" % [Loc.t("Golden koi"),step,total]
	elif d.has_meta("night_watch"):
		heading = "%s    ·    %d / %d" % [Loc.t("Nera's night watch"),step,total]
	_label(heading,top+Vector2(12,29),19,GOLD,306)
	var title := word(d.label_for(row.id))
	if d.mystery:
		match d.activity:
			"night_river": title = Loc.t("The flooded press")
			"night_wing": title = Loc.t("Paper courier")
			"night_flock": title = word("Ink Drops") + " + " + word("Foldling")
			"koi_pool","koi_eater","koi_whale":
				if d.active.is_empty():
					title = Loc.t("The pearl gate")
			"seminar":
				if d.mystery.tile:
					var legs: int = d.mystery.track.size()-1
					title = "%s     ·     %d / %d" % ["INK"[step-1],d.mystery.phase,legs]
				elif d.mixed:
					title = word("Ink Drops") + " + " + word("Foldling")
			"wind_harp","sky_signal":
				if d.active.is_empty():
					title = "%s    %d / 2" % [Loc.t("Wind harp") if d.activity=="wind_harp" else Loc.t("Storm signal"),mini(2,d.mystery.round_i+1)]
			"eyes": title = Loc.t("The dreaming eye")
			"loom": title = Loc.t("The silk loom")
			"pulse": title = Loc.t("The clockwork heart")
			"chimes": title = Loc.t("The missing hour")
			"pipes": title = Loc.t("The silent organ")
			"quill": title = Loc.t("The enchanted quill")
			"bones": title = Loc.t("The bone bird")
			"sluice": title = Loc.t("The ink sluice")
			"lift": title = Loc.t("The floating type")
			"seal": title = Loc.t("The sealed atlas")
			"frost": title = Loc.t("The frozen dial")
			"prism": title = Loc.t("The weather jar")
			"scribe": title = Loc.t("The missing page")
			"canal": title = Loc.t("The dry canal")
	elif _mother():
		title = Loc.t("Mother of Moths")
	elif d.visitors:
		title = Loc.t("Garden visitors")
	elif d.mixed:
		title = word("Ink Drops") + " + " + word("Foldling")
	elif d.active.size() == 1 and row.id == "foldling_crane":
		title += "  ·  " + word(String(d.active[0].model_id).trim_prefix("foldling_").capitalize())
	elif d.active.size() == 1 and row.id == "ink_drops":
		title = word("Great Ink Drop" if d.active[0].model_id == "great_ink_drop" else "Ink Drop")
	elif d.active.size() > 1:
		title += "  ×%d" % d.active.size()
	_label(title,top+Vector2(12,65),28,WHITE,306)
	var shower := _rain_hint(_whale()) if row.id=="ink_whale" else {}
	if course or d.challenge:
		_chapter_ui(size,shower)
	var keys := "Tab   ·   %s      PgUp / PgDn   ·   %s / %s      Home   ·   %s      B   ·   %s" % [word("Bestiary"),word("Previous"),word("Next"),word("Retry"),word("Return")]
	if course:
		keys = "B   ·   %s      Home   ·   %s      Esc   ·   %s" % [Loc.t("Book"),word("Retry"),word("Return")]
	var advance := result_action(course,step,total)
	var practice := ""
	var hall := ""
	if d.finished and course:
		keys = result_footer(advance)
		if d.victory and d.has_meta("chapter_duel"):
			practice = ChapterDuel.caption(d.get_meta("chapter_duel"))
			if d.has_meta("casual_hall"):
				hall = "P  ·  " + Loc.t("Duel hall") + "  ·  " + Loc.t("Casual duel")
	_label(keys,Vector2(28,size.y-28),18,GOLD if d.finished and course else WHITE,size.x-56)
	if d.finished:
		# Let the payoff (the shatter, the burn, the fall) play before the panel, and keep the
		# panel in the lower third, off the target.
		if _end_age >= float(_view_cfg.panel_delay_s.value):
			var x := size.x * 0.5 - PANEL.x * 0.5
			# Off whatever is left of the fight: of the lower third and the top, the place that covers
			# the least of the remains' screen boxes (a tall floating tome as well as low shards).
			var y := size.y * float(_view_cfg.panel_y.value)
			var remains := _remains_on_screen()
			var least := INF
			for share in [float(_view_cfg.panel_y.value), float(_view_cfg.panel_top_y.value)]:
				var place := Rect2(Vector2(x, size.y * share), PANEL)
				var covered := 0.0
				for box: Rect2 in remains:
					covered += place.intersection(box).get_area()
				if covered < least:
					least = covered
					y = size.y * share
			_ui.draw_rect(Rect2(Vector2(x, y), PANEL),INK)
			var result := word("Clear" if d.victory else "Defeat")
			if d.victory and d.get_meta("story_beat",-1)==24:
				result = Loc.t("Moth Hall cleared")
			elif d.victory and d.get_meta("story_beat",-1)==29:
				result = Loc.t("Mirror Hall cleared")
			elif d.victory and d.get_meta("story_beat",-1)==33:
				result = Loc.t("Lecture Hall cleared")
			if practice.is_empty():
				_label(result, Vector2(x,y+53),37,GOLD,PANEL.x)
				_label(advance,Vector2(x,y+98),21,WHITE,PANEL.x)
			else:
				var offset := 0 if hall != "" else 11
				_label(result,Vector2(x,y+35+offset),30,GOLD,PANEL.x)
				_label(advance,Vector2(x,y+64+offset),21,WHITE,PANEL.x)
				_label(practice,Vector2(x+8,y+92+offset),18,MINT,PANEL.x-16)
				if hall != "":
					_label(hall,Vector2(x+8,y+117),18,MINT,PANEL.x-16)
	else:
		var how := ""
		var note: String = d.status if d.status_until > d.clock else word(row.lesson)
		if d.activity=="seminar" and d.mystery and d.mystery.tile and d.status_until <= d.clock:
			note = ""
		if course and not is_instance_valid(d.held) and not d.has_effect("silence"):
			var ci: CasterInput = d.yard.caster
			if _lesson.get("combo",false) or _lesson.get("beam",false):
				_live_pause(ci)
			how = controls(_lesson, ci.swap_buttons, d.caster.draw_then_aim, ci.charged(), d.warded())
			if _lesson.get("imbue",false) and d.activity=="loom":
				_live_mantle(ci)
				if not ci.drawing and not ci.charged() and d.mystery._mantle.is_finite():
					how = Loc.t("Walk up to a brazier before your flame fades.")
			if d.mystery and d.mystery.completed>=0.0:
				how = ""
			if d.mystery and d.mystery.completed >= 0:
				note = word("Clear")
			elif not _lesson.is_empty() and (_mother() or _double() or _lecturer() or _story_bell() or _root_lesson() or d.status_until <= d.clock \
					or (_snake_coach != null and _snake_coach.phase != "answer")):
				note = _lesson.goal
		if not course and not d.challenge and not shower.is_empty() and d.status_until<=d.clock:
			note = shower.line
		if is_instance_valid(d.held):
			note = word("Q  Squeeze     ·     E  Throw")
		if course:
			_instruction(size, note, how, d.status_until > d.clock)
		else:
			_label(note, Vector2(0, size.y-82),22,GOLD if d.status_until > d.clock else WHITE,size.x)
		var right := size.x - 28
		var hints: Array = ["fire", "earth", "air", "water"] if d.mixed else row.hints
		if d.mystery and not _combat_first():
			match d.activity:
				"night_river": hints = ["earth","water"]
				"night_wing": hints = ["fire","water","air"]
				"koi_pool","koi_eater","koi_whale": hints = ["earth","light"]
				"seminar":
					if d.mystery.tile:
						hints = ["fire","air" if step==2 else "earth"]
				"wind_harp": hints = ["air","ice"]
				"sky_signal":
					if d.active.is_empty():
						hints = ["lightning"]
				"eyes": hints = ["psychic","shadow"]
				"loom": hints = ["fire"]
				"pulse": hints = ["arcane","blood"]
				"chimes": hints = ["time","arcane"]
				"pipes": hints = ["sound","ice","earth"]
				"quill": hints = ["animation","water","earth"]
				"bones": hints = ["necromancy","life"]
				"sluice": hints = ["earth","life"]
				"lift": hints = ["levitation","telekinesis"]
				"seal": hints = ["blades","fire"]
				"frost": hints = ["ice","lightning"]
				"prism": hints = ["lightning","fire","water"]
				"scribe": hints = ["fire","earth"]
				"canal": hints = ["metal" if d.mystery.mill_offer() else "water","air","earth"]
		elif _lecturer():
			var m := _lecturer().memory
			if m.move=="lesson":
				hints = [m.subject]
				if m.payload != "":
					hints.append(m.payload)
				elif m.alternate != "":
					hints.append(m.alternate)
			elif m.move in ["last_chalk","last_flight"]:
				hints = [m.lesson]
			else:
				hints = ["fire","water","earth"]
		elif _double():
			hints = ["fire","earth","ice"]
			if _lesson.has("school") and _lesson.school not in hints:
				hints[2] = _lesson.school
		elif _story_bell():
			hints = ["ice","earth"] if _lesson.get("school","")=="earth" else ["telekinesis","blades"]
		elif row.id == "wandering_echo" and course:
			hints = ["ice","earth","sound"]
		elif _mother():
			hints = ["earth","water","air"]
			if not _mother().memory.shade.is_empty():
				hints[2] = "necromancy"
		elif _whale():
			# Keep the pool and breach glyphs in place, even mid-stroke.
			hints = ["ice","earth",shower.get("school","time" if _time_clue(_whale()) else "fire")]
		elif row.id == "lantern_eater":
			hints = ["light","fire"]
		elif row.id == "mana_leech":
			hints = ["lightning","fire"]
		elif _atlas():
			hints = ["fire","earth","ice"] if d.Boss.Atlas.folded(_atlas()) else ["fire","earth","blades"]
			if not d.Boss.Atlas.folded(_atlas()) and (_nature_lane(_atlas()) or _atlas().memory.stage==0):
				hints.append("nature")
		elif _root_lesson():
			hints = ["fire","earth"]
		elif row.id == "rune_snake" and not _lesson.is_empty():
			hints = [_lesson.school]
		elif _storm():
			hints = ["ice","fire","water"]
			if _lesson.get("school","") in ["gravity","levitation"]:
				hints[0] = _lesson.school
		elif _mirror():
			hints = ["ice","earth"]
		elif d.visitors:
			hints = ["water","air"]
		elif _boss():
			hints = ["air","earth","fire"]
		elif d.challenge and row.id == "forgotten_lecturer":
			hints = ["fire","earth","ice","water"]
		elif course and d.mixed:
			hints = ["fire","earth","air"]
		var n: int = hints.size()
		if d.activity=="loom" and _lesson.get("imbue",false):
			_mantle_card(right)
			n = 0
		else:
			_ui.draw_rect(Rect2(right-116*n,26,116*n,107),INK)
		for i in n:
			var center := Vector2(right-116*n+116*i+58,68)
			var examination: bool = d.challenge != null and row.id=="forgotten_lecturer" and d.active.size()>0
			if _lesson.get("school","") == hints[i] or (_lesson.get("combo",false) and hints[i]==_lesson.get("payload","water")) or (examination and d.active[0].memory.get("lesson","")==hints[i]):
				_ui.draw_rect(Rect2(center-Vector2(56,40),Vector2(112,103)), Color(GOLD,0.12))
				_ui.draw_rect(Rect2(center+Vector2(-56,61),Vector2(112,2)), GOLD)
			_icon(hints[i], center)
		var primary_left: bool = not d.yard.caster.swap_buttons
		_label("%s   %s      ·      %s   %s" % ["LMB" if primary_left else "RMB",word("Draw"),"RMB" if primary_left else "LMB",word("Ward")],Vector2(right-332,162),18,MINT,332)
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
	_cue(at, boss)


## A creature-sized impact flash at the contact point: a small hot core and a few sparks that
## are gone in a blink, so the hit itself (the voxels it took, the push) stays readable.
## Never a scaled cast flash: that swelled into pale domes over the creature and the caster.
## Screen boxes of the fallen creatures (their body box around where each lies), for the end panel.
func _remains_on_screen() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return out
	for dead in d.fallen:
		if not is_instance_valid(dead) or camera.is_position_behind(dead.pos()):
			continue
		var half: Vector3 = dead.extent * 0.5
		var box := Rect2(camera.unproject_position(dead.pos()), Vector2.ZERO)
		for i in 8:
			var corner: Vector3 = dead.pos() + Vector3(half.x * (1 if i & 1 else -1), half.y * (1 if i & 2 else -1), half.z * (1 if i & 4 else -1))
			if not camera.is_position_behind(corner):
				box = box.expand(camera.unproject_position(corner))
		out.append(box)
	return out


func spark(at: Vector3, color: Color, size: float) -> void:
	if _flash_cfg.is_empty():
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/creature_spells.json"))
		for key in ["flash_max_m", "flash_min_m", "flash_s", "flash_sparks", "flash_spark_reach", "flash_energy", "flash_alpha", "flash_core_share"]:
			_flash_cfg[key] = raw[key].value
		_flash_mesh = SphereMesh.new()
		_flash_mesh.radius = 1.0
		_flash_mesh.height = 2.0
		_flash_mesh.radial_segments = 10
		_flash_mesh.rings = 5
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3.ONE
	var r := clampf(size, float(_flash_cfg.flash_min_m), float(_flash_cfg.flash_max_m))
	var life := float(_flash_cfg.flash_s)
	var root := Node3D.new()
	d.add_child(root)
	root.top_level = true
	root.global_position = at
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.lightened(0.35), float(_flash_cfg.flash_alpha))
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = float(_flash_cfg.flash_energy)
	var core := MeshInstance3D.new()
	core.mesh = _flash_mesh
	core.material_override = mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var core_r := r * float(_flash_cfg.flash_core_share)
	core.scale = Vector3.ONE * core_r * 0.5
	root.add_child(core)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(core, "scale", Vector3.ONE * core_r, life * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Bright at once and mostly gone by mid-life (ease out): a slow fade held a pale dome.
	tween.tween_property(mat, "albedo_color:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var n := int(_flash_cfg.flash_sparks)
	for i in n:
		var bit := MeshInstance3D.new()
		bit.mesh = _spark_mesh
		bit.material_override = mat
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.scale = Vector3.ONE * r * 0.18
		root.add_child(bit)
		# Evenly spread over a sphere (golden angle), the same every time.
		var y := 1.0 - 2.0 * (float(i) + 0.5) / n
		var ring := sqrt(maxf(0.0, 1.0 - y * y))
		var way := Vector3(cos(i * 2.39996) * ring, y, sin(i * 2.39996) * ring)
		tween.tween_property(bit, "position", way * r * float(_flash_cfg.flash_spark_reach), life).set_ease(Tween.EASE_OUT)
		tween.tween_property(bit, "scale", Vector3.ZERO, life)
	tween.chain().tween_callback(root.queue_free)


## The collection cue: the creature's page riffling into the bestiary and the book closing on
## it. Filtered noise only (paper flicks, a breath of air, a soft low thump), seeded, baked once
## per kind; never a tone, chip or beep (sound rules). A/B against a CC0 page riffle with Guy.
func _cue(at: Vector3, boss: bool) -> void:
	var gain := SoundDirector.cue_gain(Sfx.volume)
	if gain <= 0.0:
		return
	var which := int(boss)
	if not _tones.has(which):
		_tones[which] = _riffle(which)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = _tones[which]
	voice.bus = "SFX"
	voice.unit_size = 6
	voice.volume_db = float(_view_cfg.collect_trim_db.value) + linear_to_db(gain)
	voice.finished.connect(voice.queue_free)
	d.add_child(voice)
	voice.global_position = at
	voice.play()


func _riffle(which: int) -> AudioStreamWAV:
	var c: Dictionary = _view_cfg
	var rate := 22050
	var duration := float(c.collect_s.value[which])
	var count := int(duration * rate)
	var mix := PackedFloat32Array()
	mix.resize(count)
	var roll := RandomNumberGenerator.new()
	roll.seed = int(c.collect_seed.value) + which
	var band: Array = c.collect_paper_hz.value
	var flick_s: Array = c.collect_flick_s.value
	var flicks := int(c.collect_flicks.value[which])
	var thump_s := float(c.collect_thump_s.value)
	var riffle_end := duration - thump_s * 1.5
	# A riffle speeds up as the pages run out: flick times on a falling curve.
	for k in flicks:
		var u := float(k) / maxf(1.0, flicks - 1)
		var t0 := riffle_end * (1.0 - pow(1.0 - u, 1.6)) * 0.92
		var span := lerpf(float(flick_s[1]), float(flick_s[0]), u) * roll.randf_range(0.8, 1.25)
		var hz := roll.randf_range(float(band[0]), float(band[1]))
		var level := roll.randf_range(0.55, 1.0) * (0.7 + 0.3 * u)
		_noise_burst(mix, rate, t0, span, hz, 1.4, level, roll)
	# The breath of air the pages push, under the riffle.
	_noise_burst(mix, rate, 0.0, riffle_end, float(band[0]) * 0.8, 0.6, float(c.collect_air.value), roll)
	# The book closes on the page: a short soft low thump of noise, no pitch.
	_noise_burst(mix, rate, riffle_end, thump_s, float(c.collect_thump_hz.value), 0.7, 0.9, roll)
	var peak := 0.0001
	for v in mix:
		peak = maxf(peak, absf(v))
	var gain := float(c.collect_gain.value) * 32767.0 / peak
	var samples := PackedByteArray()
	samples.resize(count * 2)
	for i in count:
		samples.encode_s16(i * 2, int(clampf(mix[i] * gain, -32767.0, 32767.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = samples
	return stream


## Band-passed noise (a state-variable filter) under a quick-attack, smooth-decay envelope.
func _noise_burst(mix: PackedFloat32Array, rate: int, t0: float, span: float, hz: float, q: float,
		level: float, roll: RandomNumberGenerator) -> void:
	var first := int(t0 * rate)
	var n := int(span * rate)
	var f := 2.0 * sin(PI * minf(hz, rate * 0.24) / rate)
	var damp := 1.0 / q
	var low := 0.0
	var mid := 0.0
	for i in n:
		var at := first + i
		if at < 0 or at >= mix.size():
			continue
		var u := float(i) / maxf(1.0, n)
		var env := minf(1.0, u * 12.0) * pow(1.0 - u, 2.2)
		var high := roll.randf_range(-1.0, 1.0) - low - damp * mid
		mid += f * high
		low += f * mid
		mix[at] += mid * env * level


const STORY := [
	"Nera lost a page. Its ink is still moving.",
	"The lamp reveals a map in the ink. Catch the drops!",
	"One corner folds itself into a bird.",
	"Follow the ink before the flock carries it away.",
	"Liri found ink in the water. Save her last seedling.",
	"A hungry root follows the water upstream.",
	"A century of growth potions. Now the old tree has tasted ink.",
	"The seed casts a shadow toward the observatory.",
	"A mirror shard is guarding the last lens.",
	"The weather jar cracked. Its keeper is missing.",
	"Listen. The storm is repeating our spells.",
	"The rune leads to a letter carved in stone.",
	"The letters stir. One line has fangs.",
	"The keeper is trapped between two pages.",
	"Stars spill from the torn map.",
	"The atlas is writing you into its next page.",
	"A song rises through the stones. The keeper sends you below.",
	"Something is drinking the light from your wand.",
	"A buried sluice stands between you and the first letter.",
	"Even the last lantern has a shadow.",
	"Seal the pools. The whale must surface to sing.",
	"A sealed letter sleeps behind the eye. Follow the moth to read it.",
	"The ink is alive. Finish each glyph before the moth feeds.",
	"The silk archive has gone dark. Carry a flame between the braziers.",
	"The Mother stole the last lamp. Put it out to break her hold.",
	"Only one heart in the mirrors has a pulse.",
	"The hall remembers every spell. Listen for the echo.",
	"The bells rang before the clock stopped. Undo their song.",
	"The toad swallowed the missing hour. Watch the jar.",
	"The double will copy three spells. Break its rhythm.",
	"The last bell has no voice. Wake the pipes.",
	"The bell can erase a spell as you draw it.",
	"The quill remembers how to join two glyphs.",
	"The teacher is gone. His last lesson lives on in the chalk."
]


func _lecturer() -> Creature:
	for actor: Creature in d.active:
		if actor.memory.has("lecture"):
			return actor
	return null


func _lecturer_guide(a: Creature) -> Dictionary:
	var m := a.memory
	if m.move in ["last_chalk","last_flight"]:
		return {"goal":Loc.t("Step off the red line or hold Ward!"),"release":true}
	if m.get("retry_exam",false):
		return {"goal":Loc.t("Hit! Retry the last glyph."),"release":true}
	if m.move == "red_correction":
		return {"goal":Loc.t("Move out of the path of your own spells."),"release":true}
	if m.move != "lesson":
		return {"goal":Loc.t("Watch the chalk. Wait for a glyph."),"release":true}
	if m.phase == "seminar":
		return {"goal":Loc.t("Copy both glyphs in order and fire at the teacher."),
				"school":m.subject,"payload":m.payload,"bolt":true,"combo":true}
	if m.phase == "examination":
		var goal := Loc.t("Copy either glyph and fire at the teacher.")
		if d.Boss.Lecturer.story(a):
			goal = Loc.t("Fire one glyph at the teacher. Dodge the other.")
		if m.hard:
			goal = Loc.t("Cast each glyph separately at the teacher.") if m.claimed.is_empty() else Loc.t("Fire the other glyph now!")
		return {"goal":goal,"school":m.lesson,"bolt":true}
	return {"goal":Loc.t("Copy the glyph and fire at the teacher before time runs out."),"school":m.subject,"bolt":true}


func _double() -> Creature:
	for actor: Creature in d.active:
		if actor.memory.has("double"):
			return actor
	return null


# Offer a fresh counter to the first release. The counter itself starts
# the next phrase, so never suggest it among the two intervening casts.
func _double_guide(a: Creature) -> Dictionary:
	var m := a.memory
	if d.Boss.Prism.in_window(a):
		if m.get("needs_variety",false):
			return {"goal":Loc.t("Dodge the copies. Next time use Bolts from three different schools."),"release":true}
		if m.answer == "" or m.answer in m.known or (a.age < m.pane_until and m.pane == m.answer):
			if "arcane" not in m.known and (a.age >= m.pane_until or m.pane != "arcane"):
				return {"goal":Loc.t("Clear the memory with an Arcane Bolt."),"school":"arcane","bolt":true}
			return {"goal":Loc.t("Move out of the path of your own spells."),"release":true}
		return {"goal":Loc.t("Answer the first reflection with a counter."),"school":m.answer,"bolt":true}
	var lone: bool = a.age >= m.lone_at
	if m.fresh.size() >= (1 if lone else 3):
		return {"goal":Loc.t("Wait for the first reflection."),"release":true}
	var used := []
	for row: Dictionary in m.fresh:
		used.append(row.school)
	var avoid: String = m.counters.get(used[0],"") if not used.is_empty() else ""
	var school := "fire"
	for next: String in ["earth","fire","ice","water","air"]:
		if not used.is_empty() and next != avoid and next not in used:
			school = next
			break
	if lone:
		school = "earth"
		for candidate: String in ["fire","earth","ice","water","air"]:
			var fresh := true
			for j in mini(2,m.recent.size()):
				if m.recent[-1-j].school == m.counters.get(candidate,""):
					fresh = false
			if fresh:
				school = candidate
				break
	var goal := Loc.t("Cast three different Bolts.") if not lone else Loc.t("Cast one Bolt.")
	return {"goal":goal,"school":school,"bolt":true}


## The three-Bolt lesson stays put. Offer the side tactic only when the
## player is already drawing Sound or has just exposed a limb. Never
## recommend an Earth Bolt that this face or its pane would send back.
func _resonance_hint(a: Creature) -> String:
	if not a.alive or d.finished or d.warded() or d.yard.caster.charged() or d.has_effect("silence") \
			or (d.challenge and d.challenge.warning()!="") or d.Boss.Prism.in_window(a):
		return ""
	var m := a.memory
	if m.move!="" or not m.returns.is_empty() or not m.volley.is_empty() or a.age<m.cool_until:
		return ""
	if d.drawing():
		var pen: Array = d.caster.part_schools
		if d.caster.preview.get("school","")=="sound" and (pen==["sound"] or pen==["sound",""]):
			for limb: String in d.Boss.Prism.LIMBS:
				if a.active_part(limb) and not m.cracks.has(limb):
					return Loc.t("Pause after Sound. Circle it to crack limbs.")
	elif a.age-m.chime_at<2.4 and not m.tuned.is_empty() and d.caster.symbols.has(d.glyph("earth")) \
			and "earth" not in d.Boss.Prism._recent(a) and not (a.age<m.pane_until and m.pane=="earth"):
		for limb: String in m.tuned:
			if a.active_part(limb):
				return Loc.t("Aim an Earth Bolt at a glowing arm or boot.")
	return ""


func _double_meter(a: Creature) -> void:
	var m := a.memory
	var window: bool = d.Boss.Prism.in_window(a)
	var status := "%d / %d" % [m.stage,m.goal]
	if window:
		status += "   ·   %.1f s" % maxf(0.0,m.window_until-a.age)
	_ui.draw_rect(Rect2(28,116,330,42),INK)
	_label(status,Vector2(34,145),21,GOLD if window else MINT,177)
	var phrase: Array = m.phrase if window else m.fresh
	var n := phrase.size() if window else (1 if a.age >= m.lone_at else 3)
	for j in n:
		var p := Vector2(235 + j*43,137)
		var color := Color("435479")
		if j < phrase.size():
			color = Wizard.school_color(phrase[j].school).lightened(0.26)
		_ui.draw_colored_polygon([p+Vector2.UP*12,p+Vector2.RIGHT*9,p+Vector2.DOWN*12,p+Vector2.LEFT*9],color)
		if window and j == 0:
			_ui.draw_arc(p,16,0,TAU,26,GOLD,1.9,true)
	if window:
		var answer := String(_lesson.get("school",""))
		if answer != "":
			var pair := "%s   →   %s" % [Loc.t(String(m.copied).capitalize()),Loc.t(answer.capitalize())]
			_ui.draw_rect(Rect2(28,160,330,35),INK)
			_label(pair,Vector2(33,184),19,GOLD,320)
	else:
		# Budget for each missing short bolt and the answer. Longer strokes
		# can cost more. The meter never locks or changes an actual cast.
		var reserve := _phrase_budget(n, phrase.size())
		if reserve > 0:
			var mana := clampf(d.caster.pool.mana,0.0,Tuning.f("mana.max"))
			var ready := mana >= reserve
			var tint := MINT if ready else GOLD
			var caption := Loc.t("Lower your Ward to cast.") if not ready and d.warded() else "%s  %d   ·   ≥ %d" % [Loc.t("Mana"),floori(mana),reserve]
			_ui.draw_rect(Rect2(28,160,330,35),INK)
			_label(caption,Vector2(34,184),18,tint,244)
			_ui.draw_rect(Rect2(287,174,57,5),Color("435479"))
			_ui.draw_rect(Rect2(287,174,57.0*minf(1.0,mana/float(reserve)),5),tint)
			if ready:
				_ui.draw_polyline(PackedVector2Array([Vector2(265,176),Vector2(271,182),Vector2(280,169)]),MINT,2.0,true)


static func _phrase_budget(length: int, used: int) -> int:
	return 17 * (length - used + 1) if used < length else 0


func _mother() -> Creature:
	# A fifth independent glyph moth may be hunting in Master.
	for actor: Creature in d.active:
		if actor.memory.has("mother"):
			return actor
	return null


func _mother_guide(a: Creature) -> Dictionary:
	var m := a.memory
	var exposed: bool = d.Boss.Mother.opening(a)
	var school := "water" if exposed else "earth"
	if m.biter != "":
		return {"goal":Loc.t("Release now. The moth will bite!"),"school":school,"bolt":true,"release":true}
	if m.guard_until > a.age:
		return {"goal":Loc.t("Keep your strokes short."),"school":school,"bolt":true}
	if exposed:
		return {"goal":Loc.t("Water Bolt through the opening!"),"school":"water","bolt":true}
	return {"goal":Loc.t("Crack the glass with two Earth Bolts."),"school":"earth","bolt":true}


func _whale() -> Creature:
	for actor: Creature in d.active:
		if actor.memory.has("vault"):
			return actor
	return null


func _atlas() -> Creature:
	if not d.active.is_empty() and d.active[0].memory.has("atlas"):
		return d.active[0]
	return null


func _boss() -> Creature:
	if d.active.size() == 1 and d.active[0].memory.has("anchors"):
		return d.active[0]
	return null


func _nature_lane(a: Creature) -> bool:
	var m := a.memory
	return m.page=="fire" and (m.next=="floor_page" or d.Boss.Atlas.lava(a))


func _nature_meter(a: Creature, size: Vector2) -> void:
	var m := a.memory
	if d.Boss.Atlas.folded(a):
		return
	var note := ""
	var left := 0.0
	if _nature_lane(a):
		if m.moss.is_empty():
			note = Loc.t("Nature makes one lava strip safe for up to 2 s.")
		else:
			left = float(m.moss.until)-a.age
			if left<=0.0 and m.move!="floor_page":
				return
			note = Loc.t("Nature")
	elif m.stage==0 and m.burn_until<=0.0:
		left = float(m.root_until)-a.age
		note = Loc.t("Nature pins the bookmark for 1.5 s.") if left<=0.0 else Loc.t("Nature")
	if note.is_empty():
		return
	_optional_meter(size,note,left)


func _optional_meter(size: Vector2, note: String, left: float) -> void:
	var p := Vector2(28,164 if size.x>=1370 else 224)
	if left>0.0:
		note += "    %.1f s" % left
	_ui.draw_rect(Rect2(p,Vector2(330,48)),INK)
	var px := 17
	while px>12 and _font.get_multiline_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,314,px).y>44.0:
		px -= 1
	_ui.draw_multiline_string(_font,p+Vector2(7,20),note,HORIZONTAL_ALIGNMENT_LEFT,314,px,2,
		GOLD if left>0 and left<0.38 else MINT)


## Preview the option after the first seal, before the short landing
## window. Never replace the student's Earth lesson or a rain warning.
func _time_clue(a: Creature) -> bool:
	var m := a.memory
	if d.activity!="" or d.finished or m.exhausted or not m.sand.is_empty() or m.mode not in ["swim","dive"]:
		return false
	return m.pools.size()<=2 and m.move=="" and not d.has_effect("silence") \
		and not d.yard.caster.charged() and d.caster.symbols.has(d.glyph("time"))


func _root_lesson():
	if not d.active.is_empty():
		return d.active[0].memory.get("root_lesson")
	return null


func _combat_first() -> bool:
	return d.activity in ["sky_signal","koi_eater","koi_whale","night_flock"] and not d.active.is_empty()


static func altitude_tip(school: String) -> String:
	return Loc.t("Gravity feeds it. Lower cloud, stronger gust.") if school=="gravity" \
		else Loc.t("Levitation feeds it but stops the downdraft.")


static func storm_plan(a: Creature, pending: SpellSpec = null) -> Dictionary:
	var m := a.memory
	var open: bool = m.hungry and a.age >= m.recover_until
	if pending != null:
		# Ice never feeds the storm. A primed ordinary spell will feed it
		# even at zero sparks. Steam is only safe during an opening.
		if "ice" in [pending.subject,pending.payload]:
			return {"goal":Loc.t("Fire Ice now. It won't feed the cloud."),"school":"ice","bolt":true}
		if not open and a.age>=m.recover_until and Weather.steers(pending) and Weather.altitude(a)!=pending.subject:
			return {"goal":altitude_tip(pending.subject),"school":pending.subject,"bolt":true}
		if not open or not ("fire" in [pending.subject,pending.payload] and "water" in [pending.subject,pending.payload]):
			return {"goal":Loc.t("Aim away from the cloud. This spell feeds it."),"discharge":true}
	if open:
		return {"goal":Loc.t("Aim a Fire and Water Bolt at the open eye."),"school":"fire","payload":"water","combo":true,"bolt":true}
	if m.charges > 0 and a.age >= m.recover_until:
		return {"goal":Loc.t("Fire an Ice Bolt to remove one charge."),"school":"ice","bolt":true}
	return {"goal":Loc.t("Wait for the eye to open. Dodge the storm."),"release":true}


func _story_bell() -> Creature:
	if d.get_meta("story_beat",-1)==31 and not d.active.is_empty() and d.active[0].cid=="living_bell":
		return d.active[0]
	return null


func _bell_meter(a: Creature) -> void:
	var m := a.memory
	var left := float(m.get("bell_left",4.0))
	var label := Loc.t("Ring in %.1f s") % left
	var color := GOLD
	var progress := 1.0-left/maxf(0.1,a.brain.call("interval"))
	if a.age<float(m.get("clapper_frozen_until",-1.0)):
		left = m.clapper_frozen_until-a.age
		label = Loc.t("Ice")+"   %.1f s"%left
		color = MINT
		progress = left/5.0
	elif a.age<float(m.get("strap_until",-1.0)):
		left = m.strap_until-a.age
		label = Loc.t("Telekinesis")+"   %.1f s"%left
		color = Color("cfacff")
		progress = left/3.0
	elif m.state in ["hang","creak","fallen"]:
		label = word("Living Bell")
		progress = 0.0
	var marks := 1 if int(m.clapper_cuts)>0 or _lesson.get("school","")=="earth" else 0
	_ui.draw_rect(Rect2(28,117,330,43),INK)
	_label(label,Vector2(34,141),19,color,247)
	_label("%d / 2"%marks,Vector2(284,141),19,MINT if marks>0 else WHITE,67)
	for i in 12:
		var lit := progress>(float(i)+0.45)/12.0
		_ui.draw_rect(Rect2(37+i*26,150,23,4),color if lit else Color("434d63"))


func _guide() -> Dictionary:
	if d.mystery and not _combat_first():
		return d.mystery.lesson()
	if d.visitors:
		return {"goal":Loc.t(d.visitors.hud_hint()), "school":"water" if d.visitors.actors[0].hp > 0 else "air","bolt":true}
	if _lecturer():
		return _lecturer_guide(_lecturer())
	if _double():
		return _double_guide(_double())
	if _mother():
		return _mother_guide(_mother())
	if _whale():
		var m := _whale().memory
		if m.pools.size()>1 and not m.exhausted:
			return {"goal":Loc.t("Seal all but one pool with Ice Bolts."),"school":"ice","bolt":true}
		if m.mode=="breach" and not m.scored:
			return {"goal":Loc.t("Strike the whale with an Earth Bolt!"),"school":"earth","bolt":true}
		return {"goal":Loc.t("Charge an Earth Bolt. Fire when the whale surfaces."),"school":"earth","bolt":true}
	if _atlas():
		var a := _atlas()
		if d.Boss.Atlas.folded(a):
			return {"goal":Loc.t("Step to either side or freeze the page with an Ice Bolt."),"school":"ice","bolt":true}
		if a.memory.stage == 1 or a.memory.burn_until > a.age:
			return {"goal":Loc.t("Strike the gold cover with an Earth Bolt."),"school":"earth","bolt":true}
		return {"goal":Loc.t("Burn the red bookmark with a Fire Bolt."),"school":"fire","bolt":true}
	if _storm():
		var pending: SpellSpec = d.caster.charge.ev.spec if d.yard.caster.charged() else null
		return storm_plan(_storm(), pending)
	if _mirror():
		var a := _mirror()
		if a.age<float(a.memory.get("facet_frost_until",-1.0)) or a.memory.get("cracked",false):
			return {"goal":Loc.t("Break the mirror with an Earth Bolt."),"school":"earth","bolt":true}
		return {"goal":Loc.t("Frost a mirror with Ice to stop reflections."),"school":"ice","bolt":true}
	if _boss():
		var pod = _boss().memory.get("pod")
		if is_instance_valid(pod):
			if pod.airborne:
				return {"goal":Loc.t("Hit the seed with a Bolt before it sprouts!"),"school":"fire","bolt":true}
			if pod.blocking:
				return {"goal":Loc.t("Go around the vines or burn them with a Fire Bolt."),"school":"fire","bolt":true}
		match _boss().memory.stage:
			0: return {"goal":Loc.t("Step close. Use Air Burst on a glowing root."),"school":"air","bolt":false}
			1: return {"goal":Loc.t("Earth Bolt: shatter the glass."),"school":"earth","bolt":true}
			2: return {"goal":word("Glass shattered. Strike the exposed heart!"),"school":"fire","bolt":true}
	match d.encounters()[d.room].id:
		"living_bell":
			if not d.active.is_empty() and d.active[0].age < float(d.active[0].memory.get("clapper_frozen_until",-1.0)):
				return {"goal":Loc.t("Shatter the frozen ball with an Earth Bolt."),"school":"earth","bolt":true}
			if _story_bell():
				if int(d.active[0].memory.clapper_cuts)>0:
					return {"goal":Loc.t("Cut the gold ball loose with a Blades Bolt."),"school":"blades","bolt":true}
				return {"goal":Loc.t("Grip the clapper. Hit the bell with a Telekinesis Bolt."),"school":"telekinesis","bolt":true}
			return {"goal":Loc.t("Freeze the gold ball with an Ice Bolt."),"school":"ice","bolt":true}
		"wandering_echo":
			if not d.active.is_empty() and d.active[0].age < float(d.active[0].memory.get("frozen_until",-1.0)):
				return {"goal":Loc.t("Shatter the frozen echo with an Earth Bolt."),"school":"earth","bolt":true}
			return {"goal":Loc.t("Freeze the echo with an Ice Bolt."),"school":"ice","bolt":true}
		"alchemy_toad":
			return {"goal":word(d.encounters()[d.room].lesson),"school":"earth","bolt":true}
		"glyph_moth":
			return {"goal":word(d.encounters()[d.room].lesson),"school":"air","bolt":false}
		"mana_leech":
			return {"goal":Loc.t("Use a Lightning Bolt or raise your Ward when it latches."),"school":"lightning","bolt":true}
		"lantern_eater":
			if not d.active.is_empty() and d.active[0].age<float(d.active[0].memory.get("exposed_until",-1.0)):
				return {"goal":word("Exposed! Strike before the light fades."),"school":"fire","bolt":true}
			return {"goal":word(d.encounters()[d.room].lesson),"school":"light","bolt":true}
		"rune_snake":
			if _snake_coach != null:
				return _snake_coach.lesson(word(d.encounters()[d.room].lesson))
			if not d.active.is_empty():
				var school: String = d.Ordinary._counter(d.active[0].memory.first)
				return {"goal":word(d.encounters()[d.room].lesson),"school":school,"bolt":true}
		"star_grain":
			return {"goal":word(d.encounters()[d.room].lesson),"school":"telekinesis","bolt":true}
		"ink_drops","foldling_crane":
			return _choose_lesson()
		"root_lurker":
			var hunt = _root_lesson()
			if hunt:
				if hunt.b.snared():
					return {"goal":Loc.t("Pull away for half a second or raise your Ward."),"release":true}
				if hunt.glowing():
					return {"goal":Loc.t("Aim an Earth Bolt at the glowing neck."),"school":"earth","bolt":true}
				if hunt.a.telegraph>0.0 and hunt.a.moves.cur.get("id")=="ankle_snare":
					return {"goal":Loc.t("Step away from the rising roots!"),"release":true}
				return {"goal":Loc.t("Burn the stalk with a Fire Bolt."),"school":"fire","bolt":true}
			return {"goal":word(d.encounters()[d.room].lesson),"school":"fire","bolt":true}
	return {}


## One optional counter in the existing warning strip. Never change the
## drawn lesson, retarget the boss or ask for another spell over a charge.
func _rain_hint(a: Creature) -> Dictionary:
	if a==null or not a.alive or d.finished or d.warded() or (d.challenge and d.challenge.warning()!=""):
		return {}
	var m := a.memory
	if m.move in ["spout","flop","undertow"] or (m.mode=="surface" and d.player().distance_to(m.current.global_position)<3.6):
		return {}
	var busy: bool = d.yard.caster.charged() or d.has_effect("silence") or is_instance_valid(d.held)
	if d.Boss.Whale.can_wash(a):
		if busy or not d.caster.symbols.has(d.glyph("water")):
			return {}
		return {"line":Loc.t("Rinse the wand with Water."),"school":"water"}
	# After the first falling drop, use real contact above. A wizard
	# under cover or outside the mark has no reason to spend mana.
	if m.move!="rain" or a.telegraph<=0.0:
		return {}
	var gap: Vector3 = (d.player()-m.rain_at).slide(Vector3.UP)
	if gap.length()>=d.Boss.Whale.Art.RAIN_RADIUS:
		return {}
	if not m.wind_delta.is_zero_approx():
		var end: Vector3 = m.rain_from+m.wind_delta
		if (d.player()-end).slide(Vector3.UP).length()>=d.Boss.Whale.Art.RAIN_RADIUS:
			return {}
		return {"line":Loc.t("Step aside!")}
	if busy or d.clock<d.broken_until or d.ward_strength<=0.0 or not d.caster.symbols.has(d.glyph("air")):
		return {"line":Loc.t("Step aside!")}
	return {"line":Loc.t("Ink rain! Ward or Air Burst."),"school":"air"}


## Supplement the jar puzzle only while a root threatens the player.
## The main objective and the active spell illustration stay intact.
func _sap_hint(a: Creature) -> String:
	if not d.Boss.Green.story(a):
		return ""
	var m := a.memory
	if m.phase_move!="" or (m.has("pod") and m.pod.airborne):
		return ""
	if d.Boss.Green.shocked(a):
		return Loc.t("Roots stunned")+"   ·   %.1f s" % (m.spark_until-a.age)
	if d.warded() or d.has_effect("silence") or d.yard.caster.charged() or d.drawing() \
			or not d.caster.symbols.has(d.glyph("lightning")) or a.age<float(m.get("spark_ready",0.0)):
		return ""
	var danger: bool = m.snare or m.drag_until>a.age
	if not danger and m.lifted>=0 and m.thirst_until-a.age<1.5:
		var socket: Area3D = m.anchors[m.lifted]
		danger = socket.global_position.slide(Vector3.UP).distance_to(d.player().slide(Vector3.UP))<1.35
	return Loc.t("Move or hit a root with a Lightning Bolt!") if danger else ""


func _chapter_ui(size: Vector2, shower: Dictionary) -> void:
	var beat: int = d.get_meta("story_beat",-1)
	var line := ""
	if beat >= 0:
		if d.finished and d.victory:
			if beat < 33 and d.get_meta("course_end",34) == beat + 1:
				line = Loc.t("The last blank page fills with ink. The Rector awaits.")
			elif beat==3:
				line = Loc.t("The trail runs under the library, straight to the greenhouse.")
			elif beat==6:
				line = Loc.t("The ink clears. A single seed falls into your hand.")
			elif beat==7:
				line = Loc.t("The dial points to a pair of moving mirrors.")
			elif beat==9:
				line = Loc.t("A note from the keeper. Let the storm go hungry.")
			elif beat==10:
				line = Loc.t("The storm clears. A rune glows inside the empty jar.")
			elif beat==15:
				line = Loc.t("The keeper steps out. A whale sings beneath the ink.")
			elif beat==20:
				line = Loc.t("A golden letter floats free. A moth steals it.")
			elif beat==24:
				line = Loc.t("The silk parts. Beyond the lamps, you hear the tick of a clock.")
			elif beat==29:
				line = Loc.t("At midnight a forgotten voice calls from the lecture hall.")
			elif beat==33:
				line = Loc.t("The chalk falls silent. The head of the Academy is waiting.")
		elif not d.finished and d.clock < 8.0:
			line = Loc.t(STORY[beat])
	if d.has_meta("night_watch"):
		if d.activity=="night_flock" and d.mystery.completed>=0.0:
			line = Loc.t("The map leads to the greenhouse. Press Shift + F5 in the courtyard.")
		elif not d.finished and d.clock<6.5:
			line = Loc.t(d.get_meta("night_watch"))
	elif d.has_meta("ink_seminar"):
		if d.finished and d.victory and d.activity=="koi_whale":
			line = Loc.t("Three golden koi swim back into the stars.")
		elif not d.finished and d.clock<6.5:
			line = Loc.t(d.get_meta("ink_seminar"))
	elif d.has_meta("sky_seminar"):
		if d.finished and d.victory and d.activity=="sky_kite":
			line = Loc.t("Lio catches the kite. Its tail still crackles.")
		elif not d.finished and d.clock<6.5:
			line = Loc.t(d.get_meta("sky_seminar"))
	var danger := false
	if d.challenge and not d.finished and d.challenge.warning() != "":
		line = Loc.t(d.challenge.warning())
		danger = true
	if _lecturer() and not d.finished:
		var m := _lecturer().memory
		if m.move in ["last_chalk","last_flight"]:
			line = Loc.t("Dodge the spell")
			danger = true
		elif m.move in ["red_correction","eraser_clap","easel_ram","pointer_rap","chalk_stub"]:
			line = Loc.t("Move out of the path of your own spells.") if m.move=="red_correction" else Loc.t("Step aside!")
			danger = true
	elif _story_bell() and not d.finished:
		var bell := _story_bell()
		var m := bell.memory
		if bell.age-float(m.get("erased_at",-5.0))<1.15:
			line = Loc.t("The ring erased your stroke. Draw again now.")
			danger = true
		elif m.get("bell_wave",false):
			line = Loc.t("Let the wave pass before drawing.")
			danger = true
		elif bell.moves.busy() and bell.moves.cur.id=="ring" and bell.moves.cur.phase=="tell":
			line = Loc.t("Release before the bell rings!") if d.drawing() else Loc.t("Let the wave pass before drawing.")
			danger = true
		elif bell.age<float(m.get("bronze_until",-1.0)):
			line = Loc.t("You hit bronze. Aim below the rim.")
			danger = true
	elif not d.active.is_empty() and d.active[0].cid=="living_bell" and d.active[0].memory.get("state","") in ["ring_tell","toll","creak"]:
		line = Loc.t("Release before the bell rings!")
		danger = true
	if _double() and not d.finished:
		var a := _double()
		if not a.memory.returns.is_empty() or (d.Boss.Prism.in_window(a) and a.memory.cursor < a.memory.phrase.size()):
			line = Loc.t("Move out of the path of your own spells.")
			danger = true
		elif line.is_empty():
			line = _resonance_hint(a)
	if _storm() and not d.finished:
		for a: Creature in d.active:
			var move: String = a.memory.get("storm_move","")
			if float(a.memory.get("inhale_until",-1.0))>a.age:
				line = Loc.t("The storm pulls you in! Move back.")
				danger = true
				break
			if move!="" and a.telegraph>0.0:
				danger = true
				match move:
					"storm_bolt","chain_storm": line = Loc.t("Dodge the lightning!")
					"hail_return": line = Loc.t("Hail! Ward or sidestep.")
					"downdraft":
						line = Loc.t("Get clear of the downdraft!")
						if a.memory.heavy_rain:
							line += "   ×1.3"
					"inhale": line = Loc.t("The storm pulls you in! Move back.")
				break
	if _whale() and not d.finished:
		var m := _whale().memory
		var alert := ""
		match m.move:
			"spout": alert = Loc.t("Dodge the ink jet!")
			"flop": alert = Loc.t("Keep clear of the falling whale!")
			"undertow": alert = Loc.t("Move away from the whirlpool!")
		if m.mode=="surface" and d.player().distance_to(m.current.global_position)<3.6:
			alert = Loc.t("The pool is swelling. Step back!")
		if alert != "":
			line = alert
			danger = true
		elif not shower.is_empty():
			line = shower.line
			danger = shower.get("school","")!="water"
	if _atlas() and not d.finished:
		var m := _atlas().memory
		if d.Boss.Atlas.folded(_atlas()):
			line = Loc.t("The folded page blocks your shots. Leave the hot strip!")
			danger = true
		elif m.move == "floor_page" or m.floor_until > _atlas().age:
			if d.Boss.Atlas.moss_at(_atlas(),d.player()) and (m.move=="floor_page" or float(m.moss.until)-_atlas().age>0.38):
				line = Loc.t("Nature makes one lava strip safe for up to 2 s.")
				danger = false
			else:
				line = Loc.t("Stay on the stone bridge!") if m.page == "earth" else Loc.t("Step off the glowing page!")
				danger = true
	if _boss() and not d.finished:
		var move: String = _boss().memory.get("phase_move","")
		if move in ["thorn_volley","root_heave"]:
			line = Loc.t("Thorns! Ward or sidestep." if move=="thorn_volley" else "Roots! Leave the gold lane.")
			danger = true
		else:
			var hint := _sap_hint(_boss())
			if not hint.is_empty():
				line = hint
				danger = not d.Boss.Green.shocked(_boss())
	# Use the spare meter row below the title of the paper encounter,
	# leaving the story, the spell diagram and action instructions intact.
	if _hand_message(danger):
		_ui.draw_rect(Rect2(28,117,330,42),INK)
		_ui.draw_rect(Rect2(28,117,3,42),GOLD)
		_label(Loc.t("A hit shook your hand. Redraw."),Vector2(36,145),20,GOLD,314)
	if line != "":
		var width := minf(740.0,size.x-54)
		var y := 32.0 if size.x>=1370 else 174.0
		if y==32:
			width = minf(width,size.x-(1010 if d.challenge or _atlas() else 770))
		var origin := Vector2((size.x-width)*0.5,y)
		var accent := Color("ff9965") if danger else GOLD
		_ui.draw_rect(Rect2(origin,Vector2(width,45)),Color("381827f5") if danger else INK)
		_ui.draw_rect(Rect2(origin,Vector2(3,45)),accent)
		_label(line,origin+Vector2(12,30),21,accent if danger else WHITE,width-24)
	if d.finished:
		return
	var point := Vector3.INF
	if d.activity=="night_flock" and d.mystery and not d.active.is_empty():
		point = d.mystery.focus()
	elif d.mystery and d.mystery.completed < 0 and not _combat_first():
		point = d.mystery.focus()
		if d.activity=="canal":
			if d.mystery.blocked:
				_optional_meter(size,Loc.t("Clear the rails or walk around the mill."),0.0)
			elif d.mystery.mill_offer():
				_optional_meter(size,Loc.t("Walk around the mill or move it with a Metal Bolt."),0.0)
		elif d.activity=="lift" and d.mystery.trick_ready():
			_optional_meter(size,Loc.t("Or fire an Arcane Bolt at the letter from the white mark."),0.0)
		elif d.activity=="prism":
			for lane in 2:
				var progress: int = d.mystery.progress[lane]
				var p := Vector2(28+lane*167,117)
				_ui.draw_rect(Rect2(p,Vector2(163,36)),INK)
				for j in 3:
					_ui.draw_rect(Rect2(p+Vector2(10+j*49,14),Vector2(44,8)),MINT if j<progress else Color("465575"))
	elif _lecturer():
		var a := _lecturer()
		var m := a.memory
		point = d.Boss.Lecturer.aim(a)
		var status := "%d / %d" % [m.stage,m.goal]
		var active: bool = m.move=="lesson" and a.telegraph>0.0
		if active:
			status += "   ·   %.1f s" % a.telegraph
		_ui.draw_rect(Rect2(28,116,330,44),INK)
		_label(status,Vector2(34,144),21,GOLD if active else MINT,187)
		for j in int(m.goal):
			var start := Vector2(246+22*j,145)
			_ui.draw_line(start,start+Vector2(7,-16),MINT if j<m.stage else Color("6e6e78"),4.0,true)
		if active:
			var fill := clampf(a.telegraph/maxf(m.wind,0.001),0.0,1.0)
			_ui.draw_rect(Rect2(31,154,324*fill,4),Color("ff7457") if fill<0.3 else GOLD)
			if a.age<m.desk_until:
				_optional_meter(size,Loc.t("Chalk paused. Answer now!"),0.0)
				var remaining := clampf((m.desk_until-a.age)/d.Boss.Lecturer.DESK_PAUSE,0.0,1.0)
				var edge := Vector2(31,208 if size.x>=1370 else 268)
				_ui.draw_rect(Rect2(edge,Vector2(324*remaining,3)),MINT)
			elif a.telegraph>1.0 and d.Boss.Lecturer.desk_offer(a) and not d.drawing() and not d.yard.caster.charged():
				_optional_meter(size,Loc.t("Hit the books with an Animation Bolt to pause the lesson."),0.0)
	elif not d.active.is_empty() and d.active[0].cid=="living_bell":
		var bell: Creature = d.active[0]
		if _story_bell():
			_bell_meter(bell)
		point = bell.brain.call("striker") if bell.brain and bell.brain.has_method("striker") else bell.part_target("clapper")
	elif _double():
		var a := _double()
		point = d.Boss.Prism.aim(a)
		_double_meter(a)
	elif not d.active.is_empty() and d.active[0].cid == "wandering_echo":
		point = d.active[0].pos()
	elif not d.active.is_empty() and d.active[0].cid == "alchemy_toad":
		point = d.active[0].part_target("head")
	elif _mother():
		var a := _mother()
		var m := a.memory
		point = d.Boss.Mother.aim(a)
		var exposed: bool = d.Boss.Mother.opening(a) and a.age >= m.guard_until
		var status := "%d / %d" % [m.stage,m.goal]
		if exposed and m.open_until>a.age and m.pane<2:
			status += "    ·    %.1f s" % (m.open_until-a.age)
		_ui.draw_rect(Rect2(28,116,207,42),INK)
		_label(status,Vector2(37,145),22,GOLD if exposed else MINT,189)
		for i in 2:
			var at := Vector2(252+i*26,137)
			var tint := GOLD if i<m.pane else Color("41536b")
			_ui.draw_colored_polygon([at+Vector2.UP*10,at+Vector2.RIGHT*7,at+Vector2.DOWN*10,at+Vector2.LEFT*7],tint)
		if not m.shade.is_empty() and a.age<m.shade.until:
			var tip := Loc.t("Awaken the bones with a Necromancy Bolt.") if m.shade.serial==0 else Loc.t("Necromancy")
			_ui.draw_rect(Rect2(28,161,330,34),INK)
			_label(tip,Vector2(33,184),17,MINT,262)
			_label("%.1f s" % (m.shade.until-a.age),Vector2(296,184),17,GOLD,59)
	elif _whale():
		var a := _whale()
		var m := a.memory
		point = d.Boss.Whale.aim(a)
		var status := "%d / %d" % [m.hits,m.goal]
		var exposed: bool = m.mode=="breach" and m.pools.size()==1 and not m.scored
		if exposed and is_finite(m.up_until):
			status += "    ·    %.1f s" % maxf(0,m.up_until-a.age)
		_ui.draw_rect(Rect2(28,116,207,42),INK)
		_label(status,Vector2(37,145),22,GOLD if exposed else MINT,189)
		for i in m.pools.size():
			var p := Vector2(258+i*27,137)
			_ui.draw_circle(p,9,INK)
			_ui.draw_arc(p,7,0,TAU,24,GOLD if m.pools.size()==1 else MINT,2.0,true)
		if not danger and shower.is_empty():
			if not m.sand.is_empty() and (m.mode in ["dive","swim"] or not m.scored):
				_optional_meter(size,Loc.t("Time")+"   ×2",float(m.rise_at)-a.age if m.mode=="surface" else 0.0)
			elif _time_clue(a):
				_optional_meter(size,Loc.t("A Time Bolt on the last pool slows one rise."),0.0)
	elif _atlas():
		var a := _atlas()
		var m := a.memory
		var open: bool = m.stage == 1 or m.burn_until > a.age
		point = d.Boss.Atlas.cover(a) if open else d.Boss.Atlas.ribbon(a)
		if d.Boss.Atlas.folded(a):
			point = m.fold.seam()
		var status := "%d / %d" % [m.hits,m.goal]
		if m.stage == 1 and not m.wear:
			status += "    ·    %.1f s" % maxf(0.0,m.jam_until-a.age)
		_ui.draw_rect(Rect2(28,116,207,42),INK)
		_label(status,Vector2(37,145),22,GOLD if open else MINT,189)
		_nature_meter(a,size)
	elif _root_lesson():
		point = _root_lesson().focus()
	elif _snake_coach != null:
		if not d.drawing() and _snake_coach.draw_head(_ui, size, String(_lesson.get("school", ""))):
			return
		point = _snake_coach.point
	elif not d.active.is_empty() and d.active[0].cid == "rune_snake":
		point = d.active[0].part_target(d.active[0].memory.head)
	elif _storm():
		_sky_meter(_storm())
		if _storm().memory.hungry:
			point = _storm().pos()
	elif _mirror():
		var mirror := _mirror()
		if mirror.age < float(mirror.memory.get("facet_frost_until",-1.0)):
			_sky_meter(mirror)
		point = mirror.pos()
	elif d.visitors:
		var i := 0
		for a in d.visitors.actors:
			var origin := Vector2(28.0,116.0+i*40.0)
			_ui.draw_rect(Rect2(origin,Vector2(226,38)),INK)
			_label(Loc.t(a.label),origin+Vector2(4,22),17,WHITE,218)
			_ui.draw_rect(Rect2(origin+Vector2(8,29),Vector2(210*clampf(a.hp/a.maximum,0,1),4)),MINT if i==0 else Color("ee9bca"))
			i += 1
	elif _boss():
		var a := _boss()
		var m := a.memory
		var status := "%d / %d" % [m.heart_hits,m.heart_goal]
		if m.stage==0:
			var gap := INF
			for anchor: Node3D in m.anchors:
				var dist := anchor.global_position.distance_to(d.player())
				if dist<gap:
					gap = dist
					point = anchor.global_position
		else:
			point = a.part_target("heart")
			var until: float = m.thirst_until if m.stage==1 else m.regrow_until
			status += "     ·     %.1f s" % maxf(0,until-a.age)
		if m.has("pod") and (m.pod.airborne or m.pod.blocking):
			point = m.pod.focus()
		_ui.draw_rect(Rect2(28,116,207,42),INK)
		_label(status,Vector2(37,145),22,MINT,189)
		for j in m.heart_goal:
			var center := Vector2(256+32*j,137)
			var fill := Color("ff755f") if j<m.heart_hits else Color("705966")
			_ui.draw_colored_polygon([center+Vector2(-11,-5),center+Vector2(-6,-10),center+Vector2(0,-5),center+Vector2(6,-10),center+Vector2(11,-5),center+Vector2(0,9)],fill)
	if point.is_finite() and not d.drawing():
		_pointer(point,size)


func _pointer(point: Vector3, size: Vector2) -> void:
	var cam: Camera3D = d.yard.magister
	var where := cam.unproject_position(point)
	var mid := size*0.5
	var delta := where-mid
	var behind := cam.is_position_behind(point)
	if behind:
		delta = -delta
	var tip := where+Vector2.UP*(26.0+3.0*sin(d.clock*5))
	var direction := Vector2.DOWN
	if behind or not Rect2(Vector2(32,64),size-Vector2(64,180)).has_point(tip):
		direction = delta.normalized() if delta.length()>0.01 else Vector2.LEFT
		tip = mid+direction*minf((mid.x-34)/maxf(0.01,absf(direction.x)),(mid.y-124)/maxf(0.01,absf(direction.y)))
	var base := tip-direction*11
	var side := direction.orthogonal()*10
	for width in [7,3]:
		_ui.draw_polyline([base-side,tip,base+side],INK if width==7 else GOLD,width,true)


func _storm() -> Creature:
	if d.active.is_empty() or not d.active[0].memory.get("storm",false):
		return null
	# During a split, point at a live eye rather than an already cleared twin.
	for cell: Creature in d.active:
		if cell.memory.hungry and cell.age >= cell.memory.recover_until:
			return cell
	for cell: Creature in d.active:
		if Weather.altitude(cell)!="":
			return cell
	return d.active[0]


func _mirror() -> Creature:
	if d.yard.name!="Observatory":
		return null
	var best: Creature
	var priority := -INF
	for a: Creature in d.active:
		if a.cid!="mirror_shard":
			continue
		var aim: float = d.aim().dot(d.hand().direction_to(a.pos()))
		if a.age<float(a.memory.get("facet_frost_until",-1.0)) or a.memory.get("cracked",false):
			aim += 0.7
		if aim>priority:
			priority = aim
			best = a
	return best


func _sky_meter(a: Creature) -> void:
	var m := a.memory
	var p := Vector2(28,117)
	_ui.draw_rect(Rect2(p,Vector2(330,55)),INK)
	if m.get("storm",false):
		var charges := int(m.charges)
		var progress := clampf((a.age-float(m.fed))/maxf(0.1,float(m.fast_s)),0,1)
		var tint := MINT if m.hungry else Color("bbcaff")
		if m.hungry:
			progress = clampf((float(m.cool_until)-a.age)/(float(a.cfg.interval)*(1.0 if m.hard else 2.0)),0,1)
			_label("%.1f s" % maxf(0.0,float(m.cool_until)-a.age),p+Vector2(181,28),18,MINT,64)
		_label("%d  /  %d" % [m.breaks,m.break_goal],p+Vector2(6,28),22,WHITE,78)
		for i in m.break_goal:
			var x: float = 96.0+24*i
			_ui.draw_colored_polygon([p+Vector2(x,8),p+Vector2(x+7,18),p+Vector2(x,28),p+Vector2(x-7,18)],MINT if i<m.breaks else Color("465575"))
		_ui.draw_colored_polygon([p+Vector2(255,8),p+Vector2(246,22),p+Vector2(254,22),p+Vector2(250,32),p+Vector2(267,16),p+Vector2(258,16),p+Vector2(264,8)], GOLD)
		_label(str(charges),p+Vector2(263,28),21,GOLD,48)
		_ui.draw_rect(Rect2(p+Vector2(12,40),Vector2(306,5)),Color("39435f"))
		if a.age>=m.recover_until:
			_ui.draw_rect(Rect2(p+Vector2(12,40),Vector2(306*progress,5)),tint)
			_altitude_choices(a)
	else:
		var cold := maxf(0.0,float(m.get("facet_frost_until",-1.0))-a.age)
		_label(Loc.t("Ice")+"   %.1f s" % cold,p+Vector2(2,29),20,MINT,326)
		_ui.draw_rect(Rect2(p+Vector2(12,40),Vector2(306*cold/4.0,5)),MINT)


## Put optional tactics below the meter. The main coach still offers
## Ice and steam, and the centre of the screen belongs to attack tells.
func _altitude_choices(a: Creature) -> void:
	var m := a.memory
	var mode := Weather.altitude(a)
	var p := Vector2(28,177)
	if _ui.size.x<1370:
		# The centre alert drops below the title on small windows.
		p.y = 224
	if mode!="":
		var tip := Loc.t(mode.capitalize())+"    %.1f s" % (float(m.altitude_until)-a.age)
		_ui.draw_rect(Rect2(p,Vector2(205,34)),INK)
		_label(tip,p+Vector2(5,23),17,Weather.CloudArt.LILAC,195)
		return
	if m.hungry or m.charges>0 or a.telegraph>0 or d.drawing() or d.yard.caster.charged():
		return
	for school: String in ["gravity","levitation"]:
		_ui.draw_rect(Rect2(p,Vector2(330,48)),INK)
		var pts := icon_line(GlyphBank.canonical_path(d.glyph(school)))
		for i in pts.size():
			pts[i] = p+Vector2(24,24)+pts[i]*0.70
		_ui.draw_polyline(pts,Weather.CloudArt.LILAC,2.7,true)
		_ui.draw_circle(pts[0],3.0,GOLD)
		var text := altitude_tip(school)
		var px := 17
		while px>12 and _font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,271,px).y>44.0:
			px -= 1
		_ui.draw_multiline_string(_font,p+Vector2(49,20),text,HORIZONTAL_ALIGNMENT_LEFT,271,px,2,WHITE)
		p.y += 50


func _live_pause(ci: CasterInput) -> void:
	if not ci.drawing or ci.stroke==null or ci.stroke.size()<2:
		return
	var second: bool = d.caster.part>0
	var wait := ci.stroke_time()-ci.stroke.times[-1]
	var beam: bool = _lesson.get("beam",false)
	var progress := wait/Tuning.f("casting.beam_hold_s" if beam else "casting.comma_pause_s")
	_hold_ring(ci.pen+Vector2(20,-20),1.0 if second else progress)
