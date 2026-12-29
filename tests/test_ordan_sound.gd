extends Node
## The courtyard's sound (SoundDirector; data/sounds.json; docs/DESIGN.md row 15 "סאונד"): a cast through the real input
## plays lock -> breath in, hum and murmur (wordless phrases of HIS identity) -> the cast and a soft breath out; a cancel
## cuts the murmur and fizzles with no breath; walking sets down footsteps and moves the robe; a struck column cracks,
## groans and crashes; a blow draws a held-back pain and death a last breath; the beds play (night, fountain). And sound
## never touches the physics: the same scene with and without it ends in the same bodies and the same stroke.

const Kit := preload("res://tests/duel_c_kit.gd")
var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.release()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""

func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	await _frames(1)

func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _move(rel_vp: Vector2) -> void:
	var rel := rel_vp * _win_k()
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = Vector2(get_window().size) * 0.5 + rel
	Input.parse_input_event(ev)
	await _frames(1)

func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	await _frames(1)

## An M glyph (4 legs of `n` moves) and a flick, one move a frame.
static func m_path(size: float, n: int) -> Array:
	var legs := [Vector2(0, -1), Vector2(0.5, 0.6), Vector2(0.5, -0.6), Vector2(0, 1)]
	var out := []
	for leg: Vector2 in legs:
		for i in n:
			out.append(leg * size / float(n))
	for i in 3:
		out.append(Vector2(0.35, -0.3) * size / 3.0)
	return out

static func _first(list: PackedStringArray, prefix: String, from := 0) -> int:
	for i in range(maxi(0, from), list.size()):
		if list[i].begins_with(prefix):
			return i
	return -1

static func _count(list: PackedStringArray, prefix: String) -> int:
	var n := 0
	for e in list:
		if e.begins_with(prefix):
			n += 1
	return n


func test_a_cast_plays_lock_then_hum_and_murmur_then_the_release_breath() -> void:
	var c := _court()
	var sd := c.sound
	if not t.check(sd != null and is_instance_valid(sd), "the courtyard has its sound"):
		_done(c)
		return
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var who := String(a.name)
	t.check(sd.played("court").has("amb.night") and sd.played("court").has("amb.fountain"), "the night bed and the fountain play (%s)" % [sd.played("court")])
	var n0 := sd.events_log.size()
	await _button(MOUSE_BUTTON_LEFT, true)
	for rel: Vector2 in m_path(260.0, 45):
		await _move(rel)
	var mouths: Array = sd._wiz[a].mouths
	var voiced := []
	for p: AudioStreamPlayer3D in mouths:
		if p.stream != null:
			voiced.append(p.stream.resource_path.get_file())
	t.check(not voiced.is_empty() and voiced.all(func(f): return String(f).begins_with(a.identity + "_")), "his voice is his identity's, %s (%s)" % [a.identity, voiced])
	var hum: AudioStreamPlayer3D = (sd._wiz[a].hum as Array)[0]
	t.check(sd.busy(hum) and hum.pitch_scale > Tuning.f("sound.draw_pitch_min") + 0.1, "the hum plays and has risen with the charge (pitch %.2f)" % hum.pitch_scale)
	t.check(float(sd._wiz[a].intensity) > 0.5, "the murmur's intensity follows the stroke (%.2f)" % float(sd._wiz[a].intensity))
	await _frames(40)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(150)
	var evs := PackedStringArray()
	for e: Dictionary in sd.events_log.slice(n0):
		if String(e.who) == who:
			evs.append(String(e.ev))
	var i_lock := _first(evs, "cast.lock")
	var i_breath := _first(evs, "voice.breath_in")
	var i_hum := _first(evs, "cast.draw.core")
	var i_mum := _first(evs, "voice.mumble")
	var i_rel := _first(evs, "spell.fire.cast")
	t.eq(_count(evs, "spell.fire.cast"), 1, "one school release for the actual drawing")
	t.eq(_count(evs, "form.bolt"), 1, "the wand's movement follows the actual ending")
	t.eq(_count(evs, "cast.release"), 0, "no neutral double")
	var i_out := _first(evs, "voice.release_breath")
	t.check(i_lock == 0, "the lock is first (%s)" % [evs])
	t.check(i_breath > i_lock and i_hum > i_lock, "then a breath in and the hum")
	t.check(i_mum > i_breath and i_mum < i_rel, "then the murmur, while he draws")
	t.check(_count(evs, "voice.mumble") >= 2, "phrase after phrase (%d)" % _count(evs, "voice.mumble"))
	t.check(_count(evs, "cast.spark") >= 3, "sparks tick at the pen (%d)" % _count(evs, "cast.spark"))
	t.check(i_rel > i_mum and i_out > i_rel, "the release: the cast, then the soft breath out")
	t.check(_first(evs, "voice.mumble", i_rel) < 0, "no murmur after the release")
	t.check(not sd.busy(hum) and mouths.all(func(p): return not sd.busy(p)), "the hum and his voice are quiet after")
	print("   sequence: ", ", ".join(evs))
	_done(c)


func test_a_cancel_cuts_the_murmur_and_fizzles_without_a_breath() -> void:
	var c := _court()
	var sd := c.sound
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var who := String(a.name)
	var n0 := sd.events_log.size()
	await _button(MOUSE_BUTTON_LEFT, true)
	for rel: Vector2 in m_path(260.0, 20):
		await _move(rel)
	var mouths: Array = sd._wiz[a].mouths
	t.check(mouths.any(func(p): return sd.busy(p)), "he is murmuring")
	await _button(MOUSE_BUTTON_MIDDLE, true)
	await _frames(int(Tuning.f("sound.cancel_cut_s") * 120.0) + 4)
	t.check(mouths.all(func(p): return not sd.busy(p)), "the murmur is cut off at once")
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _frames(90)
	var evs := PackedStringArray()
	for e: Dictionary in sd.events_log.slice(n0):
		if String(e.who) == who:
			evs.append(String(e.ev))
	var i_can := _first(evs, "cast.cancel")
	t.check(i_can > _first(evs, "voice.mumble") and _first(evs, "voice.mumble") > 0, "the fizzle after the murmur (%s)" % [evs])
	t.check(_first(evs, "voice.release_breath") < 0 and _first(evs, "cast.release") < 0
		and _first(evs, "spell.") < 0 and _first(evs, "form.") < 0, "no cast and no breath out")
	t.check(not sd.busy((sd._wiz[a].hum as Array)[0]), "the hum is cut")
	_done(c)


func test_walking_sets_down_footsteps_and_moves_the_robe() -> void:
	var c := _court()
	var sd := c.sound
	await _steps(90)
	var who := String(c.wizards[0].name)
	var n0 := sd.events_log.size()
	await _key(KEY_W, true)
	await _steps(150)
	await _key(KEY_W, false)
	await _steps(60)
	var steps := 0
	var robe := 0
	for e: Dictionary in sd.events_log.slice(n0):
		if String(e.ev) == "world.step" and String(e.who).begins_with(who):
			steps += 1
		if String(e.ev) == "world.robe_move" and String(e.who) == who:
			robe += 1
	t.check(steps >= 3, "footsteps as his feet come down (%d in 1.25 s)" % steps)
	t.check(robe >= 2, "the robe moves as he starts and as he stops (%d)" % robe)
	# A fast turn of the camera turns him: the robe swings.
	var n1 := sd.events_log.size()
	await _move(Vector2(900, 0))
	await _steps(40)
	t.check(sd.events_log.slice(n1).any(func(e): return String(e.ev).begins_with("world.robe_") and String(e.who) == who), "a fast turn swings the robe")
	_done(c)


func test_a_struck_column_cracks_groans_and_crashes() -> void:
	var c := _court()
	var sd := c.sound
	await _steps(30)
	var col: Breakable = c.columns[0]
	var n0 := sd.events_log.size()
	var dir := Vector3(0.3, 0, -1).normalized()
	col.struck(col.global_position + Vector3(0, 1.1, 0), Tuning.f("cover.strong_hit_J"), dir)
	await _steps(30)
	col.struck(col.global_position + Vector3(0, 1.1, 0), Tuning.f("cover.strong_hit_J"), dir)
	await _frames(int(Tuning.f("sound.crash_fallback_s") * 120.0) + 20)
	var evs := PackedStringArray()
	for e: Dictionary in sd.events_log.slice(n0):
		evs.append(String(e.ev))
	t.check(_count(evs, "world.column_crack") == 2, "each blow cracks (%s)" % [evs])
	var g := _first(evs, "world.column_groan")
	t.check(g > 0 and _first(evs, "world.column_crash") > g, "it groans as it goes, then crashes")
	t.eq(_count(evs, "world.column_crash"), 1, "one crash")
	_done(c)


func test_a_blow_draws_a_held_back_pain_and_death_a_last_breath() -> void:
	var c := _court()
	var sd := c.sound
	await _steps(30)
	var b: Wizard = c.wizards[1]
	var who := String(b.name)
	var n0 := sd.events_log.size()
	# (What Fighter.apply_hit tells its listeners: the director only listens.)
	b.f.hit_taken.emit(b.f, {"dmg": 30.0, "severed": [], "removed": []})
	await _frames(2)
	b.f.hit_taken.emit(b.f, {"dmg": 30.0, "severed": [], "removed": []})
	await _frames(2)
	b.f.died.emit(b.f, "wounds")
	await _frames(10)
	var evs := PackedStringArray()
	for e: Dictionary in sd.events_log.slice(n0):
		if String(e.who) == who:
			evs.append(String(e.ev))
	t.check(_first(evs, "body.flesh_hit") >= 0 and _count(evs, "voice.pain_heavy") == 1, "the blow lands and he grunts once, not at every contact (%s)" % [evs])
	t.check(_first(evs, "voice.death") > _first(evs, "voice.pain_heavy"), "and his last breath")
	var mouths: Array = sd._wiz[b].mouths
	var cur: AudioStreamPlayer3D = mouths[int(sd._wiz[b].mi)]
	t.check(cur.stream != null and cur.stream.resource_path.get_file().begins_with(b.identity + "_death"), "in his own voice (%s)" % [cur.stream.resource_path.get_file() if cur.stream else ""])
	_done(c)


## The same scene twice, sound off and on (and off again): a walk, a cast drawn through the input, a column struck down.
func _scene(sound_on: bool) -> Dictionary:
	SoundDirector.enabled = sound_on
	# Detach the previous scenario before releasing its last reference (runner.gd).
	var previous_world := get_tree().root.world_3d
	get_tree().root.world_3d = World3D.new()
	previous_world = null
	seed(4242)
	var c := _court()
	SoundDirector.enabled = true
	await _steps(60)
	var strokes := []
	c.caster.stroke_released.connect(func(s: Stroke, _at: Vector3) -> void: strokes.append(JSON.stringify(s.to_dict())))
	await _key(KEY_W, true)
	await _steps(60)
	await _button(MOUSE_BUTTON_LEFT, true)
	for rel: Vector2 in m_path(240.0, 10):
		await _move(rel)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _key(KEY_W, false)
	var col: Breakable = c.columns[0]
	var dir := Vector3(0.3, 0, -1).normalized()
	for k in 2:
		if is_instance_valid(col) and not col.broken:
			col.struck(col.global_position + Vector3(0, 1.1, 0), Tuning.f("cover.strong_hit_J"), dir)
		await _steps(60)
	await _steps(120)
	var h := ""
	for w: Wizard in c.wizards:
		h += Match.pack_parts(w.f.parts).hex_encode()
	var out := {"bodies": h.md5_text(), "stroke": ":".join(strokes).md5_text(), "sound": c.sound != null,
		"heard": c.sound.events_log.size() if c.sound != null else 0}
	_done(c)
	await _frames(2)
	return out


func test_sound_never_changes_the_physics_or_the_stroke() -> void:
	await _scene(false)   # (a first run warms what a process loads once: the runs compared come after it)
	var off: Dictionary = await _scene(false)
	var on: Dictionary = await _scene(true)
	var off2: Dictionary = await _scene(false)
	t.check(not bool(off.sound) and bool(on.sound) and int(on.heard) > 20, "the runs: without sound, with sound (%d events heard)" % int(on.heard))
	t.eq(String(off2.bodies), String(off.bodies), "without sound the scene repeats itself (bodies)")
	t.eq(String(on.bodies), String(off.bodies), "with sound the bodies end the same")
	t.eq(String(on.stroke), String(off.stroke), "with sound the stroke is the same")
	print("   bodies %s  stroke %s  (off, on, off)" % [String(on.bodies), String(on.stroke)])


func test_respawn_retires_the_old_voice_and_keeps_one_cast_listener() -> void:
	var m := Kit.start(self, {"mode": "net", "party": true, "players": 4, "open_arena": true,
		"arena": "lake", "replica": true, "local_slot": 3})
	var sd := m.court.sound
	await _frames(2) # Include the permanent ambient loops in the baseline.
	sd._scan()
	sd._scan_t = 1.0
	var old := m.wizard(3)
	var caster: Caster = m.casters[3]
	var before := sd.get_child_count()
	sd._on_started(Stroke.Hand.RIGHT, Vector3.ZERO, m.inputs[3])
	var hum: AudioStreamPlayer3D = sd._wiz[old].hum[0]
	t.check(sd.busy(hum), "hum and mouth active on the departing body")
	m.court.rules._out(old, "ko")
	m.respawn(3, m.court.spawns[3].position, 0.0)
	t.check(not sd._wiz.has(old) and not sd._info.has(hum), "drop the retired voice before freeing its wizard")
	await _frames(2)
	t.check(not is_instance_valid(old) and not is_instance_valid(hum), "retired players leave with their wizard")
	# Deliver an isolated sound event through the original caster's real
	# signal binding, before another periodic scan finds the new body.
	var launches := 0
	for connection: Dictionary in caster.cast.get_connections():
		var callback: Callable = connection.callable
		if callback.get_object() == sd:
			launches += 1
			callback.call(CastEvent.new())
	t.eq(launches, 1, "one listener follows the retained caster")
	var fresh := m.wizard(3)
	t.check(sd._wiz.has(fresh) and "cast.release" in sd.played(String(fresh.name)), "the first cast on the next life is audible")
	sd._scan()
	t.check(sd._wiz.size() == 4 and sd.get_child_count() == before, "one set of voices and hums per seat")
	await Kit.close(self, m)


func test_practice_warmup_is_silent_and_reuses_one_shots() -> void:
	var cues := SoundCues.new()
	add_child(cues)
	SoundBank.warm_cast("adept")
	cues.warm_cast()
	t.check(cues.pending.is_empty() and cues.fired.is_empty() and cues._players.is_empty(), "silent room preparation")
	var loop_path := SoundBank.files_of("cast.draw.shimmer")[0]
	var hum := SoundBank.stream(loop_path) as AudioStreamWAV
	var rise := cues._one_shot(loop_path) as AudioStreamWAV
	t.check(hum.loop_mode != AudioStreamWAV.LOOP_DISABLED and rise.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"the live pen still loops and the borrowed cue plays once")
	var prepared := cues._streams.size()
	for id in ["release", "impact", "impact_stone", "impact_wood", "charge_hum_rise"]:
		for take in cues.takes:
			cues.schedule(id, 1, Vector3.ZERO, take)
	cues.tick(1)
	t.check(cues._streams.size() == prepared and rise == cues._one_shot(loop_path), "no second load or loop copy")
	t.check(cues.fired.size() == 5 * cues.takes and cues.gaps.is_empty(), "every tested beat fired")
	cues.queue_free()


# Pure routing matrix, separated from the real players and the live input
# tests. Exercise the whole book even when only part is in a duel's roster.
class RoutingEar extends SoundDirector:
	var calls := []

	func play(ev: String, _at: Variant = null, _who := "", _db := 0.0, _identity := "", _on: Node = null) -> Node:
		calls.append(ev)
		return self


func test_both_school_orders_and_forms_have_audible_routes() -> void:
	var holder := Node3D.new()
	var ear := RoutingEar.new()
	ear.court = holder
	var book: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools
	var routes := {}
	var correct := true
	for entry: Dictionary in book:
		var first := String(entry.id)
		var next := [""]
		for other: Dictionary in book:
			next.append(other.id)
		for second: String in next:
			for form in ["bolt", "beam", "burst", "nova", "wall", "raise", "rune", "imbue"]:
				ear.calls.clear()
				ear.spell_release(first, second, form, Vector3.ZERO, "w")
				var start := ["spell.%s.cast" % first, "form." + form]
				correct = correct and ear.calls == start
				ear.clock += 0.09
				ear._spell_frame()
				if second != "":
					start.append("spell.%s.cast" % second)
				correct = correct and ear.calls == start and ear._answers.is_empty()
				routes["/".join(ear.calls)] = true
	t.check(correct, "subject at release then the actual payload, once")
	t.eq(routes.size(), 28 * 29 * 8, "distinct cue order per route, including doubles and singles")
	ear.free()
	holder.free()


func test_school_layers_share_one_body_beat_and_do_not_count_a_ward() -> void:
	var c := _court()
	await _steps(2)
	var sd := c.sound
	var f := (c.wizards[0] as Wizard).f
	var hit := HitEvent.new()
	hit.school = "fire"
	hit.caster_id = 1
	hit.set_meta(&"pair", "fire+size")
	var count := sd.events_log.size()
	for result in [{}, {"blocked":true}, {"cocoon":true}, {"deflected":true}, {"stone":true}]:
		sd._spell_hit(hit, f, f.torso, result)
	t.eq(sd.events_log.size(), count, "no body answer for a barrier, refusal or miss")
	sd._spell_hit(hit, f, f.torso, {"dmg":1.0})
	sd.pair_contact(f, "size", 1)
	t.eq(_count(sd.played(), "spell.size.impact"), 1, "one payload answer across contact and movement")
	t.eq(_count(sd.played(), "spell.fire.impact"), 0, "the lead is not the payload")
	sd.spell_release("size", "fire", "bolt", f.torso.global_position, "test")
	await _frames(14)
	var heard := sd.played("test")
	t.check(heard == PackedStringArray(["spell.size.cast","form.bolt","spell.fire.cast"]), "actual players keep the reverse order")
	_done(c)


func test_ray_loop_releases_when_the_owner_is_freed() -> void:
	var c := _court()
	await _steps(2)
	var sd := c.sound
	var beam := BeamFx.new()
	add_child(beam)
	beam.stop_f = 500
	sd.spell_release("water", "", "beam", Vector3.ZERO, "remote", beam)
	if t.check(sd._streams.size() == 1, "a live guest Ray owns a single bed"):
		var p: AudioStreamPlayer3D = sd._streams[0].player
		t.check(sd.busy(p) and (p.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "the held stream loops")
		var anchor: Callable = sd._streams[0].info.follow
		t.check(anchor.is_valid() and anchor.call() == beam.tip(), "the sound follows the live tip")
		beam.queue_free()
		await _frames(36)
		t.check(not is_instance_valid(beam) and anchor.call() == null, "a late fading frame leaves the last real position alone")
		t.check(sd._streams.is_empty() and not sd.busy(p), "no hum after the replica disappears")
	else:
		beam.queue_free()
	_done(c)


func test_trial_ray_follows_the_field_after_the_pen_lets_go() -> void:
	var c := _court()
	await _steps(2)
	var sd := c.sound
	var d := SpellPresenter.director(c)
	d.manual = true
	var ev := CastEvent.new()
	ev.caster = c.casting.wizard
	ev.tip = ev.caster.tip()
	ev.spec = SpellSpec.new()
	ev.spec.subject = "water"
	ev.spec.form = "beam"
	ev.spec.duration_s = 1.5
	var who := String(ev.caster.name)
	t.check(not c.casting.beam_held(), "the trial field has no held pen")
	sd.spell_release("water", "", "beam", ev.tip, who, c.casting, ev)
	var beam := SpellPresenter.play(d, "beam", {"school":"water", "from":ev.tip,
		"to":ev.tip + Vector3.FORWARD * 8.0, "draw_only":true, "hold_s":1.5}) as BeamFx
	sd.attach_beam(ev.spec, beam, who)
	await _frames(8)
	t.eq(_count(sd.played(who), "spell.water.cast"), 1, "attaching a field never repeats the release")
	t.eq(_count(sd.played(who), "spell.water.ray"), 1, "one held field despite the idle pen")
	if t.check(sd._streams.size() == 1, "the field stays audible"):
		var p: AudioStreamPlayer3D = sd._streams[0].player
		t.check(sd.busy(p) and sd._streams[0].source == beam, "the live field owns the loop")
		beam.f = beam.stop_f
		await _frames(36)
		t.check(sd._streams.is_empty() and not sd.busy(p), "a stopped field releases its voice")
	_done(c)


func test_six_held_rays_survive_the_five_attack_voice_limit() -> void:
	var c := _court()
	await _steps(2)
	var sd := c.sound
	var d := SpellPresenter.director(c)
	d.manual = true
	for i in 6:
		var tip := Vector3(i * 2.0, 1.0, 0.0)
		var beam := SpellPresenter.play(d, "beam", {"school":"fire", "from":tip,
			"to":tip + Vector3.FORWARD * 8.0, "draw_only":true, "hold_s":1.5}) as BeamFx
		sd.spell_release("fire", "", "beam", tip, "seat%d" % i, beam)
	t.eq(_count(sd.played(), "spell.fire.cast"), 5, "simultaneous attacks still respect the cap")
	t.eq(_count(sd.played("seat5"), "spell.fire.ray"), 1, "the sixth held Ray still starts")
	await _frames(4)
	t.eq(sd._streams.size(), 6, "all six independent Ray sources stay alive")
	_done(c)
