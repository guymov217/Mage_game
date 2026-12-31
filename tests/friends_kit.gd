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
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	await Kit.wait_phase(holder, m, "fight", 60)
	await Kit.steps(holder, 40)
	return m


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
	await draw(holder, m, seat, st)
	if cs.charge != null:
		cs.fire({"point":at})
	return cs.last_event if cs.last_event != before else null


static func put(m: DuelMatch, slot: int, at: Vector3) -> void:
	m.wizard(slot).f.teleport(at, true)
