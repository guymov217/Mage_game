extends Node
## Casual arena pulses. Everyone draws the same warning from the round clock.
## Only the offline referee or network authority moves parts, once per pulse.

const Dance := preload("res://scripts/duel/party_dance.gd")
const PULSES := ["pull", "launch", "repel"]
const SURPRISES := ["whirl", "leap", "rush"]
const EXTRAS := ["spark", "quake"]
const BEATS := 6  # Three original pulses and three surprises.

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
	var k := i % BEATS
	# A long open match rotates the deck at each new phrase.
	round_i += floori(float(i) / BEATS)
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


## Keep the six original beats. Two half-beats fit between them, with
## a full second of quiet on each side of the warning and its afterglow.
## A two-seat party gets its three original pulses first.
static func schedule(round_i: int, clock: float, match_seed: int, seats: int, open_arena: bool) -> Dictionary:
	var beat := cue(round_i, clock, match_seed, seats)
	var cycle := floori(float(beat.index) / BEATS)
	var turn := int(beat.index) % BEATS
	var half := Tuning.f("party.interval_s") * 0.5
	var before := [3, 5] if seats == 2 else [2, 4]
	beat.index += cycle * EXTRAS.size()
	for n in EXTRAS.size():
		if turn < before[n]:
			break
		if turn == before[n] and beat.due > half - Tuning.f("party.after_s"):
			beat.due -= half
			beat.id = EXTRAS[posmod(match_seed + round_i - 1 + cycle + n, EXTRAS.size())]
			break
		beat.index += 1
	# One extra half-beat in short rounds two and three. Insert it after
	# the opening pulse without changing the time or draw of any later one.
	# Derive its index from the clock even when a guest missed the warning.
	if round_i in [2, 3] and not open_arena and seats in [2, 3, 4] and beat.index > 0:
		if beat.index == 1 and beat.due > half - Tuning.f("party.after_s"):
			beat.due -= half
			beat.id = "crab" if round_i == 2 else "rebound"
		else:
			beat.index += 1
	if open_arena:
		# Large open rooms get a dance in the quiet gap *between*
		# phrases. Number it even when the entrance filter hides it,
		# and preserve the original spark carrier rotation.
		if seats in [6, 7, 8] and cycle > 0:
			beat.phrase = cycle
			beat.index += cycle
			if turn == 0 and beat.due > half - Tuning.f("party.after_s") \
					and clock + beat.due - half < Tuning.f("open.match_s") - 0.00001:
				beat.id = "dance"
				beat.index -= 1
				beat.due -= half
		# Give the creature an uncontested entrance. The next beat remains
		# anchored to the same time, including on clients joining mid-cue.
		var period := Tuning.f("open.creature_every_s")
		var at: float = clock + beat.due
		var entry := roundf(at / period) * period
		if entry > 0.0 and entry < Tuning.f("open.match_s") \
				and at + Tuning.f("party.after_s") > entry - Tuning.f("open.creature_warning_s") \
				and at - Tuning.f("party.warning_s") < entry + Tuning.f("open.creature_grace_s"):
			beat.id = ""
	return beat


static func shielded(m: DuelMatch, slot: int) -> bool:
	return m.opts.get("open_arena", false) and m.protected_until[slot] > m.clock


## The spark advances in seat order past departures, deaths and shielded
## entrants. No hidden random draw or separate network timer.
static func current(m: DuelMatch) -> Dictionary:
	var match_seed := int(m.opts.get("seed", 0))
	var seats := m.score.size()
	var beat := schedule(m.round_i, m.clock, match_seed, seats, m.opts.get("open_arena", false))
	if beat.id == "dance" and not Dance.enabled(m):
		beat.id = ""
	if m.court.things != null and m.court.things.quiet(m.clock + beat.due):
		beat.id = ""
	# Leave custom short rounds without a Ward an ordinary spark.
	if beat.id == "rebound" and m.clock + beat.due >= m.final_test_at_s() - 0.00001:
		beat.id = "spark"
	if beat.id in ["spark", "rebound"]:
		var cycle := int(beat.get("phrase", floori(float(beat.index) / (BEATS + EXTRAS.size()))))
		var first := posmod((match_seed >> 1) + m.round_i - 1 + cycle, seats)
		# Give a different wizard the early spark when everyone is up.
		if beat.id == "rebound":
			first = (first + 1) % seats
		for offset in seats:
			var slot := (first + offset) % seats
			if not m.is_out(slot) and not shielded(m, slot):
				beat.holder = slot
				return beat
		beat.id = ""
	return beat


static func spark_strength(origin: Vector3, target: Vector3) -> float:
	var r := Tuning.f("party.spark_radius_m")
	var d := Vector2(target.x - origin.x, target.z - origin.z)
	return maxf(0.0, 1.0 - d.length_squared() / (r * r))


## Camera yaw is part of every seat's snapshot. Ignore pitch, so the
## player can choose a landing direction while aiming up or down.
static func facing(m: DuelMatch, slot: int) -> Vector3:
	var yaw: float = m.cams[slot].yaw
	return Vector3(sin(yaw), 0.0, cos(yaw))


static func _authority(m: DuelMatch) -> bool:
	return m.opts.get("party", false) and not m.opts.get("ranked", false) and not m.opts.get("replica", false)


## The physical gags of the social rooms, one switch each (party.fun). They
## are asked only behind _authority, so ranked and quiet rooms never see one.
static func gag(id: String) -> bool:
	return bool((Tuning.value("party.fun") as Dictionary).get(id, false))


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
	# Keep the same impulse rules in the lab without random arena pulses.
	if m.opts.get("school_lab", false):
		rules.set_physics_process(false)
	return rules


## The live center is also used by presentation on replicas. Eliminated
## spectators no longer move the focus of the field for surviving players.
static func center(m: DuelMatch) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for w: Wizard in m.court.wizards:
		if not m.is_out(w.slot) and not shielded(m, w.slot) and w.f.alive and is_instance_valid(w.f.torso):
			sum += w.f.torso.global_position
			n += 1
	return sum / float(maxi(n, 1))


func _physics_process(_dt: float) -> void:
	if duel.court != get_parent() or duel.decided or duel.phase not in ["fight", "final_test"] \
			or duel.court.rules.over or not _authority(duel):
		return
	var event := current(duel)
	if event.id == "" or event.due > 1e-6 or event.index <= _last:
		return
	_last = event.index
	var live := []
	for w: Wizard in duel.court.wizards:
		if not duel.is_out(w.slot) and not shielded(duel, w.slot) and w.f.alive and is_instance_valid(w.f.torso):
			live.append(w)
	if live.size() < 2:
		return
	var holder := int(event.get("holder", -1))
	duel._log("party", {"id": event.id, "index": _last, "holder": holder})
	if event.id == "dance":
		var lanes := Dance.plan(duel, true)
		for slot: int in lanes:
			var f := duel.wizard(slot).f
			# Each partner was checked on the same tick. A dodge,
			# protected arrival or blocked lane cancels both steps.
			if RuneTrap.claim_control(f, Tuning.f("knockback.reel_s")):
				_slide(f, lanes[slot], Dance.SPEED, INF, Dance.LIFT)
		return
	if event.id == "rebound":
		_rebound(holder)
		return
	var origin := duel.wizard(holder).f.torso.global_position if holder >= 0 else center(duel)
	for w: Wizard in live:
		if w.slot == holder:
			continue
		if event.id == "rush":
			duel.casters[w.slot].pool.mana = Tuning.f("mana.max")
			var dash := DuelDodge.of(w)
			if dash != null:
				dash.refill.clear()
				dash.charges = Tuning.i("defense.dodge_charges")
			continue
		var strength := spark_strength(origin, w.f.torso.global_position) if event.id == "spark" else 1.0
		if strength <= 0.0:
			continue
		if DuelDodge.passing(w.f):
			duel._log("pulse_dodged", {"index": _last, "slot": w.slot})
			continue
		if event.id in ["quake", "crab"]:
			if w.airborne():
				duel._log("pulse_jumped", {"index": _last, "slot": w.slot})
			elif event.id == "crab":
				# Sidestep to camera right, with a low hop to free planted feet.
				_slide(w.f, facing(duel, w.slot).cross(Vector3.UP), Tuning.f("party.quake_mps"), INF, Tuning.f("party.spark_lift_mps"))
			else:
				_slide(w.f, -facing(duel, w.slot), Tuning.f("party.quake_mps"), INF, Tuning.f("party.quake_lift_mps"))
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
		if event.id == "spark":
			_slide(w.f, -axis, strength * Tuning.f("party.spark_mps"), INF, strength * Tuning.f("party.spark_lift_mps"))
		elif event.id == "whirl":
			_slide(w.f, Vector3(-axis.z, 0, axis.x), Tuning.f("party.whirl_mps"), INF)
		elif event.id == "pull":
			_slide(w.f, axis, Tuning.f("party.pull_mps"), gap)
		else:
			_slide(w.f, -axis, Tuning.f("party.repel_mps"), INF)


## A short-party return. Sample every lane before moving anyone. A guard
## simply aims the free Ward at the carrier. No charge, mana or extra hit.
## The warning can forecast aim and cover from the current pose. Only the
## authority has the precise dodge window and can commit the result.
static func rebound_plan(m: DuelMatch, holder: int, resolve := false) -> Dictionary:
	var plan := {"holder":holder, "arrows":{}, "guards":{}, "dodges":[], "sender":-1}
	if holder < 0 or holder >= m.score.size() or m.is_out(holder) or shielded(m, holder):
		return plan
	var carrier := m.wizard(holder).f
	if not carrier.alive or not is_instance_valid(carrier.torso) or carrier.state != "stand":
		return plan
	var start := carrier.torso.global_position
	var space := m.court.get_world_3d().direct_space_state
	var best := 0.0
	for slot in m.score.size():
		if slot == holder or m.is_out(slot) or shielded(m, slot):
			continue
		var w := m.wizard(slot)
		if not w.f.alive or not is_instance_valid(w.f.torso) or w.f.state != "stand":
			continue
		var target := w.f.torso.global_position
		var strength := spark_strength(start, target)
		var out := (target - start).slide(Vector3.UP).normalized()
		if strength <= 0.0 or out.is_zero_approx():
			continue
		var ray := PhysicsRayQueryParameters3D.create(start, target, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		ray.hit_from_inside = true
		if not space.intersect_ray(ray).is_empty():
			continue
		if resolve and DuelDodge.passing(w.f):
			plan.dodges.append(slot)
			continue
		var pane := DuelWard.of(w)
		if pane != null and pane.up and not pane.sealed and pane.hp > 0.0 and pane.covers_dir(out):
			plan.guards[slot] = -out * strength
			# Highest falloff means closest in the horizontal plane.
			# Seat order breaks a tie. A pile of Wards can only bounce once.
			if strength > best:
				best = strength
				plan.sender = slot
		else:
			plan.arrows[slot] = out * strength
	if plan.sender >= 0:
		if resolve and DuelDodge.passing(carrier):
			plan.dodges.append(holder)
		else:
			plan.arrows[holder] = plan.guards[plan.sender]
	return plan


func _rebound(holder: int) -> void:
	var plan := rebound_plan(duel, holder, true)
	for slot: int in plan.dodges:
		duel._log("pulse_dodged", {"index":_last, "slot":slot})
	if plan.sender >= 0:
		duel._log("spark_return", {"index":_last, "slot":plan.sender, "holder":holder,
			"guards":plan.guards.size(), "dodged":not plan.arrows.has(holder)})
	for slot: int in plan.arrows:
		var arrow: Vector3 = plan.arrows[slot]
		var k := arrow.length()
		_slide(duel.wizard(slot).f, arrow.normalized(), k * Tuning.f("party.quake_mps"),
			INF, k * Tuning.f("party.spark_lift_mps"))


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
