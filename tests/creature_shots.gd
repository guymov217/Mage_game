extends Node
## Renders of the Academy creatures from the real trial scenes (no fakes): the same Courtyard,
## director, Jolt bodies and wand path as play. Graphical runs only:
##   SHOT_MODE=lineup|bosses|action|tour SHOT_DIR=<dir> godot --fixed-fps 30 -- --probe creature_shots
## SHOT_ONLY=<id,id> limits lineup/bosses (ids), action (ink,merge,hit,fold,tome) or tour (segments) - one Courtyard per process keeps memory low.
## lineup/bosses/action save unedited 1600x900 PNGs into SHOT_DIR (one per subject);
## tour plays a captioned encounter tour for --write-movie (SHOT_FROM/SHOT_UNTIL film one window of a segment).
## Spells are drawn through CasterInput.

const CREATURES := ["ink_drops", "foldling_crane", "foldling_frog", "foldling_box", "foldling_sheet",
		"root_lurker", "mirror_shard", "rune_snake", "star_grain", "mana_leech", "lantern_eater",
		"glyph_moth", "wandering_echo", "alchemy_toad", "living_bell"]
const BOSSES := ["pot_heart", "devouring_cloud", "open_tome", "ink_whale", "moth_mother",
		"mirror_double", "forgotten_lecturer"]

var dest := ""
var d: CreatureDirector
var cam: Camera3D
var caption: Label


func _ready() -> void:
	dest = OS.get_environment("SHOT_DIR")
	var mode := OS.get_environment("SHOT_MODE")
	if DisplayServer.get_name() == "headless" or dest == "":
		push_error("creature_shots needs a window and SHOT_DIR")
		get_tree().quit(1)
		return
	# SHOT_STEPS lets a run at a lower --fixed-fps still step the full 120 Hz physics every frame.
	var steps := OS.get_environment("SHOT_STEPS")
	if steps.is_valid_int():
		Engine.max_physics_steps_per_frame = maxi(Engine.max_physics_steps_per_frame, steps.to_int())
	# SHOT_SCALE3D renders the 3D view at a fraction of the window (the HUD stays sharp), for low memory.
	var scale3d := OS.get_environment("SHOT_SCALE3D")
	if scale3d.is_valid_float():
		get_viewport().scaling_3d_scale = scale3d.to_float()
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.position = Vector2(380, 18)
	caption.size = Vector2(840, 120)
	caption.add_theme_font_override("font", OrdanFonts.name_font())
	caption.add_theme_font_size_override("font_size", 30)
	caption.add_theme_color_override("font_color", Color("fff3d6"))
	caption.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.1))
	caption.add_theme_constant_override("outline_size", 10)
	layer.add_child(caption)
	var only := OS.get_environment("SHOT_ONLY").split(",", false)
	match mode:
		"lineup", "bosses":
			for key in (CREATURES if mode == "lineup" else BOSSES):
				if only.is_empty() or key in only:
					await _portrait(key)
		"action":
			for part in ["ink", "merge", "hit", "fold", "tome", "clear", "shot", "react"]:
				if only.is_empty() or part in only:
					await call("_action_" + part)
		"tour":
			await _tour(only)
		"tour2":
			await _tour2(only)
		_:
			push_error("unknown SHOT_MODE " + mode)
	await _close()
	get_tree().quit()


# ------------------------------------------------------------------------------------------------ helpers

func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _open(key: String, mixed := false) -> void:
	await _close()
	var cid := key if not key.begins_with("foldling_") else "foldling_crane"
	d = CreatureDirector.open(self, CreatureDirector.index_of(cid), false, mixed)
	d.yard.caster.frame_clock = true
	cam = null


func _close() -> void:
	if d != null and is_instance_valid(d.yard):
		d.yard.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
	d = null
	cam = null
	Physique.forced = ""


func _hud(on: bool) -> void:
	for layer in d.yard.find_children("*", "CanvasLayer", true, false):
		layer.visible = on


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var code := get_viewport().get_texture().get_image().save_png(dest.path_join(name + ".png"))
	if code != OK:
		push_error("unable to save " + name)
	print("shot ", name)


## The world bounds of everything visible under the creatures given.
func _bounds(list: Array) -> AABB:
	var box := AABB()
	var first := true
	for a in list:
		if not is_instance_valid(a):
			continue
		for v: VisualInstance3D in a.find_children("*", "VisualInstance3D", true, false):
			if not v.is_visible_in_tree():
				continue
			var b := v.global_transform * v.get_aabb()
			if b.size.length() <= 0.0:
				continue
			box = b if first else box.merge(b)
			first = false
	return box


## Free camera on a 3/4 front view of `box`, between the creature and the wizard.
func _frame(box: AABB, turn_deg := 32.0, rise_deg := 16.0, fill := 1.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 42.0
		d.yard.add_child(cam)
	cam.current = true
	# Wide lens for the great bosses so the camera stays inside the courtyard walls.
	cam.fov = 64.0 if box.size.length() > 6.0 else 42.0
	var center := box.get_center()
	var toward := d.player() - center
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	var dir := toward.rotated(Vector3.UP, deg_to_rad(turn_deg))
	dir = (dir * cos(deg_to_rad(rise_deg)) + Vector3.UP * sin(deg_to_rad(rise_deg))).normalized()
	var r := maxf(box.size.length() * 0.5, 0.18) * fill
	var dist := r / sin(deg_to_rad(cam.fov * 0.5)) * 0.95
	cam.near = minf(0.05, dist * 0.1)
	cam.global_position = center + dir * dist
	cam.look_at(center, Vector3.UP)


func _say(text: String) -> void:
	caption.text = text


## Aim the real magister camera at `target`, then draw `glyph` with the wand in simulation time.
func _cast(glyph: String, target: Vector3, ending := "bolt", wait_after := 0.0) -> void:
	if d.finished:
		return
	var m := d.yard.magister
	var pen := d.yard.caster
	if cam != null:
		cam.current = false
		m.current = true
	for i in 5:
		var facing := m.global_position.direction_to(target)
		m.yaw = atan2(facing.x, facing.z)
		m.pitch = clampf(asin(facing.y), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		m.place(0.0)
	var drawn: Stroke
	if glyph == "steam":
		# A mixture: water then fire in one stroke (the storm's answer).
		drawn = StrokeSynth.new(17).draw({"symbols": ["wave", "M"], "ending": ending, "noise": 0.25, "size": 0.23,
				"speed": 1.2, "comma_s": 0.55, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	else:
		drawn = StrokeSynth.new(hash(glyph + ending) & 0xffff).draw({"symbol": glyph, "ending": ending,
				"noise": 0.4, "size": 0.25, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	pen.begin(pen.wand_hand())
	var p := 1
	while pen.drawing and pen.stroke_time() < drawn.released_at:
		await get_tree().physics_frame
		while pen.drawing and p < drawn.size() and pen.stroke_time() >= drawn.times[p]:
			pen.pen_to(drawn.crosshair + drawn.points[p] - drawn.points[0])
			p += 1
	if pen.drawing:
		pen.release()
	if wait_after > 0.0:
		await _wait(wait_after)


# ------------------------------------------------------------------------------------------------ stills

func _portrait(key: String) -> void:
	await _open(key)
	_hud(false)
	# Ink drops flash pale as they rise from the spill; let those flashes (cast_fx.flash_s) fade.
	await _wait(1.6 if key == "ink_drops" else 0.6)
	if key.begins_with("foldling_") and key != "foldling_crane" and not d.active.is_empty():
		CreatureDirector.Chapter._shape(d.active[0], key)
		if key != "foldling_sheet":
			# The crane flies at its altitude; hold the AI so the folded form lands and stays put.
			d.active[0].stagger = 100.0
			await _wait(1.6)
		else:
			await _wait(0.5)
	for i in 3:
		_frame(_bounds(d.active), 30.0 if key != "foldling_sheet" else 12.0, 16.0, 1.4 if key == "foldling_box" else 1.0)
		await get_tree().process_frame
	print("portrait ", key, " active=", d.active.size(), " model=",
			d.active[0].model_id if not d.active.is_empty() else "-", " at ", d.active[0].pos() if not d.active.is_empty() else Vector3.ZERO)
	await _shot(key)


func _action_ink() -> void:
	# 1. Ink drop leaps onto the wand from the front: the stain and the dirty trail while drawing.
	await _open("ink_drops")
	d.caster.show_placeholder = false
	await _wait(0.3)
	var a: Creature = d.active[0]
	a.memory.state = "leap"
	a.memory.leap_from = d.player() + d.aim() * 2.0
	a.memory.flying_until = a.age + 1.0
	a.torso.global_position = d.hand()
	CreatureDirector.Chapter.tick(a, 1.0 / Engine.physics_ticks_per_second)
	for b: Creature in d.active:
		b.stagger = 30.0
	var target: Vector3 = d.active[0].pos()
	var m := d.yard.magister
	var facing := m.global_position.direction_to(target)
	m.yaw = atan2(facing.x, facing.z)
	m.place(0.0)
	var pen := d.yard.caster
	var drawn := StrokeSynth.new(7).draw({"symbol": "M", "ending": "bolt", "noise": 0.4, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	pen.begin(pen.wand_hand())
	var p := 1
	while pen.drawing and pen.stroke_time() < drawn.released_at * 0.85:
		await get_tree().physics_frame
		while pen.drawing and p < drawn.size() and pen.stroke_time() >= drawn.times[p]:
			pen.pen_to(drawn.crosshair + drawn.points[p] - drawn.points[0])
			p += 1
	print("ink effect=", d.has_effect("ink"), " penalty=", d.caster.ink_penalty)
	await _shot("a1_ink_wand")
	pen.cancel("probe")


func _action_merge() -> void:
	# 2. Two drops merge into a great drop.
	await _open("ink_drops")
	await _wait(0.1)
	while d.active.size() > 2:
		d.defeat(d.active.back(), false)
	var x: Creature = d.active[0]
	var y: Creature = d.active[1]
	y.torso.global_position = x.pos() + Vector3.RIGHT * 0.35
	_hud(false)
	for i in 30:
		_frame(_bounds(d.active), 25.0, 22.0, 1.6)
		await get_tree().physics_frame
	print("merge state=", x.memory.state, " n=", d.active.size())
	await _shot("a2_merge_gather")
	for i in 100:
		_frame(_bounds(d.active), 25.0, 22.0, 1.6)
		await get_tree().physics_frame
	# The merge flash hides the great drop; wait until it has faded.
	for i in 110:
		_frame(_bounds(d.active), 25.0, 22.0, 1.6)
		await get_tree().physics_frame
	print("merged model=", d.active[0].model_id, " n=", d.active.size())
	await _shot("a2_merge_done")


func _action_hit() -> void:
	# 3. A drawn stone bolt hits the toad: voxels leave at the impact point.
	await _open("alchemy_toad")
	await _wait(0.4)
	var toad: Creature = d.active[0]
	toad.stagger = 30.0
	var before := toad.lost_fraction()
	await _cast("square", toad.pos())
	var side := Camera3D.new()
	side.fov = 45.0
	d.yard.add_child(side)
	for i in 240:
		await get_tree().physics_frame
		if toad.lost_fraction() > before or not toad.alive:
			break
	var c := toad.pos()
	side.global_position = c + (d.player() - c).normalized().rotated(Vector3.UP, 1.2) * 3.2 + Vector3.UP * 1.0
	side.look_at(c, Vector3.UP)
	side.current = true
	await _wait(0.07)
	print("toad lost=", toad.lost_fraction())
	await _shot("a3_hit_voxels")
	await _wait(0.12)
	await _shot("a3_hit_voxels_b")


func _action_react() -> void:
	# 8. The shared reaction layer (docs/bestiary/REACTIONS.md): drawn Bolts of five schools at the toad, from the player's view.
	# Each is pushed by its momentum (CreatureKnock), takes voxels its element's way (HitChips), and answers at once (CreatureReact:
	# flinch, cry, the school's first frame; air: grit, no flash; telekinesis: violet rim, held, then thrown). AI held: only the
	# reactions move it. For --write-movie (the whole run is the clip).
	await _open("alchemy_toad")
	await _wait(0.6)
	var toad: Creature = d.active[0]
	toad.stagger = 600.0
	for school: String in ["fire", "ice", "air", "telekinesis", "earth"]:
		if not toad.alive:
			break
		caption.text = "%s Bolt" % school
		toad.last_knock = {}
		await _cast(d.glyph(school), toad.pos() + Vector3.UP * toad.extent.y * 0.4)
		for i in 240:
			await get_tree().physics_frame
			if not toad.last_knock.is_empty():
				break
		if not toad.last_knock.is_empty():
			caption.text = "%s Bolt: %s, %.1f m/s, cry %s" % [school, KnockbackModel.TIER_NAMES[int(toad.last_knock.tier)], float(toad.last_knock.dv), toad.rx.last_cry]
			print("react ", school, " ", toad.last_knock.tier, " ", toad.last_knock.dv)
		await _wait(1.4)


func _action_fold() -> void:
	# 4. Foldling: air opens the folds, fire burns the opened sheet.
	await _open("foldling_crane")
	await _wait(0.4)
	var f: Creature = d.active[0]
	await _cast("spiral", f.pos())
	for i in 240:
		await get_tree().physics_frame
		if int(f.memory.get("fold_steps", 0)) >= 2 or f.model_id == "foldling_sheet":
			break
	print("fold steps=", f.memory.get("fold_steps", 0), " model=", f.model_id)
	if int(f.memory.get("fold_steps", 0)) == 0 and f.model_id != "foldling_sheet":
		print("drawn air missed the crane; using a direct air impact")
		d.impact(f, "air", "bolt", 1.0, f.pos(), Vector3.RIGHT)
		await _wait(0.2)
	_hud(false)
	_frame(_bounds([f]), 30.0, 16.0, 1.3)
	await _wait(0.75)
	_frame(_bounds([f]), 30.0, 16.0, 1.3)
	await _wait(0.03)
	await _shot("a4_fold_open")
	for i in 120:
		await get_tree().physics_frame
		if f.model_id == "foldling_sheet":
			break
	await _wait(0.35)
	_frame(_bounds([f]), 30.0, 16.0, 1.3)
	await _shot("a4_fold_sheet")
	_hud(true)
	print("before fire model=", f.model_id)
	await _cast("M", f.pos() + f.torso.global_basis.x * f.extent.x * 0.3)
	for i in 240:
		await get_tree().physics_frame
		if not f.memory.get("burning", []).is_empty() or not f.alive:
			break
	_hud(false)
	for k in 3:
		await _wait(0.3 if k == 0 else 0.45)
		if is_instance_valid(f):
			_frame(_bounds([f]), 30.0, 16.0, 1.3)
			print("burning=", f.memory.get("burning", []).size(), " lost=", f.lost_fraction())
		await _wait(0.03)
		await _shot("a5_sheet_burns" + ("" if k == 0 else "_" + str(k)))


func _action_tome() -> void:
	# 5. The Open Tome: a fire bolt reaches the red bookmark.
	await _open("open_tome")
	await _wait(0.4)
	var t: Creature = d.active[0]
	await _cast("M", t.part_target("bookmark"))
	for i in 240:
		await get_tree().physics_frame
		if not t.active_part("bookmark") or d.finished:
			break
	await _wait(0.05)
	print("bookmark gone=", not t.active_part("bookmark"), " stage=", t.memory.get("stage", -1))
	await _shot("a6_tome_bookmark")
	await _cast("square", t.part_target("left_binding"))
	for i in 240:
		await get_tree().physics_frame
		if d.finished:
			break
	await _wait(0.1)
	print("tome finished=", d.finished, " victory=", d.victory)
	await _shot("a6_tome_cover")


# ------------------------------------------------------------------------------------------------ tour

const TOUR := ["ink", "fold", "mixed", "root_lurker", "mirror_shard", "rune_snake", "alchemy_toad",
		"living_bell", "tome", "pot", "moth"]
const ORDINARY := {
	"root_lurker": ["Chapter 2 - Root Lurker: fire cuts the roots", ["M", "M"]],
	"mirror_shard": ["Chapter 3 - Mirror Shard: earth shatters glass", ["square", "square"]],
	"rune_snake": ["Chapter 4 - Rune Snake: a hit to the middle splits the chain", ["square", "wave"]],
	"alchemy_toad": ["Chapter 7 - Alchemy Toad: three quick spells overload it", ["M", "square", "triangle"]],
	"living_bell": ["Chapter 8 - Living Bell: freeze the clapper, then strike", ["triangle", "square"]],
}


## One encounter of the tour per segment (SHOT_ONLY=ink,fold...). Prints the first frame of play
## so the loading frames can be cut from the recording.
func _tour(only: PackedStringArray) -> void:
	for seg: String in TOUR:
		if only.is_empty() or seg in only:
			if ORDINARY.has(seg):
				await _seg_ordinary(seg)
			else:
				await call("_seg_" + seg)


func _scene(key: String, title: String, mixed := false) -> void:
	await _open(key, mixed)
	d.yard.magister.current = true
	_say(title)
	await get_tree().process_frame
	print("SEGMENT_START ", key, " frame=", Engine.get_frames_drawn(), " process=", Engine.get_process_frames())
	_window()
	await _wait(0.8)


## SHOT_FROM / SHOT_UNTIL (seconds after the segment starts) record one window of a segment, so a long
## segment can be filmed in short runs on a crowded machine: the simulation before the window runs
## without drawing, and the run quits at the window's end. Join the pieces after the RESUME frame.
func _window() -> void:
	var from := OS.get_environment("SHOT_FROM").to_float()
	var until := OS.get_environment("SHOT_UNTIL").to_float()
	if from > 0.0:
		RenderingServer.render_loop_enabled = false
		await _wait(from)
		RenderingServer.render_loop_enabled = true
	print("RESUME process=", Engine.get_process_frames())
	if until > from:
		await _wait(until - from)
		print("WINDOW_END process=", Engine.get_process_frames())
		get_tree().quit()


func _segment_end() -> void:
	# A won room lingers until the end panel has waited out the payoff (trial_view panel_delay_s).
	await _wait(2.3 if d.finished else 0.5)
	print("SEGMENT_END frame=", Engine.get_frames_drawn(), " process=", Engine.get_process_frames())


func _first_alive() -> Creature:
	for a: Creature in d.active:
		if a.alive:
			return a
	return null


func _seg_ink() -> void:
	await _scene("ink_drops", "Chapter 1 - Ink Drops: a swarm of living ink")
	await _wait(0.6)
	for i in 3:
		var a := _first_alive()
		if a == null:
			break
		_say("Fire dries the ink into a brittle crust")
		await _cast("M", a.pos(), "bolt", 0.9)
	_say("Stone splits a drop; water washes it away")
	var b := _first_alive()
	if b != null:
		await _cast("square", b.pos(), "bolt", 0.9)
	b = _first_alive()
	if b != null:
		await _cast("wave", b.pos(), "bolt", 1.0)
	await _segment_end()


func _seg_fold() -> void:
	await _scene("foldling_crane", "Chapter 1 - The Foldling: living paper")
	await _wait(0.8)
	var f := _first_alive()
	if f != null:
		_say("Air blows the folds open into a flat sheet")
		await _cast("spiral", f.pos(), "bolt", 1.6)
	f = _first_alive()
	if f != null:
		_say("Fire burns the exposed page")
		await _cast("M", f.pos(), "bolt", 2.2)
	await _segment_end()


func _seg_mixed() -> void:
	await _scene("foldling_crane", "Chapter 1 - Ink and paper together", true)
	await _wait(0.8)
	for i in 2:
		var a := _first_alive()
		if a != null:
			await _cast("M", a.pos(), "bolt", 0.7)
	await _segment_end()


func _seg_ordinary(key: String) -> void:
	await _scene(key, ORDINARY[key][0])
	for glyph: String in ORDINARY[key][1]:
		var a := _first_alive()
		if a == null:
			break
		await _cast(glyph, a.pos(), "bolt", 0.9)
	await _segment_end()


func _seg_tome() -> void:
	await _scene("open_tome", "Boss - The Open Tome: burn the bookmark")
	var t := _first_alive()
	if t != null:
		await _cast("M", t.part_target("bookmark"), "bolt", 1.0)
		_say("...then strike the cover")
		if not d.finished:
			await _cast("square", t.part_target("left_binding"), "bolt", 1.6)
	await _segment_end()


func _seg_pot() -> void:
	await _scene("pot_heart", "Boss - Heart of the Pot: lift a root, break the glass")
	var h := _first_alive()
	if h != null:
		await _cast("C", h.part_target("roots"), "bolt", 0.8)
		if not d.finished:
			await _cast("square", h.part_target("heart") - Vector3.UP * 0.92, "bolt", 0.8)
		_say("...then strike the exposed heart")
		if not d.finished:
			await _cast("M", h.part_target("heart"), "bolt", 1.6)
	await _segment_end()


func _seg_moth() -> void:
	await _scene("moth_mother", "Boss - Mother of Moths: a short water glyph at the lantern")
	var mm := _first_alive()
	if mm != null:
		await _wait(0.4)
		await _cast("wave", mm.part_target("lantern") + Vector3(0, -0.36, 0.92), "bolt", 2.0)
	await _segment_end()


# ------------------------------------------------------------------------------------------------ second tour
## The nine encounters the first tour left out: what each does to the caster, then its counter landing.
const TOUR2 := ["star_grain", "mana_leech", "lantern_eater", "glyph_moth", "wandering_echo",
		"devouring_cloud", "ink_whale", "mirror_double", "forgotten_lecturer"]


func _tour2(only: PackedStringArray) -> void:
	for seg: String in TOUR2:
		if only.is_empty() or seg in only:
			await call("_t2_" + seg)


func _t2_star_grain() -> void:
	await _scene("star_grain", "Chapter 5 - Star Grain: its orbit bends your shots")
	var a := _first_alive()
	if a == null:
		return
	CreatureDirector.Ordinary.fire(a)
	_say("A fire bolt is pulled off course by the orbit")
	await _cast("M", a.pos(), "bolt", 1.4)
	_say("Arcane breaks the orbit...")
	a = _first_alive()
	if a != null:
		await _cast("infinity", a.pos(), "bolt", 1.2)
	_say("...and the shot flies true")
	for i in 4:
		a = _first_alive()
		if a != null:
			await _cast("M", a.pos(), "bolt", 1.0)
	await _segment_end()


func _t2_mana_leech() -> void:
	await _scene("mana_leech", "Chapter 6 - Mana Leech: it latches onto the wand hand")
	var a := _first_alive()
	if a == null:
		return
	a.torso.global_position = d.wizard.f.hand_world(d.wizard.wand_side())
	a.memory.leap_until = a.age + 0.5
	await _wait(1.6)
	_say("Stuck on the hand, it drinks mana and shakes the line")
	await _wait(1.2)
	_say("Burn it off with fire")
	for i in 3:
		a = _first_alive()
		if a != null:
			await _cast("M", a.pos(), "bolt", 1.0)
	await _segment_end()


func _t2_lantern_eater() -> void:
	await _scene("lantern_eater", "Chapter 6 - Lantern Eater: it swallows the lights")
	var a := _first_alive()
	if a == null:
		return
	CreatureDirector.Ordinary.fire(a)
	_say("Lights out: only its eyes remain")
	await _wait(1.8)
	_say("Light exposes the shadow...")
	a = _first_alive()
	if a != null:
		await _cast("plus", a.pos(), "bolt", 1.0)
	_say("...strike while it is stunned")
	for i in 2:
		a = _first_alive()
		if a != null:
			await _cast("M", a.pos(), "bolt", 0.9)
	await _segment_end()


func _t2_glyph_moth() -> void:
	await _scene("glyph_moth", "Chapter 7 - Glyph Moths: they bite long lines")
	_say("A slow, long stroke is eaten before it ends")
	var pen := d.yard.caster
	pen.begin(pen.wand_hand())
	var center := get_viewport().get_visible_rect().size * 0.5
	for i in 170:
		if not pen.drawing:
			break
		pen.pen_to(center + Vector2(cos(i * 0.06), sin(i * 0.09)) * 140.0)
		await get_tree().physics_frame
	await _wait(0.6)
	_say("Short glyphs are safe: scatter them with air")
	for i in 7:
		var a := _first_alive()
		if a == null:
			break
		await _cast("spiral", a.pos(), "burst", 0.8)
	await _segment_end()


func _t2_wandering_echo() -> void:
	await _scene("wandering_echo", "Chapter 7 - Wandering Echo: it recasts your last spell")
	var a := _first_alive()
	if a == null:
		return
	_say("Cast at it, and a second later it casts the same spell back")
	await _cast("M", a.pos(), "bolt", 2.4)
	_say("Sound silences the echo")
	for i in 2:
		a = _first_alive()
		if a != null:
			await _cast("three_arcs", a.pos(), "bolt", 1.0)
	await _segment_end()


func _t2_devouring_cloud() -> void:
	await _scene("devouring_cloud", "Boss - Devouring Cloud: it eats spells and throws lightning")
	var a := _first_alive()
	if a == null:
		return
	_say("Every spell it eats charges the storm")
	for i in 640:
		if d.finished or a.memory.get("hungry", false):
			break
		await get_tree().physics_frame
	_say("Starved, it opens: water and fire together make steam")
	await _cast("steam", a.pos(), "bolt", 2.0)
	await _segment_end()


func _t2_ink_whale() -> void:
	await _scene("ink_whale", "Boss - Ink Whale: it swims under the floor in ink pools")
	var a := _first_alive()
	if a == null:
		return
	await _wait(1.0)
	_say("Seal the pools with frost and flame...")
	if a.memory.pools.size() > 0:
		await _cast("triangle", a.memory.pools.back().global_position, "bolt", 1.4)
	if not d.finished and a.memory.pools.size() > 1:
		await _cast("M", a.memory.pools[1].global_position, "bolt", 1.6)
	_say("...it surfaces at the last opening: strike")
	for i in 400:
		if d.finished or a.memory.get("mode", "") == "breach":
			break
		await get_tree().physics_frame
	if not d.finished:
		await _cast("square", a.part_target("eye_near"), "bolt", 1.4)
	await _segment_end()


func _t2_mirror_double() -> void:
	await _scene("mirror_double", "Boss - Mirror Double: your own reflection, casting your spells")
	var a := _first_alive()
	if a == null:
		return
	_say("Cast fire, and the reflection casts your fire back")
	await _cast("M", a.pos(), "bolt", 2.0)
	_say("Change your rhythm: water, then ice")
	a = _first_alive()
	if a != null:
		await _cast("wave", a.pos(), "bolt", 1.0)
	a = _first_alive()
	if a != null:
		await _cast("triangle", a.pos(), "bolt", 1.2)
	await _segment_end()


func _t2_forgotten_lecturer() -> void:
	await _scene("forgotten_lecturer", "Boss - Forgotten Lecturer: copy the symbol on the board")
	for glyph: String in ["M", "square"]:
		var a := _first_alive()
		if a == null or d.finished:
			break
		_say("The lecturer chalks a symbol: draw it before it is finished")
		for i in 640:
			if d.finished or a.telegraph > 0.0:
				break
			await get_tree().physics_frame
		await _cast(glyph, a.pos(), "bolt", 1.2)
	await _segment_end()


func _action_clear() -> void:
	# 6. The kill plays first; the Clear panel waits, then sits in the lower third.
	await _open("mirror_shard")
	await _wait(0.4)
	var a: Creature = d.active[0]
	a.stagger = 30.0
	_frame(_bounds([a]), 20.0, 12.0, 2.4)
	for i in 12:
		if d.finished or d.active.is_empty():
			break
		d.impact(d.active[0], "earth", "bolt", 1.0, d.active[0].pos(), Vector3.RIGHT)
		await _wait(0.05)
	await _wait(0.4)
	await _shot("a6_kill_plays_first")
	await _wait(1.8)
	await _shot("a6_clear_panel_lower_third")


func _action_shot() -> void:
	# 7. A creature's stone lands where it touches the wizard (a shin), takes voxels there and lodges.
	await _open("root_lurker")
	await _wait(0.4)
	var a: Creature = d.active[0]
	a.stagger = 30.0
	var shin: VoxelPart = null
	for p: VoxelPart in d.wizard.f.parts:
		if String(p.part_name).begins_with("shin"):
			shin = p
			break
	var aim := shin.global_position
	var front := d.wizard.f.torso.global_basis.z
	var side := Vector3(front.x, 0.0, front.z).normalized().rotated(Vector3.UP, 0.5)
	d.shoot_from(a, aim + side * 3.0, "earth", aim)
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 40.0
		d.yard.add_child(cam)
	var c := d.wizard.f.torso.global_position
	cam.global_position = c + side.rotated(Vector3.UP, 0.6) * 2.6 + Vector3.UP * 0.2
	cam.look_at(c - Vector3.UP * 0.45, Vector3.UP)
	cam.current = true
	_hud(false)
	for i in 120:
		await get_tree().physics_frame
		if d.projectiles.lodged_on_wizard() > 0:
			break
	await _wait(0.08)
	await _shot("a7_stone_hits_the_shin")
	await _wait(0.5)
	await _shot("a7_stone_lodged")
