extends "res://tests/duel_a_kit.gd"
## The gate of the fun plan (docs/plans/fun_plan_he.md, appendix A): the physical gags live in the social rooms. The same seed
## in a ranked room and in a quiet room plays to the same log, the same pushes and the same voxels with each switch of
## party.fun off and on. A new gag adds its switch there and is watched here with nothing to add.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Duel := preload("res://tests/duel_bot_kit.gd")
const ROOMS := {
	"ranked": {"arena": "library", "ranked": true},
	"ranked yard": {"arena": "courtyard", "ranked": true},
	"quiet market": {"arena": "bell_market"},
	"team market": {"arena": "bell_market", "party": true, "teams": true, "players": 4},
}


func _flat(v: Variant) -> Variant:
	if v is Object:
		return "slot %d" % (v as Fighter).slot if v is Fighter else v.get_class()
	if v is Dictionary:
		var out := {}
		for k in v:
			if k != "id":
				out[k] = _flat(v[k])
		return out
	return v.map(_flat) if v is Array else v


## One seeded round in a physics space of its own (duel_bot_kit: then the seed is all there is). Two bots fight; twice they
## put their pens down and seat 0 throws seat 1 at a bell (or a wall), looking along the line all the way.
func _play(o: Dictionary, seconds := 9.0) -> Dictionary:
	var opts := {"mode": "net", "dedicated": true, "round_s": 30.0, "final_test_at_s": 29.0, "seed": 41}
	opts.merge(o, true)
	await get_tree().process_frame
	var home := Duel.own_space(self)
	seed(41)
	var m := Kit.start(home, opts)
	m._fight()
	var bots := []
	for s in 2:
		bots.append(DuelBot.drive(m.court, m.casters[s], 4, 41))
	var knock: Knockback = m.court.knock
	var pushes := []
	var slams := [0]
	knock.pushed.connect(func(f, info): pushes.append(_flat(info.merged({"f": f}))))
	knock.slammed.connect(func(_f, _h, _w): slams[0] += 1)
	var goal := Vector3(8.0, 0, 0)
	var n := Vector3.LEFT
	var hz := Engine.physics_ticks_per_second
	for i in int(seconds * hz):
		if m.phase != "fight" or m.court.rules.over:
			break
		for start: int in [int(0.5 * hz), int(5.5 * hz)]:
			if not m.wizard(0).f.alive or not m.wizard(1).f.alive:
				continue
			if i == start:
				for b: DuelBot in bots:
					b.set_physics_process(false)
					b.input.move_axis = Vector2.ZERO
				if o.arena == "bell_market":
					# (One that still hangs there: their own stray spells ring them as well.)
					var whole: Array = m.court.relics.props.filter(func(p): return p.kind == "bell" and p.state == 0)
					if not whole.is_empty():
						goal = whole[0].foot
						n = -goal.normalized()
				m.wizard(1).f.teleport(goal + n * 2.7, true)
				m.wizard(0).f.teleport(goal + n * 2.9 + n.cross(Vector3.UP) * 1.7, true)
			elif i == start + 30:
				var at := m.wizard(1).f.torso.global_position
				SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + n * 1.1, "to": at,
					"size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 800100 + i})
			elif i == start + 210:
				for b: DuelBot in bots:
					b.set_physics_process(true)
			if i > start and i < start + 210:
				Bells.aim(m, 0, goal, 1)
		await Kit.steps(self, 1)
	var losses := []
	for s in m.score.size():
		losses.append(m.court.rules.voxels_lost(m.wizard(s)))
	var out := {"log": var_to_str(_flat(m.round_log)), "pushes": var_to_str(pushes), "record": var_to_str(_flat(knock.record)), "voxels": losses,
		"slams": slams[0], "listeners": knock.slammed.get_connections().size() - 1, "bodies": m.court.wizards.map(func(w): return w.f.torso.global_position),
		"rows": Bells.rows(m, "body_bell").size(), "n": pushes.size()}
	await Kit.close(self, m)
	home.queue_free()
	return out


const PLAYED := ["log", "pushes", "record", "voxels", "bodies"]


## `off`: every round this room has played with nothing on. A room has, now and then, a second one: with no switch
## touched at all 2 of 14 repeats of the quiet market came out 1.5 mm apart (31 Dec; the ranked yard 0 of 14 then, but it
## needed a second go in a later run of this suite). Why is not known: the same seed is not quite the same round. So a round
## that is unlike is played again, with nothing on and with the switch: it has to be, to the bit, one that is played without it. A
## switch that is felt is felt every time, and fails.
func _alike(room: String, off: Array, id: String) -> Dictionary:
	var b: Dictionary
	for go in 4:
		if go > 0:
			_set_all(false)
			off.append(await _play(ROOMS[room]))
		_set_all(id == "")
		if id != "":
			Bells.gag(id, true)
		b = await _play(ROOMS[room])
		if off.any(func(a): return PLAYED.all(func(k): return a[k] == b[k])):
			if go > 0:
				print("   %s with %s: alike at go %d" % [room, id if id != "" else "all", go + 1])
			return b
	_same(off[0], b, room + " with " + (id if id != "" else "all"))
	return b


func _same(a: Dictionary, b: Dictionary, what: String) -> void:
	for key in PLAYED:
		t.check(a[key] == b[key], "%s: the same %s%s" % [what, key, "" if key != "bodies" else ", apart by %s m" % [range(a.bodies.size()).map(func(i): return a.bodies[i].distance_to(b.bodies[i]))]])


func _set_all(on: bool) -> void:
	for id: String in Tuning.value("party.fun"):
		Bells.gag(id, on)


func test_every_gag_is_a_plain_switch() -> void:
	var table: Dictionary = Tuning.value("party.fun")
	t.check(not table.is_empty(), "there are gags")
	for id: String in table:
		t.check(table[id] is bool, id + " is on or off")
		t.check(preload("res://scripts/duel/party_rules.gd").gag(id) == table[id], id)
	t.check(not preload("res://scripts/duel/party_rules.gd").gag("no_such_gag"), "an unknown gag is off")


func test_ranked_and_quiet_rooms_play_the_same_whatever_is_switched() -> void:
	var before: Dictionary = Tuning.value("party.fun").duplicate()
	for name_: String in ROOMS:
		_set_all(false)
		var off := await _play(ROOMS[name_])
		var plain := [off]
		var on := await _alike(name_, plain, "")
		print("   %s: %d pushes, voxels %s, slams %d" % [name_, off.n, off.voxels, off.slams])
		t.check(off.n > 0, name_ + ": somebody was pushed")
		t.eq(on.slams + off.slams, 0, name_ + ": no aimed throw at all")
		t.eq(on.rows, 0, name_ + ": no bell for a body")
		t.eq(on.listeners, 0, name_ + ": nobody listens for a slam")
		if (Tuning.value("party.fun") as Dictionary).size() > 1:
			for id: String in before:
				# (The maps' special things are never placed in these rooms: all of them on at once, above, is enough.)
				if not id in preload("res://scripts/ordan/maps/map_things.gd").KINDS:
					await _alike(name_, plain, id)
	for id: String in before:
		Bells.gag(id, before[id])


## The comparison itself can fail: the same two rounds in a social room, where the switch is felt, are never alike.
func test_a_switch_that_is_felt_is_found() -> void:
	var off := {}
	for on: bool in [false, true, true]:
		_set_all(false)
		Bells.gag("body_bell", on)
		var b := await _play({"arena": "bell_market", "party": true})
		if off.is_empty():
			off = b
		else:
			t.check(not PLAYED.all(func(k): return off[k] == b[k]), "unlike")
	_set_all(true)


## The same script in a social market does ring it: the comparison above is not of two empty rooms.
func test_the_same_throws_do_ring_a_social_bell() -> void:
	var found := {}
	for on: bool in [false, true]:
		Bells.gag("body_bell", on)
		found[on] = await _play({"arena": "bell_market", "party": true})
		print("   social, switch %s: slams %d, bells by a body %d" % [on, found[on].slams, found[on].rows])
	Bells.gag("body_bell", true)
	t.check(found[false].slams > 0 and found[false].rows == 0, "off: he meets the bell, it stays silent")
	t.check(found[true].rows > 0, "on: it rings")
	t.check(found[false].log != found[true].log, "and the round is another one")
