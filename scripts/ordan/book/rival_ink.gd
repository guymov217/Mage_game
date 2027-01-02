extends Node
## The court is the only judge. Remember an opponent's clean single glyph
## only if it was visible before this player started their own stroke.
## A lesson and the book's separate hit/miss verdict never share counters.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Glimpse := preload("res://scripts/ordan/book/rival_glimpse.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
signal for_seat(seat: int, page: Dictionary)
var duel: DuelMatch
var relay_only := false
var pages := {}
var strokes := {}


static func attach(observer: Node, court: Courtyard, relay: bool) -> Node:
	var m := court.get_parent() as DuelMatch
	if m == null or m.court != court or m.opts.coop or m.opts.school_lab \
			or m.opts.get("replica", false) or m.opts.get("playback", false) or m.opts.get("ghost", false):
		return null
	var study := new()
	study.duel = m
	study.relay_only = relay
	study.name = "RivalInk"
	observer.add_child(study)
	for slot in m.inputs.size():
		if m.inputs[slot] != null:
			(m.inputs[slot] as CasterInput).stroke_started.connect(study._begin.bind(slot))
	return study


func _alive(slot: int) -> bool:
	var w := duel.wizard(slot)
	return is_instance_valid(w) and not duel.is_out(slot) and is_instance_valid(w.f) \
		and w.f.alive and is_instance_valid(w.f.torso)


func _active() -> bool:
	return is_instance_valid(duel) and not duel.decided and duel.phase in ["fight", "final_test"] \
		and duel.court == get_parent().get_parent() and not duel.court.rules.over


func _life(slot: int) -> int:
	return int(duel.life[slot]) if duel.life.size() > slot else 0


func _begin(_hand: int, _point: Vector3, slot: int) -> void:
	strokes.erase(slot)
	if not _active() or not _alive(slot):
		return
	var ci: CasterInput = duel.inputs[slot]
	# Snapshot at pen down. An intervening cast, even of the exact same
	# school, cannot turn a charged or unfinished spell into a copy.
	strokes[slot] = {"stroke":ci.stroke, "pages":pages.get(slot, {}).duplicate(), "life":_life(slot)}


func _visible(slot: int, at: Vector3) -> bool:
	var cam: MagisterCam = duel.cams[slot]
	if not is_instance_valid(cam) or not at.is_finite():
		return false
	if not cam.is_position_in_frustum(at):
		return false
	var eye := cam.global_position
	if is_instance_valid(duel.court.matter) and duel.court.matter.obscures(eye, at):
		return false
	for effect in duel.court.get_node("DuelSpells").get_children():
		if effect.has_method("obscures") and effect.obscures(eye, at):
			return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, at, MASK)
	ray.hit_from_inside = true
	return duel.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func release(ev: CastEvent, effects: Array) -> void:
	if not _active() or ev.slot < 0 or ev.slot >= duel.score.size() or not strokes.has(ev.slot):
		return
	var started: Dictionary = strokes[ev.slot]
	if started.stroke != ev.stroke:
		return
	strokes.erase(ev.slot)
	var s := ev.spec
	if Friends.unwritten(duel, s.subject, s.payload):
		return
	if effects.is_empty() or not _alive(ev.slot) or ev.caster != duel.wizard(ev.slot) \
			or started.life != _life(ev.slot) or ev != (duel.casters[ev.slot] as Caster).last_event \
			or ev.fired_at < 0.0 or ev.auto_fired or ev.has_meta("shared_with") or ev.mana_before <= ev.mana_after \
			or s.backfire or not s.payload.is_empty() or s.quality != RecognitionResult.Quality.CLEAN \
			or s.polarity != RecognitionResult.Polarity.NORMAL or ev.result == null or ev.result.echo \
			or ev.result.glyphs.size() != 1 or Grammar.school_of(ev.result.subject()) != s.subject:
		return
	var path := Book.trace_of(ev.stroke)
	if path.size() < 3:
		return
	var key: String = s.subject
	if started.pages.has(key):
		var sample: Dictionary = started.pages[key]
		if sample.life == _life(ev.slot):
			_send(ev.slot, {"rival":sample.slot, "student":ev.slot, "learned":true, "school":key})
			pages[ev.slot].erase(key)
	for viewer in duel.score.size():
		if viewer == ev.slot or duel.same_team(ev.slot, viewer) or not _alive(viewer) \
				or not duel.court.can_read_trace(duel.wizard(viewer), ev.caster) or not _visible(viewer, ev.tip):
			continue
		if not pages.has(viewer):
			pages[viewer] = {}
		pages[viewer][key] = {"slot":ev.slot,"life":_life(viewer)}
		_send(viewer, {"rival":ev.slot, "student":viewer, "learned":false, "school":key, "line":path})


func _send(seat: int, page: Dictionary) -> void:
	if not relay_only and seat == 0:
		if duel.opts.has("rival_lesson"):
			var teacher := duel.court.get_node_or_null("RivalLesson")
			if teacher != null:
				teacher.example(page)
		receive(duel, seat, page)
	elif relay_only or duel.networked:
		for_seat.emit(seat, page)


## Private journal payload for just the witness. No statistics, position,
## path on disk, or character upgrades are accepted from a message.
static func receive(m: DuelMatch, seat: int, page: Variant) -> bool:
	if not is_instance_valid(m) or not is_instance_valid(m.court) or not page is Dictionary \
			or m.opts.coop or m.opts.school_lab or m.opts.get("dedicated", false) \
			or seat < 0 or seat >= m.score.size() or not is_same(page.get("student"), seat) \
			or not page.get("rival") is int or page.rival < 0 or page.rival >= m.score.size() \
			or page.rival == seat or m.same_team(seat, page.rival) or not page.get("learned") is bool \
			or not page.get("school") is String or Grammar.school(page.school).is_empty() or Friends.unwritten(m, page.school):
		return false
	if m.opts.get("replica", false) and page.school not in VfxData.arr("vfx.bolt_schools"):
		return false
	if page.learned:
		if not Ink.learn(page.school):
			return false
		if not m.headless():
			Glimpse.reward(m.court, page.school)
		return true
	var line: Variant = page.get("line")
	if not line is PackedVector2Array or line.size() < 3 or line.size() > Book.MAX_TRACE:
		return false
	for p: Vector2 in line:
		if not p.is_finite() or p.x < 0.0 or p.y < 0.0 or p.x > 1.0 or p.y > 1.0:
			return false
	if not m.headless() and not Ink.copied(page.school) and is_instance_valid(m.wizard(page.rival)):
		Glimpse.show_stroke(m.court, m.wizard(page.rival), line, page.school)
	return true
