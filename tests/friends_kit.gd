extends RefCounted
## Shared by the suites of friends' rooms (test_friends_*): a room of bots on one machine whose bots keep still, and a
## stroke drawn through the seat's own hand, whichever seat it is.
const Kit := preload("res://tests/duel_c_kit.gd")
const ROOM := {"mode":"bot", "foe":"bot", "bot_tier":2, "party":true, "training":true, "players":4, "arena":"lake",
	"full_magic":true, "round_s":120.0, "final_test_at_s":110.0}
const CLEAN := RecognitionResult.Quality.CLEAN


static func options(o := {}) -> Dictionary:
	var out := ROOM.duplicate()
	out.merge(o, true)
	return out


## The fight has begun; nobody moves by himself and no pulse of the arena comes.
static func room(holder: Node, o := {}) -> DuelMatch:
	var m := Kit.start(holder, options(o))
	quiet(m)
	if m.opts.arena == "lake" and not o.get("cover", false):
		open_ice(m)
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	await Kit.wait_phase(holder, m, "fight", 60)
	await Kit.steps(holder, 40)
	return m


## The screens, beacons and low walls of the lanes stop nothing here (they keep their place in every list).
static func open_ice(m: DuelMatch) -> void:
	for b: Breakable in m.court.screens + m.court.columns + m.court.low_walls:
		b.collision_layer = 0
	for b: Node in m.court.get_tree().get_nodes_in_group(&"party_furniture"):      # (nor do the ice cutters' sled and bench)
		if m.court.is_ancestor_of(b) and b.get(&"style") in ["sled", "bench"]:
			(b as Breakable).collision_layer = 0


## Nothing of the court and nobody else between the two, for a bolt as broad as a hand.
static func clear(m: DuelMatch, from: Vector3, to: Vector3, but: Array = []) -> bool:
	var space := m.court.get_world_3d().direct_space_state
	var side := (to - from).slide(Vector3.UP).normalized().cross(Vector3.UP) * 0.3
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + off, to + off, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)).is_empty():
			return false
	for w: Wizard in m.court.wizards:
		var at := w.f.torso.global_position
		if w.slot not in but and Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < 0.9:
			return false
	return true


## A place `gap` from `at` where seat `slot` can stand and has a clear shot at it (at `up` over the floor there).
static func place(m: DuelMatch, slot: int, at: Vector3, gap: float, up := 0.5, but: Array = []) -> Vector3:
	at = at.slide(Vector3.UP)
	for i in 16:
		var spot := at + Vector3.BACK.rotated(Vector3.UP, i * PI / 8.0) * gap
		if absf(spot.x) < 9.0 and absf(spot.z) < 9.0 and clear(m, spot + Vector3.UP * 1.25, at + Vector3.UP * up + (spot - at).normalized() * 0.9, but + [slot]) \
				and clear(m, spot + Vector3(0.4, 1.8, 0), spot + Vector3(0.4, 0.15, 0), range(4)) and clear(m, spot + Vector3(-0.4, 1.8, 0), spot + Vector3(-0.4, 0.15, 0), range(4)):
			return spot
	push_error("no clear place round %s" % at)
	return at + Vector3.BACK * gap


static func quiet(m: DuelMatch) -> void:
	for b: Node in m.training_bots + ([m.bot] if m.bot != null else []):
		b.set_physics_process(false)
	var rules := m.court.get_node_or_null("PartyRules")
	if rules != null:
		rules.set_physics_process(false)
	for s in m.inputs.size():
		var ci: CasterInput = m.inputs[s]
		ci.human = false
		ci.frame_clock = true
		ci.move_axis = Vector2.ZERO
		m.cams[s].frame_clock = true
		m.casters[s].charge_max_s = 30.0


static func home(m: DuelMatch) -> Node:
	return m.court.get_node_or_null("FriendsMagic")


## A clean stroke of `ids` (schools) as this seat's own reader reads it, or null.
static func stroke(m: DuelMatch, seat: int, ids: Array, form: String, o := {}) -> Stroke:
	var cs: Caster = m.casters[seat]
	var symbols: Array = ids.map(func(id): return String(Grammar.school(id).symbol))
	var pen := StrokeSynth.new(int(o.get("seed", 643)))
	for i in 60:
		var d := {"symbols":symbols, "ending":form, "size":0.25, "speed":1.2, "noise":0.0, "comma_s":0.55, "events":true}
		d.merge(o, true)
		var st: Stroke = pen.draw(d)
		var r := cs.recognizer.recognize(st, cs.read_opts())
		if r.ending == form and r.quality == CLEAN and r.glyphs.size() == ids.size() \
				and range(ids.size()).all(func(k): return Grammar.school_of(r.glyphs[k]) == ids[k]):
			return st
	return null


static func draw(holder: Node, m: DuelMatch, seat: int, st: Stroke) -> void:
	var ci: CasterInput = m.inputs[seat]
	ci.press(ci.wand_hand())
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while true:
		fr += 1
		var tt := float(fr) / 120.0
		while i < st.size() and st.times[i] <= tt:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await holder.get_tree().physics_frame
		if tt >= end_t and i >= st.size():
			break
	ci.unpress(ci.wand_hand())
	await holder.get_tree().physics_frame


## Draws and lets go at `at`. The event that left the wand, or null.
static func cast(holder: Node, m: DuelMatch, seat: int, ids: Array, form: String, at: Vector3, o := {}) -> CastEvent:
	var st := stroke(m, seat, ids, form, o)
	if st == null:
		return null
	var cs: Caster = m.casters[seat]
	cs.pool.mana = Tuning.f("mana.max")
	cs.pool.focus = Tuning.f("focus.max")
	var before := cs.last_event
	for i in 240:      # (the wand rests a moment after the last one)
		if m.inputs[seat].can_begin(m.inputs[seat].wand_hand()):
			break
		await holder.get_tree().physics_frame
	await draw(holder, m, seat, st)
	if cs.charge != null:
		cs.fire({"point":at})
	return cs.last_event if cs.last_event != before else null


static func put(m: DuelMatch, slot: int, at: Vector3) -> void:
	m.wizard(slot).f.teleport(at, true)
