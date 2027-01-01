extends CanvasLayer
## Trial-only cues. Glyph examples come straight from the recognizer bank.
const GOLD := Color("eace94")
const INK := Color("10182dee")
const WHITE := Color("ffefd3")
const MINT := Color("90dccc")
const Weather := preload("res://scripts/creatures/storm_boss.gd")
var d
var _ui: Control
var _font: Font
var _text := {}
var _glyphs := {}
const AtlasCoach := preload("res://scripts/creatures/atlas_coach.gd")
const Clue := preload("res://scripts/creatures/boss_clue.gd")
const Advice := preload("res://scripts/creatures/boss_advice.gd")
const Pot := preload("res://scripts/creatures/pot_guidance.gd")
## What the live Pot strip painted, including the chevrons in screen space.
var pot_tip := {}
var _pot_route := Pot.new()
var _snake_coach: AtlasCoach
var _lesson := {}
var _beat := 0.0
var _mantle_stroke: Stroke
var _mantle_stop := Vector2.ZERO
var _mantle_size := 0.0
var _mantle_time := 0.0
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
var _flash_mesh: SphereMesh
var _spark_mesh: BoxMesh
var _pigment: Color
## Every line painted in the last frame, in order. Tests and probes count the words a player is asked to read.
var on_screen: PackedStringArray = []
const Ending := preload("res://scripts/creatures/trial_ending.gd")
var ending: Ending               # the page a room ends with (docs/tech/stage_ending.md)
var room_name := ""              # what this room was called while it was being fought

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


func _physics_process(dt: float) -> void:
	if _story_pot() and not d.guide.asking:
		var tree := _boss()
		var ci: CasterInput = d.yard.caster
		var moving: bool = (ci.keys.w != ci.keys.s or ci.keys.a != ci.keys.d) if ci.human else not ci.move_axis.is_zero_approx()
		var route: bool = not d.clue.step.get("via",[]).is_empty() and not tree.memory.snare \
			and tree.age >= float(tree.memory.drag_until) and ci.holds.is_empty()
		_pot_route.track(d.clock,d.player(),route,moving)
	# The course adds its metadata after this view has entered the tree.
	# The coach traces cover in the physics tick, never during canvas draw.
	if _snake_coach != null:
		_snake_coach.update()
	# Is the weak place behind a shelf or a pillar? Then it gets the mark it would have off the screen.
	_look_in -= dt
	if _look_in <= 0.0 and d.has_meta("course_step") and not d.finished and not d.active.is_empty():
		_look_in = float(_view_cfg.cover_check_s.value)
		var point := _focus()
		var hit: Dictionary = d.projectiles.raycast(d.yard.magister.global_position,point) if point.is_finite() else {}
		var behind := not hit.is_empty() and hit.get("actor") == null \
			and Vector3(hit.position).distance_to(point) > float(_view_cfg.cover_gap_m.value)
		_covered = _covered+1 if behind else 0


func _process(dt: float) -> void:
	_ui.queue_redraw()
	if d.has_meta("course_step") and not d.finished:
		if _snake_coach == null and d.get_meta("story_beat", -1) == AtlasCoach.STORY_BEAT:
			_snake_coach = AtlasCoach.attach(d) as AtlasCoach
	_beat += dt
	var plan := _shown()
	if plan != _lesson:
		_beat = 0.0
		_lesson = plan
	if d.finished:
		if ending == null:
			ending = Ending.new()
			ending.d = d
			ending.view = self
			add_child(ending)
	if d.has_effect("ink") or _ink_left > 0.0:
		_show_ink()
	_ward.visible = d.warded()
	if _ward.visible:
		_ward.global_position = d.player() + d.aim() * 0.85
		_ward.global_basis = Basis(Quaternion(Vector3.UP, d.aim().normalized()))


## The puzzle, the tutorial and the first story boss show a step. Other fights wait to be asked.
func _shown() -> Dictionary:
	if d.guide.asking:
		return _guide()
	if d.mystery and not _combat_first():
		return _lesson if d.drawing() or d.yard.caster.charged() else _guide()
	if _story_pot() and not d.guide.calm() and not d.drawing():
		return Pot.plan(d.clue.step,_boss().memory,_pot_route.hop)
	return d.guide.plan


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
	on_screen.append(s)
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


func _mantle_card(right: float, height: float) -> void:
	var top := Vector2(right-256,height)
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
const SHOCK_HOLD := 0.75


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


func _icon(school: String, origin: Vector2, k := 1.0, named := true) -> void:
	if not _glyphs.has(school):
		var path := GlyphShapes.build(d.glyph(school)) if d.has_meta("course_step") else GlyphBank.canonical_path(d.glyph(school))
		if path.is_empty():
			return
		_glyphs[school] = icon_line(path)
		_school_colors[school] = Wizard.school_color(school).lightened(0.27)
	var line: PackedVector2Array = _glyphs[school]
	_ui.draw_set_transform(origin,0.0,Vector2.ONE*k)
	var chain: bool = _lesson.get("combo",false)
	var second: bool = chain and school==_lesson.get("payload","water")
	var active: bool = _lesson.get("school","") == school or second
	if active:
		if _lesson.get("nova",false):
			_ui.draw_set_transform(origin,0.0,Vector2.ONE*k*0.82)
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
	if not named:
		return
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
func _instruction(size: Vector2, goal: String, action: String, hot: bool) -> Rect2:
	if goal.is_empty() and action.is_empty():
		return Rect2(size.x*0.5,size.y-49.0,0,0)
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
	return panel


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


func _paint() -> void:
	on_screen.clear()
	pot_tip = {}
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
	if not d.finished:
		room_name = title.get_slice("  ×",0)
	elif ending != null and not d.guide.asking:
		on_screen.append_array(ending.on_screen)
		return
	var fight: bool = not d.mystery or _combat_first()
	if d.guide.asking:
		_answer_page(size,title)
		return
	if fight and not d.finished and (course or d.challenge):
		_fight_ui(size,title)
		return
	var keys := ""
	if course or d.challenge:
		_chapter_ui(size,title)
	else:
		_ui.draw_rect(Rect2(top, Vector2(330,86)), INK)
		_ui.draw_rect(Rect2(top, Vector2(3,86)), GOLD)
		_label(heading,top+Vector2(12,29),19,GOLD,306)
		_label(title,top+Vector2(12,65),28,WHITE,306)
		keys = "Tab   ·   %s      PgUp / PgDn   ·   %s / %s      Home   ·   %s      B   ·   %s" % [word("Bestiary"),word("Previous"),word("Next"),word("Retry"),word("Return")]
	if keys != "" and not d.finished:
		_label(keys,Vector2(28,size.y-28),18,WHITE,size.x-56)
	if not fight and not d.finished:
		_puzzle_ui(size)
	_ward_bar(size)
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
	preload("res://scripts/duel/pairs/acoustic_lens.gd").once(voice)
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
	"The rod is awake. The dial is not.",
	"A mirror shard is guarding the last lens.",
	"The storm in the jar sleeps until moonlight finds it.",
	"Listen. The storm is repeating our spells.",
	"The missing letter weighs as much as the wall.",
	"The letters stir. One line has fangs.",
	"The keeper is trapped between two pages.",
	"Stars spill from the torn map.",
	"The atlas is writing you into its next page.",
	"The bird wants to fly home. Most of it is missing.",
	"Something is drinking the light from your wand.",
	"A buried sluice stands between you and the first letter.",
	"Even the last lantern has a shadow.",
	"Seal the pools. The whale must surface to sing.",
	"A sealed letter sleeps behind the eye. The moth has the key.",
	"The ink is alive. Finish each glyph before the moth feeds.",
	"The silk archive has gone dark.",
	"The Mother stole the last lamp. Put it out to break her hold.",
	"Three hearts beat. Only one of them is there.",
	"The hall remembers every spell. Listen for the echo.",
	"The bells rang before the clock stopped. Undo their song.",
	"The toad swallowed the missing hour. Watch the jar.",
	"The double will copy three spells. Break its rhythm.",
	"Every pipe has its own bell. Only one pair agrees.",
	"The bell can erase a spell as you draw it.",
	"The quill is thirsty. Its page stays white.",
	"The teacher is gone. His last lesson lives on in the chalk."
]

## What a fight past the first chapter opens on where its STORY line told the player what to cast or how: story alone.
const OPENINGS := {
	10: "The storm is repeating our spells.",
	20: "Under the ink, something enormous is singing.",
	22: "The ink is alive, and the moth is hungry.",
	24: "The Mother of Moths stole the last lamp.",
	26: "The hall remembers every spell.",
	28: "The toad swallowed the missing hour.",
	29: "Your reflection has learned to hold a wand.",
	31: "Every time the bell rings, a word goes missing.",
}


static func story(beat: int) -> String:
	return OPENINGS.get(beat,STORY[beat])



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


func _story_pot() -> bool:
	var a := _boss()
	return a != null and d.Boss.Green.story(a)


func _pot_walk() -> Vector2:
	return Pot.direction(d.clue.step.get("via",[]),d.player(),d.yard.magister.global_basis.x)


func _nature_lane(a: Creature) -> bool:
	var m := a.memory
	return m.page=="fire" and (m.next=="floor_page" or d.Boss.Atlas.lava(a))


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
	var Storm := preload("res://scripts/creatures/storm_boss.gd")
	if pending != null and Storm.Acts.act(a) == Storm.Acts.EYE and not (open and Storm.Acts.on(a)):
		# Ice never feeds the storm. A primed ordinary spell will feed it
		# even at zero sparks. Steam is only safe during an opening.
		if "ice" in [pending.subject,pending.payload]:
			return {"goal":Loc.t("Fire Ice now. It won't feed the cloud."),"school":"ice","bolt":true}
		if not open and a.age>=m.recover_until and Weather.steers(pending) and Weather.altitude(a)!=pending.subject:
			return {"goal":altitude_tip(pending.subject),"school":pending.subject,"bolt":true}
		if not open or not ("fire" in [pending.subject,pending.payload] and "water" in [pending.subject,pending.payload]):
			return {"goal":Loc.t("Aim away from the cloud. This spell feeds it."),"discharge":true}
	return Clue.shown(Storm.Acts.next(a))


func _story_bell() -> Creature:
	if d.get_meta("story_beat",-1)==31 and not d.active.is_empty() and d.active[0].cid=="living_bell":
		return d.active[0]
	return null


## A campaign puzzle that asks: it has its own card and sign (puzzles/riddle_card.gd), and guides only when asked.
func _riddle() -> bool:
	return d.mystery != null and d.mystery.has_method("ask")


func _guide() -> Dictionary:
	if d.mystery and not _combat_first():
		return d.mystery.lesson()
	# What the fight's own state says comes next (boss_clue.gd). Nothing below may say it a second time.
	if _storm():   # (a charged spell he holds may be one that feeds it)
		return storm_plan(_storm(),d.caster.charge.ev.spec if d.yard.caster.charged() else null)
	if _story_pot():
		return Pot.plan(Clue.next(d),_boss().memory,_pot_route.hop)
	var told: Dictionary = d.clue.plan()
	if not told.is_empty():
		return told
	var advice := Advice.current(d)
	if not advice.is_empty():
		return advice.plan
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
	if _mirror():
		var a := _mirror()
		if a.age<float(a.memory.get("facet_frost_until",-1.0)) or a.memory.get("cracked",false):
			return {"goal":Loc.t("Break the mirror with an Earth Bolt."),"school":"earth","bolt":true}
		return {"goal":Loc.t("Frost a mirror with Ice to stop reflections."),"school":"ice","bolt":true}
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
		return Loc.t("Roots stunned")
	if d.warded() or d.has_effect("silence") or d.yard.caster.charged() or d.drawing() \
			or not d.caster.symbols.has(d.glyph("lightning")) or a.age<float(m.get("spark_ready",0.0)):
		return ""
	var danger: bool = m.snare or m.drag_until>a.age
	if not danger and m.lifted>=0 and m.thirst_until-a.age<1.5:
		var socket: Area3D = m.anchors[m.lifted]
		danger = socket.global_position.slide(Vector3.UP).distance_to(d.player().slide(Vector3.UP))<1.35
	return Loc.t("Move or hit a root with a Lightning Bolt!") if danger else ""


## What the story tells once this room is won ("" for most rooms). The ending's page says it.
func closing() -> String:
	const TOLD := {
		3: "The trail runs under the library, straight to the greenhouse.",
		6: "The ink clears. A single seed falls into your hand.",
		7: "The dial points to a pair of moving mirrors.",
		9: "A note from the keeper. Let the storm go hungry.",
		10: "The storm clears. A rune glows inside the empty jar.",
		15: "The keeper steps out. A whale sings beneath the ink.",
		20: "A golden letter floats free. A moth steals it.",
		24: "The silk parts. Beyond the lamps, you hear the tick of a clock.",
		29: "At midnight a forgotten voice calls from the lecture hall.",
		33: "The chalk falls silent. The head of the Academy is waiting.",
	}
	var beat: int = d.get_meta("story_beat",-1)
	if beat >= 0 and beat < 33 and d.get_meta("course_end",34) == beat + 1:
		return Loc.t("The last blank page fills with ink. The Rector awaits.")
	if TOLD.has(beat):
		return Loc.t(TOLD[beat])
	if d.has_meta("night_watch") and d.activity=="night_flock":
		return Loc.t("The map leads to the greenhouse. Press Shift + F5 in the courtyard.")
	if d.has_meta("ink_seminar") and d.activity=="koi_whale":
		return Loc.t("Three golden koi swim back into the stars.")
	if d.has_meta("sky_seminar") and d.activity=="sky_kite":
		return Loc.t("Lio catches the kite. Its tail still crackles.")
	return ""


## The story line and the target of a puzzle room. How a finished one is shown: trial_ending.gd.
func _chapter_ui(size: Vector2, title: String) -> void:
	if d.finished:
		return
	var beat: int = d.get_meta("story_beat",-1)
	var line := ""
	if beat >= 0 and d.clock < 8.0:
		line = Loc.t(story(beat))
	if d.has_meta("night_watch"):
		if d.activity=="night_flock" and d.mystery.completed>=0.0:
			line = closing()
		elif d.clock<6.5:
			line = Loc.t(d.get_meta("night_watch"))
	elif d.has_meta("ink_seminar") and d.clock<6.5:
		line = Loc.t(d.get_meta("ink_seminar"))
	elif d.has_meta("sky_seminar") and d.clock<6.5:
		line = Loc.t(d.get_meta("sky_seminar"))
	if line != "" and not (_riddle() and d.mystery.teaches()):
		# Where a task panel already stands at the bottom the opening goes to the top.
		var fade := clampf(minf(d.clock,8.0-d.clock)/0.35,0.0,1.0)
		_band(size,size.y*0.035 if not _lesson.is_empty() else _band_y(size),title,line,fade)
	var point := Vector3.INF
	if d.mystery and d.mystery.completed < 0 and not _combat_first():
		point = d.mystery.focus()
		if _riddle() and not d.mystery.revealed():
			point = Vector3.INF
	if point.is_finite() and not d.drawing():
		_pointer(point,size)
	var lecturer := _lecturer()
	if lecturer and lecturer.age < float(lecturer.memory.get("desk_until",-1.0)):
		var left := float(lecturer.memory.desk_until)-lecturer.age
		var fraction := clampf(left/d.Boss.Lecturer.DESK_PAUSE,0.0,1.0)
		_ui.draw_rect(Rect2(Vector2(size.x*0.38,size.y*0.16),Vector2(size.x*0.24*fraction,3)),MINT)


## What threatens the player this moment, in words. Only the answer page says it: in the fight the creature says it.
func _alert() -> String:
	var line := ""
	if d.challenge and d.challenge.warning() != "":
		line = Loc.t(d.challenge.warning())
	if _lecturer():
		var lecturer := _lecturer()
		var m := lecturer.memory
		if lecturer.age < float(m.get("desk_until",-1.0)):
			return Loc.t("Chalk paused. Answer now!")
		if lecturer.telegraph > 1.0 and d.Boss.Lecturer.desk_offer(lecturer) and not d.drawing() and not d.yard.caster.charged():
			return Loc.t("Hit the books with an Animation Bolt to pause the lesson.")
		if m.move in ["last_chalk","last_flight"]:
			line = Loc.t("Dodge the spell")
		elif m.move in ["red_correction","eraser_clap","easel_ram","pointer_rap","chalk_stub"]:
			line = Loc.t("Move out of the path of your own spells.") if m.move=="red_correction" else Loc.t("Step aside!")
	elif _story_bell():
		var bell := _story_bell()
		var m := bell.memory
		if bell.age-float(m.get("erased_at",-5.0))<1.15:
			line = Loc.t("The ring erased your stroke. Draw again now.")
		elif m.get("bell_wave",false):
			line = Loc.t("Let the wave pass before drawing.")
		elif bell.moves.busy() and bell.moves.cur.id=="ring" and bell.moves.cur.phase=="tell":
			line = Loc.t("Release before the bell rings!") if d.drawing() else Loc.t("Let the wave pass before drawing.")
		elif bell.age<float(m.get("bronze_until",-1.0)):
			line = Loc.t("You hit bronze. Aim below the rim.")
	elif not d.active.is_empty() and d.active[0].cid=="living_bell" and d.active[0].memory.get("state","") in ["ring_tell","toll","creak"]:
		line = Loc.t("Release before the bell rings!")
	if _double():
		var a := _double()
		if not a.memory.returns.is_empty() or (d.Boss.Prism.in_window(a) and a.memory.cursor < a.memory.phrase.size()):
			line = Loc.t("Move out of the path of your own spells.")
		elif line.is_empty():
			line = _resonance_hint(a)
	if _storm():
		for a: Creature in d.active:
			var move: String = a.memory.get("storm_move","")
			if float(a.memory.get("inhale_until",-1.0))>a.age:
				line = Loc.t("The storm pulls you in! Move back.")
				break
			if move!="" and a.telegraph>0.0:
				match move:
					"storm_bolt","chain_storm": line = Loc.t("Dodge the lightning!")
					"hail_return": line = Loc.t("Hail! Ward or sidestep.")
					"downdraft":
						line = Loc.t("Get clear of the downdraft!")
						if a.memory.heavy_rain:
							line += "   ×1.3"
					"inhale": line = Loc.t("The storm pulls you in! Move back.")
				break
	if _whale():
		var shower := _rain_hint(_whale())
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
		elif not shower.is_empty():
			line = shower.line
	if _atlas():
		var m := _atlas().memory
		if d.Boss.Atlas.folded(_atlas()):
			line = Loc.t("The folded page blocks your shots. Leave the hot strip!")
		elif m.move == "floor_page" or m.floor_until > _atlas().age:
			if d.Boss.Atlas.moss_at(_atlas(),d.player()) and (m.move=="floor_page" or float(m.moss.until)-_atlas().age>0.38):
				line = Loc.t("Nature makes one lava strip safe for up to 2 s.")
			else:
				line = Loc.t("Stay on the stone bridge!") if m.page == "earth" else Loc.t("Step off the glowing page!")
	if _boss():
		var move: String = _boss().memory.get("phase_move","")
		if move=="thorn_volley":
			line = Loc.t("Thorns! Ward or sidestep.")
		elif d.Boss.Green.in_lane(_boss()):   # (said only while a lane that will strike glows under him)
			line = Loc.t("Roots! Leave the glowing lane.")
		else:
			var hint := _sap_hint(_boss())
			if not hint.is_empty():
				line = hint
	return line


## A second way to play this moment, for the answer page.
func _tip() -> String:
	if d.mystery or d.finished:
		return ""
	if d.guide.asking and (not d.clue.plan().is_empty() or not Advice.current(d).is_empty()):
		return ""
	if _whale() and _time_clue(_whale()):
		return Loc.t("A Time Bolt on the last pool slows one rise.")
	if _atlas() and not d.Boss.Atlas.folded(_atlas()):
		if _nature_lane(_atlas()):
			return Loc.t("Nature makes one lava strip safe for up to 2 s.")
		if _atlas().memory.stage == 0:
			return Loc.t("Nature pins the bookmark for 1.5 s.")
	if _storm() and not _storm().memory.hungry and _storm().memory.charges <= 0:
		return altitude_tip("levitation")
	return ""


## The place that is weak now: where the edge mark points when the creature is out of sight, and what the answer page rings.
func _focus() -> Vector3:
	var advice := Advice.current(d)
	if not advice.is_empty():
		return advice.at
	if d.activity=="night_flock" and d.mystery and not d.active.is_empty():
		return d.mystery.focus()
	if _lecturer():
		return d.Boss.Lecturer.aim(_lecturer())
	if d.active.is_empty():
		return Vector3.INF
	var a: Creature = d.active[0]
	if d.clue.focus().is_finite():
		return d.clue.focus()
	if a.cid=="living_bell":
		return a.brain.call("striker") if a.brain and a.brain.has_method("striker") else a.part_target("clapper")
	if _double():
		return d.Boss.Prism.aim(_double())
	if a.cid == "alchemy_toad":
		return a.part_target("head")
	if _mother():
		return d.Boss.Mother.aim(_mother())
	if _whale():
		return d.Boss.Whale.aim(_whale())
	if _atlas():
		if d.Boss.Atlas.folded(a):
			return a.memory.fold.seam()
		return d.Boss.Atlas.cover(a) if a.memory.stage == 1 or a.memory.burn_until > a.age else d.Boss.Atlas.ribbon(a)
	if _root_lesson():
		return _root_lesson().focus()
	if _snake_coach != null:
		return _snake_coach.point
	if a.cid == "rune_snake":
		return a.part_target(a.memory.head)
	if _storm():
		return _storm().pos()
	if _mirror():
		return _mirror().pos()
	return a.pos()


## Rounds of a boss that its body cannot show: how many are done and how many there are. (0,0) for everything else.
## (The Forgotten Lecturer counts his own on the frame of the board.)
func _rounds() -> Vector2i:
	if _double():
		return Vector2i(_double().memory.stage,_double().memory.goal)
	if _mother():
		return Vector2i(_mother().memory.stage,_mother().memory.goal)
	if _whale():
		return Vector2i(_whale().memory.hits,_whale().memory.goal)
	if _atlas():
		return Vector2i(_atlas().memory.hits,_atlas().memory.goal)
	if _storm():
		return Vector2i(_storm().memory.breaks,_storm().memory.break_goal)
	if _boss():
		return Vector2i(_boss().memory.heart_hits,_boss().memory.heart_goal)
	return Vector2i.ZERO


## A row of small lozenges in the corner, no words and no numbers.
func _draw_rounds() -> void:
	var rounds := _rounds()
	for i in rounds.y:
		var p := Vector2(40+i*26,40)
		for r: float in [10.0,7.0]:
			_ui.draw_colored_polygon([p+Vector2.UP*r,p+Vector2.RIGHT*r*0.75,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.75],
				INK if r>7.0 else (GOLD if i<rounds.x else Color("465575")))


## Campaign combat. Only the first boss adds its current action below the round diamonds.
func _fight_ui(size: Vector2, title: String) -> void:
	var guide: TrialGuide = d.guide
	if guide.wait == TrialGuide.CARD:
		_card(size,title)
		return
	if guide.wait == TrialGuide.STORY:
		_opening(size,title,guide)
		return
	_draw_rounds()
	if d.status_answer and d.status_until > d.clock:
		_label(d.status,Vector2(0,size.y*0.68),20,GOLD,size.x)
	if not guide.plan.is_empty() or not guide.line.is_empty():
		_plate(size,guide)
	else:
		_plate_at = Vector2.INF
	if _story_pot() and not _lesson.is_empty() and not d.drawing() and not d.clue.step.is_empty():
		pot_tip = _pot_steady(Pot.hint(d.clue.step,_lesson,d.clue.pulls>0))
		Pot.paint(self,pot_tip,d.clue.step,size)
		if not pot_tip.move.is_zero_approx():
			return
	var point := _focus()
	if point.is_finite() and not d.drawing() and not _seen(point,size):
		_pointer(point,size)


## New words come when they have held for words_s: a plank that flies through his line does not make them flicker. And what he is
## shown stays for read_s of being seen (not while he draws, when the strip is away), whatever comes next: words that go sooner
## cannot be read. (A danger has its own sign, on the floor: none of these lines warns of one.)
var _pot_said := {}
var _pot_new := ""
var _pot_since := 0.0
var _pot_seen_s := 0.0
var _pot_last := 0.0
func _pot_steady(tip: Dictionary) -> Dictionary:
	tip.move = _pot_walk()
	var way: Dictionary = d.Boss.Green.Acts.cfg().way
	var goal := String(tip.get("goal",""))
	if d.clock < _pot_last:   # (the fight began anew)
		_pot_said = {}
	if d.clock-_pot_last < 0.25:   # (longer: the strip was away)
		_pot_seen_s += d.clock-_pot_last
	_pot_last = d.clock
	if goal != _pot_new:
		_pot_new = goal
		_pot_since = d.clock
	if _pot_said.is_empty() or goal == _pot_said.goal \
			or d.clock-_pot_since >= float(way.words_s) and _pot_seen_s >= float(way.read_s):
		if goal != _pot_said.get("goal",""):
			_pot_seen_s = 0.0
		_pot_said = tip.duplicate()
		return tip
	if not (_pot_said.move as Vector2).is_zero_approx() and not (tip.move as Vector2).is_zero_approx():
		_pot_said.move = tip.move   # (the arrow goes on showing the way as it is now)
	return _pot_said.duplicate()


func _seen(point: Vector3, size: Vector2) -> bool:
	if _covered >= int(_view_cfg.cover_checks.value):
		return false
	var cam: Camera3D = d.yard.magister
	return not cam.is_position_behind(point) and Rect2(Vector2.ZERO,size).has_point(cam.unproject_position(point))


## The scene opens: the creature's name and one line of story, low on the screen like a caption, so that the boss, its lamp
## and the room behind it stay clear. Nobody moves until it can have been read.
func _opening(size: Vector2, title: String, guide: TrialGuide) -> void:
	_band(size,_band_y(size),title,guide.story,clampf(minf(guide.since,guide.left)/0.35,0.0,1.0))


const BAND := 96.0

func _band_y(size: Vector2) -> float:
	return size.y*0.965-BAND


func _band(size: Vector2, y: float, title: String, line: String, fade: float) -> void:
	# Dark behind the words and fading to nothing at both sides: no box.
	var dark := Color(0.02,0.03,0.09,0.78*fade)
	var none := Color(dark,0.0)
	for part: Array in [[0.16,0.34,none,dark],[0.34,0.66,dark,dark],[0.66,0.84,dark,none]]:
		var x0: float = size.x*part[0]
		var x1: float = size.x*part[1]
		_ui.draw_polygon([Vector2(x0,y),Vector2(x1,y),Vector2(x1,y+BAND),Vector2(x0,y+BAND)],[part[2],part[3],part[3],part[2]])
	if title != "":
		_label(title,Vector2(0,y+34),21,Color(GOLD,fade),size.x)
	_label(line,Vector2(size.x*0.2,y+(72 if title != "" else 58)),28,Color(WHITE,fade),size.x*0.6)


## Wraps `text` in `width` from the top of the line at `p` and returns the height it took.
func _block(text: String, p: Vector2, width: float, px: int, tint: Color, centred := false) -> float:
	if text.is_empty():
		return 0.0
	on_screen.append(text)
	var align := HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
	var base := p+Vector2.DOWN*_font.get_ascent(px)
	_ui.draw_multiline_string_outline(_font,base,text,align,width,px,-1,5,Color("080c1fde"))
	_ui.draw_multiline_string(_font,base,text,align,width,px,-1,tint)
	return _font.get_multiline_string_size(text,align,width,px).y


func _tall(text: String, width: float, px: int) -> float:
	return 0.0 if text.is_empty() else _font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,width,px).y


## The glyphs of the spell on show, side by side, each drawn by the moving pen.
func _glyph_row(p: Vector2, k: float) -> void:
	_icon(_lesson.school,p,k,false)
	if _lesson.get("combo",false):
		_icon(_lesson.get("payload","water"),p+Vector2.RIGHT*66.0*k,k,false)


const PAGE_W := 440.0

## The tutorial's opening card, right of the lane: a line of story, what the creature does, the glyph to draw.
func _card(size: Vector2, title: String) -> void:
	_page_left = false
	var guide: TrialGuide = d.guide
	var how := controls(_lesson,d.yard.caster.swap_buttons,d.caster.draw_then_aim,false,false)
	_page(size,title,[guide.story if not guide.idea.is_empty() else "",guide.idea],"",how if not guide.idea.is_empty() else "",
		Loc.t("Start drawing when you are ready."),"")


## The page behind Tab: what to do now, how to draw it, what is coming at you, and the keys.
func _answer_page(size: Vector2, title: String) -> void:
	var goal := String(_lesson.get("goal",""))
	if goal.is_empty() and not d.mystery:
		goal = word(d.encounters()[d.room].lesson)
	var how := controls(_lesson,d.yard.caster.swap_buttons,d.caster.draw_then_aim,d.yard.caster.charged(),d.warded())
	var alert := _alert() if not d.mystery or _combat_first() else ""
	_page_left = _story_pot() and _covers_less_left(size)
	_page(size,title,[_tip() if alert.is_empty() else "",alert],goal,how,"",_course_keys())
	if _story_pot() and _lesson.get("release",false):
		Pot.arrows(_ui,Vector2(maxf(48,(size.x-PAGE_W-48)*0.5)+(PAGE_W+48.0 if _page_left else 0.0),size.y*0.5),_pot_walk(),MINT,INK,_beat)
		return
	var point := _focus() if not d.mystery or _combat_first() else Vector3.INF
	if _snake_coach != null and _snake_coach.draw_head(_ui,size,String(_lesson.get("school",""))):
		return
	if point.is_finite():
		_pointer(point,size)


## The page lies on the right, unless the creature stands there and the left is free: he reads what to strike and sees it too.
var _page_left := false
func _covers_less_left(size: Vector2) -> bool:
	var over := [0.0,0.0]
	for box in _creature_boxes():
		over[0] += box.intersection(Rect2(0.0,0.0,PAGE_W+96.0,size.y)).get_area()
		over[1] += box.intersection(Rect2(size.x-PAGE_W-96.0,0.0,PAGE_W+96.0,size.y)).get_area()
	return over[0] < over[1]


func _page(size: Vector2, title: String, lines: Array, goal: String, how: String, ready: String, keys: String) -> void:
	var inner := PAGE_W-48.0
	var glyph := _lesson.has("school")
	var rows := [[lines[0],19,Color("c3cbe6")],[lines[1],23,WHITE],[goal,23,WHITE],[how,18,MINT],[keys,16,Color("c3cbe6")]]
	var above := 34.0 if glyph and (lines[0] != "" or lines[1] != "") else 0.0   # (the flick of the pen goes up past the glyph)
	var height := 74.0+(128.0+above if glyph else 0.0)+(48.0 if ready != "" else 6.0)
	for row: Array in rows:
		if row[0] != "":
			height += _tall(row[0],inner,row[1])+14.0
	var at := Vector2(48.0 if _page_left else size.x-PAGE_W-48.0,maxf(20.0,(size.y-height)*0.5))
	_ui.draw_rect(Rect2(at,Vector2(PAGE_W,height)),INK)
	_ui.draw_rect(Rect2(at,Vector2(PAGE_W,height)),Color("aa894aab"),false,1.0)
	_ui.draw_rect(Rect2(at,Vector2(3,height)),GOLD)
	_label(title,at+Vector2(24,46),29,GOLD,inner)
	var y := at.y+66.0
	for i in rows.size():
		if i == 2 and glyph:
			y += above
			_glyph_row(Vector2(at.x+84.0,y+58.0),1.9)
			var name_x := 178.0+(125.0 if _lesson.get("combo",false) else 0.0)
			_block(TrialGuide.label_of(_lesson),Vector2(at.x+name_x,y+42.0),PAGE_W-name_x-16.0,24 if name_x<200.0 else 19,GOLD)
			y += 128.0
		var row: Array = rows[i]
		if row[0] != "":
			y += _block(row[0],Vector2(at.x+24.0,y),inner,row[1],row[2])+14.0
	if ready != "":
		var pulse := 0.72+0.28*sin(_beat*3.0)
		_label(ready,Vector2(at.x+24.0,y+22.0),20,Color(GOLD,pulse),inner)


func _course_keys() -> String:
	return "B   ·   %s      Home   ·   %s      Esc   ·   %s" % [Loc.t("Book"),word("Retry"),word("Return")]


var _plate_at := Vector2.INF
var _look_in := 0.0
var _covered := 0          # looks in a row that found the weak place behind something
var _plate_side := 0

## The tutorial's one place in a fight: beside the creature. A new glyph unfolds with its sentence while the world waits.
## Then only the glyph and its name stay, until it has been cast once.
func _plate(size: Vector2, guide: TrialGuide) -> void:
	var glyph := _lesson.has("school")
	var px := 21
	var width := 300.0 if guide.line != "" else 172.0
	var tall := _tall(guide.line,width-28.0,px)
	var box := Vector2(width,(78.0 if glyph else 14.0)+(tall+12.0 if tall>0.0 else 0.0))
	var boxes := _creature_boxes()
	var spot := place(boxes,box,size,_plate_side)
	_plate_side = int(spot.z)
	var goal := Vector2(spot.x,spot.y)
	# While the world waits the plate keeps still too: words do not move under the eye.
	if not _plate_at.is_finite():
		_plate_at = goal
	elif guide.wait == "":
		_plate_at = _plate_at.lerp(goal,1.0-exp(-TrialGuide.num("plate_follow_hz")*get_process_delta_time()))
	var at := _plate_at-box*0.5
	_ui.draw_rect(Rect2(at,box),Color(INK,0.86))
	_ui.draw_rect(Rect2(at,Vector2(3,box.y)),GOLD)
	if glyph:
		_glyph_row(at+Vector2(42,40),1.15)
		var x := 80.0+(74.0 if _lesson.get("combo",false) else 0.0)
		_label(TrialGuide.label_of(_lesson),at+Vector2(x,47),20,GOLD,width-x-10.0)
	if tall > 0.0:
		_block(guide.line,at+Vector2(16,78.0 if glyph else 12.0),width-28.0,px,WHITE)
	if guide.wait == TrialGuide.LESSON:
		_ui.draw_rect(Rect2(at+Vector2(3,box.y-3),Vector2((width-3.0)*clampf(guide.left/maxf(guide.span,0.01),0.0,1.0),3)),MINT)


## Screen boxes of the living creatures.
func _creature_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var cam: Camera3D = d.yard.magister
	for a: Creature in d.active:
		if a.alive and not cam.is_position_behind(a.pos()):
			out.append(_screen_box(cam,a.pos(),a.extent*0.5))
	return out


static func _screen_box(cam: Camera3D, centre: Vector3, half: Vector3) -> Rect2:
	var box := Rect2(cam.unproject_position(centre),Vector2.ZERO)
	for i in 8:
		var corner := centre+Vector3(half.x*(1 if i&1 else -1),half.y*(1 if i&2 else -1),half.z*(1 if i&4 else -1))
		if not cam.is_position_behind(corner):
			box = box.expand(cam.unproject_position(corner))
	return box


## Where a plate of `box` goes so that it lies beside the creature nearest the crosshair and covers none of them, nor the
## crosshair and the strokes drawn around it. x, y: its centre. z: the side it chose, kept while it is as good.
static func place(boxes: Array[Rect2], box: Vector2, size: Vector2, side: int) -> Vector3:
	var mid := size*0.5
	var unit := size.y/900.0
	var gap := TrialGuide.num("plate_gap_px")*unit
	var reach := TrialGuide.num("plate_reach")*size.y
	var near := Rect2(mid,Vector2.ZERO)
	var best := INF
	for b in boxes:
		var away := b.get_center().distance_to(mid)
		if away < best and away < reach*2.0:
			best = away
			near = b
	var pen := Rect2(mid-Vector2(90,70)*unit,Vector2(180,250)*unit)
	var spots: Array[Vector2] = [
		Vector2(near.end.x+gap+box.x*0.5,near.get_center().y),
		Vector2(near.position.x-gap-box.x*0.5,near.get_center().y),
		Vector2(near.get_center().x,near.position.y-gap-box.y*0.5),
		mid+Vector2(reach+box.x*0.5,0.0),
		mid-Vector2(reach+box.x*0.5,0.0)]
	var chosen := 0
	var least := INF
	for i in spots.size():
		var room := Rect2(box*0.5+Vector2.ONE*24.0,size-box-Vector2.ONE*48.0)
		spots[i] = spots[i].clamp(room.position,room.end)
		var spot := Rect2(spots[i]-box*0.5,box)
		var cost := spots[i].distance_to(mid)+0.35*spots[i].distance_to(near.get_center())
		for other in boxes:
			cost += 0.25*spot.intersection(other.grow(gap*0.5)).get_area()/unit
		cost += 0.25*spot.intersection(pen).get_area()/unit
		if i == side:
			cost -= 60.0*unit
		if cost < least:
			least = cost
			chosen = i
	return Vector3(spots[chosen].x,spots[chosen].y,chosen)


## A puzzle room has time to read: the task and the way to draw stay together at the bottom, the glyph beside them.
func _puzzle_ui(size: Vector2) -> void:
	var how := ""
	var note: String = d.status if d.status_until > d.clock else ""
	if not is_instance_valid(d.held) and not d.has_effect("silence"):
		var ci: CasterInput = d.yard.caster
		if _lesson.get("combo",false):   # (a Beam's hold has its own ring at the pen: RuneCrosshair.hold)
			_live_pause(ci)
		how = controls(_lesson, ci.swap_buttons, d.caster.draw_then_aim, ci.charged(), d.warded())
		if _lesson.get("imbue",false) and d.activity=="loom":
			_live_mantle(ci)
			var carried: bool = d.mystery.carrying()
			if not ci.drawing and not ci.charged() and carried:
				how = Loc.t("Walk up to a brazier before your flame fades.")
		if d.mystery.completed >= 0.0:
			# (solved: the room itself shows it, and the ending's page says it)
			how = ""
			note = ""
		elif _riddle() and _lesson.is_empty():
			how = ""   # (the room asks: nothing here answers before the last hint)
		elif not _lesson.is_empty() and d.status_until <= d.clock:
			note = _lesson.goal
	if is_instance_valid(d.held):
		note = word("Q  Squeeze     ·     E  Throw")
	var panel := _instruction(size, note, how, d.status_until > d.clock)
	if not _lesson.has("school") or d.mystery.completed >= 0.0:
		return
	if d.activity=="loom" and _lesson.get("imbue",false):
		_mantle_card(panel.end.x if panel.size.x>0.0 else size.x*0.5+128.0, panel.position.y-119.0)
		return
	var n := 2 if _lesson.get("combo",false) else 1
	var card := Rect2(Vector2(size.x*0.5-58.0*n,panel.position.y-119.0),Vector2(116*n,107))
	_ui.draw_rect(card,INK)
	_ui.draw_rect(Rect2(card.position+Vector2(0,105),Vector2(card.size.x,2)),GOLD)
	_icon(_lesson.school,card.position+Vector2(58,42))
	if n == 2:
		_icon(_lesson.get("payload","water"),card.position+Vector2(174,42))


func _ward_bar(size: Vector2) -> void:
	if d.finished or not (d.warded() or d.ward_strength < Tuning.f("defense.ward_durability")):
		return
	var bar := Rect2(size.x*0.5-75,size.y*0.5+56,150,5)
	_ui.draw_rect(bar, INK)
	bar.size.x *= d.ward_strength / Tuning.f("defense.ward_durability")
	_ui.draw_rect(bar, MINT)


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


func _live_pause(ci: CasterInput) -> void:
	if not ci.drawing or ci.stroke==null or ci.stroke.size()<2:
		return
	var second: bool = d.caster.part>0
	var wait := ci.stroke_time()-ci.stroke.times[-1]
	var beam: bool = _lesson.get("beam",false)
	var progress := wait/Tuning.f("casting.beam_hold_s" if beam else "casting.comma_pause_s")
	_hold_ring(ci.pen+Vector2(20,-20),1.0 if second else progress)
