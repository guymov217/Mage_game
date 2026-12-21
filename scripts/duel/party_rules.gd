extends Node
## Casual arena pulses. Everyone draws the same warning from the round clock.
## Only the offline referee or network authority moves parts, once per pulse.

const PULSES := ["pull", "launch", "repel"]
const SURPRISES := ["whirl", "leap", "rush"]

var duel: DuelMatch
var _last := -1


## Index counts from zero within this round. Keep the just-fired event for
## a brief afterglow, then show the next countdown. No client-owned timer.
static func cue(round_i: int, clock: float, match_seed := 0, seats := 2) -> Dictionary:
	var first := Tuning.f("party.first_s")
	var interval := Tuning.f("party.interval_s")
	var i := maxi(0, floori((clock - first - Tuning.f("party.after_s")) / interval) + 1)
	# Six pulses fit in 45 s. Duels teach the original three first.
	# Larger parties alternate them with surprises from the second pulse.
	# Pure indexing keeps late snapshots and warnings in sync without RNG state.
	var k := i % (PULSES.size() + SURPRISES.size())
	var surprise := k >= PULSES.size() if seats == 2 else (k % 2 == 1)
	var turn := k if seats == 2 else (k >> 1)
	var id: String = PULSES[posmod(round_i - 1 + turn, PULSES.size())]
	if surprise:
		var step := 1 if (match_seed & 1) == 0 else -1
		var first_special := posmod((match_seed >> 1) + round_i - 1, SURPRISES.size())
		# The last pulse lands at 44 s. Leave time for the replenished
		# spells and dashes to matter, even in a close final test.
		if SURPRISES[posmod(first_special - step, SURPRISES.size())] == "rush":
			step = -step
		id = SURPRISES[posmod(first_special + step * turn, SURPRISES.size())]
	return {"id": id, "index": i, "due": first + i * interval - clock}


static func current(m: DuelMatch) -> Dictionary:
	return cue(m.round_i, m.clock, int(m.opts.get("seed", 0)), m.score.size())


## Camera yaw is part of every seat's snapshot. Ignore pitch, so the
## player can choose a landing direction while aiming up or down.
static func facing(m: DuelMatch, slot: int) -> Vector3:
	var yaw: float = m.cams[slot].yaw
	return Vector3(sin(yaw), 0.0, cos(yaw))


static func _authority(m: DuelMatch) -> bool:
	return m.opts.get("party", false) and not m.opts.get("ranked", false) and not m.opts.get("replica", false)


static func attach(m: DuelMatch) -> Node:
	if not _authority(m):
		return null
	var existing := m.court.get_node_or_null("PartyRules")
	if existing != null:
		return existing
	var rules := new()
	rules.name = "PartyRules"
	rules.duel = m
	m.court.add_child(rules)
	return rules


## The live center is also used by presentation on replicas. Eliminated
## spectators no longer move the focus of the field for surviving players.
static func center(m: DuelMatch) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for w: Wizard in m.court.wizards:
		if not m.is_out(w.slot) and w.f.alive and is_instance_valid(w.f.torso):
			sum += w.f.torso.global_position
			n += 1
	return sum / float(maxi(n, 1))


func _physics_process(_dt: float) -> void:
	if duel.court != get_parent() or duel.decided or duel.phase not in ["fight", "final_test"] \
			or duel.court.rules.over or not _authority(duel):
		return
	var event := current(duel)
	if event.due > 1e-6 or event.index <= _last:
		return
	_last = event.index
	var live := []
	for w: Wizard in duel.court.wizards:
		if not duel.is_out(w.slot) and w.f.alive and is_instance_valid(w.f.torso):
			live.append(w)
	if live.size() < 2:
		return
	duel._log("party", {"id": event.id, "index": _last})
	var origin := center(duel)
	for w: Wizard in live:
		if duel.opts.open_arena and duel.protected_until[w.slot] > duel.clock:
			continue
		if event.id == "rush":
			duel.casters[w.slot].pool.mana = Tuning.f("mana.max")
			var dash := DuelDodge.of(w)
			if dash != null:
				dash.refill.clear()
				dash.charges = Tuning.i("defense.dodge_charges")
			continue
		if DuelDodge.passing(w.f):
			duel._log("pulse_dodged", {"index": _last, "slot": w.slot})
			continue
		if event.id == "leap":
			_slide(w.f, facing(duel, w.slot), Tuning.f("party.leap_mps"), INF, Tuning.f("party.leap_up_mps"))
			continue
		if event.id == "launch":
			_push(w.f, Vector3.UP * Tuning.f("party.launch_mps"))
			continue
		# Resolve every direction from the same snapshot. At the exact
		# center use the seat's radial direction for the outward pulse.
		var axis := origin - w.f.torso.global_position
		axis.y = 0.0
		var gap := axis.length()
		if gap > 1e-6:
			axis /= gap
		else:
			axis = -(duel.court.spawns[w.slot] as Marker3D).position.normalized()
		if event.id == "whirl":
			_slide(w.f, Vector3(-axis.z, 0, axis.x), Tuning.f("party.whirl_mps"), INF)
		elif event.id == "pull":
			_slide(w.f, axis, Tuning.f("party.pull_mps"), gap)
		else:
			_slide(w.f, -axis, Tuning.f("party.repel_mps"), INF)


## Fighter.reel eases linearly to rest, so free travel is speed * time / 2.
## Leave space at the midpoint and at the ward. Cover can still intercept.
func _slide(f: Fighter, axis: Vector3, speed: float, room: float, lift := 0.0) -> void:
	var ward := duel.court.ward
	var at := f.torso.global_position
	if absf(axis.x) > 1e-6:
		room = minf(room, ((ward.x1 if axis.x > 0.0 else ward.x0) - at.x) / axis.x)
	if absf(axis.z) > 1e-6:
		room = minf(room, ((ward.z1 if axis.z > 0.0 else ward.z0) - at.z) / axis.z)
	var free := maxf(0.0, room - Tuning.f("party.clearance_m"))
	var travel_s := maxf(Tuning.f("knockback.reel_s") * 0.5, 2.0 * lift / f.gravity)
	_push(f, axis * minf(speed, free / travel_s) + Vector3.UP * lift)


## Give each attached part the same change in speed, scaled by its own mass.
## Respect the same momentum budget as spells, including other hits this step.
static func _push(f: Fighter, wish: Vector3) -> void:
	if wish.is_zero_approx():
		return
	var dv := Knockback._cap(f, wish)
	if dv.is_zero_approx():
		return
	if f.state == "stand":
		if dv.y > 0.0:
			# Release planted soles for the ballistic flight. Otherwise
			# Fighter's stance controller pulls him to earth next step.
			f.jump_t = maxf(f.jump_t, 2.0 * dv.y / f.gravity)
		if dv.x != 0.0 or dv.z != 0.0:
			f.reel(Vector3(dv.x, 0, dv.z), Tuning.f("knockback.reel_s"))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		p.apply_central_impulse(dv * p.mass)
