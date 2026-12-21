extends Node
## Casual arena pulses. Everyone draws the same warning from the round clock.
## Only the offline referee or network authority moves parts, once per pulse.

const PULSES := ["pull", "launch", "repel"]

var duel: DuelMatch
var _last := -1


## Index counts from zero within this round. Keep the just-fired event for
## a brief afterglow, then show the next countdown. No client-owned timer.
static func cue(round_i: int, clock: float) -> Dictionary:
	var first := Tuning.f("party.first_s")
	var interval := Tuning.f("party.interval_s")
	var i := maxi(0, floori((clock - first - Tuning.f("party.after_s")) / interval) + 1)
	var id: String = PULSES[posmod(round_i - 1 + i, PULSES.size())]
	return {"id": id, "index": i, "due": first + i * interval - clock}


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
	var event := cue(duel.round_i, duel.clock)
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
		if event.id == "pull":
			_slide(w.f, axis, Tuning.f("party.pull_mps"), gap)
		else:
			_slide(w.f, -axis, Tuning.f("party.repel_mps"), INF)


## Fighter.reel eases linearly to rest, so free travel is speed * time / 2.
## Leave space at the midpoint and at the ward. Cover can still intercept.
func _slide(f: Fighter, axis: Vector3, speed: float, room: float) -> void:
	var ward := duel.court.ward
	var at := f.torso.global_position
	if absf(axis.x) > 1e-6:
		room = minf(room, ((ward.x1 if axis.x > 0.0 else ward.x0) - at.x) / axis.x)
	if absf(axis.z) > 1e-6:
		room = minf(room, ((ward.z1 if axis.z > 0.0 else ward.z0) - at.z) / axis.z)
	var free := maxf(0.0, room - Tuning.f("party.clearance_m"))
	_push(f, axis * minf(speed, 2.0 * free / Tuning.f("knockback.reel_s")))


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
		else:
			f.reel(dv, Tuning.f("knockback.reel_s"))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		p.apply_central_impulse(dv * p.mass)
