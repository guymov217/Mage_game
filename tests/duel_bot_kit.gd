extends RefCounted
## One round, the real controller and both inputs. Used by the gate and
## ungated 20-seed balance probes. Returns values with no scene references.

const RolledSize := preload("res://scripts/duel/pairs/rolled_size.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const PairCast := preload("res://scripts/duel/pairs/pair_cast.gd")


## A place with a physics space of its own. Matches that share a space do not start alike: the engine hands the second one the body numbers the
## first gave back, in another order, and solves a man's joints in the order of those numbers. That is 0.04 to 0.15 mm on the first step.
static func own_space(parent: Node) -> SubViewport:
	var home := SubViewport.new()
	home.own_world_3d = true
	home.size = Vector2i(64, 64)
	home.render_target_update_mode = SubViewport.UPDATE_DISABLED
	parent.add_child(home)
	return home


## Diagnostic only. A unique projectile may wash a sleeve without
## dealing a blow. Count once per paid cast that reaches the rival,
## even if the cast launches several pieces. Never add it to hits/dmg.
static func watch_projectiles(m: DuelMatch) -> Array:
	var contacts := [{}, {}]
	var seen := {}
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
		if p.ward_hit or not info.get("first", false) or not info.get("body", false) or info.get("curtain", false):
			return
		if seen.has(p.cast) or not p.has_meta(&"unique_pair"):
			return
		var cast: Variant = p.get_meta(&"unique_pair")
		if not is_instance_valid(cast) or not cast is PairCast or cast.retired or cast.cast_id != p.cast:
			return
		if cast.ev.get_meta(&"unique_pair", -1) != p.cast or not is_instance_valid(p.caster) or cast.source != p.caster:
			return
		var f := info.get("fighter") as Fighter
		var slot := p.caster.slot
		if not is_instance_valid(f) or slot not in [0, 1] or f.slot != 1 - slot or cast.blocked.has(f.get_instance_id()):
			return
		var id: String = cast.spec.subject + "+" + cast.spec.payload
		if cast.has_meta(&"rolled_receipt"):
			# The material owns the piece. Only the matching paid parent
			# gets credit, once, and a sweep still does not imply a wound.
			var paid := cast.get_parent() as RolledSize
			if not is_instance_valid(paid) or paid.retired or paid.actor != cast or paid.settled != id:
				return
			if paid.cast_id != p.cast or paid.ev != cast.ev or paid.spec != cast.ev.spec or paid.source != p.caster:
				return
			if not is_same(paid.blocked, cast.blocked) or not is_same(paid.told, cast.told):
				return
			id = paid.spec.subject + "+" + paid.spec.payload
			if id != cast.get_meta(&"rolled_receipt"):
				return
		var row: Dictionary = contacts[slot]
		row[id] = int(row.get(id, 0)) + 1
		seen[p.cast] = true)
	return contacts


## With reverse, A plays slot 1. Keep match and seat seeds unchanged and
## leave every result indexed by the actual slot (including winner_slot). `book`: symbols for both seats in place of the seven.
static func play(parent: Node, a: int, b: int, sd: int, seconds: float, beginner := false, reverse := false, book := [], pair_menu: Variant = null) -> Dictionary:
	var left_tier := b if reverse else a
	var right_tier := a if reverse else b
	var left_profile: Dictionary = Tuning.value("bot.beginner") if beginner and reverse else {}
	var m := DuelMatch.start(parent, {"seed": sd, "book": book, "round_s": seconds, "headless": true, "max_rounds": 1,
		"bot_tier": right_tier, "foe": "beginner" if beginner and not reverse else "bot"})
	var left := DuelBot.drive(m.court, m.casters[0], left_tier, DuelMatch.round_seed(sd, 1), left_profile)
	var right := m.bot
	var hits := [0, 0]
	for slot in 2:
		var w := m.wizard(slot)
		w.f.hit_taken.connect(func(_f: Fighter, _res: Dictionary) -> void: hits[slot] += 1)
	# What the unique pairs did: how many each seat released, and the voxels their blows took off the other.
	var pairs := [{}, {}]
	var contacts := watch_projectiles(m)
	m.court.hits.landed.connect(func(ev: HitEvent, f: Fighter, _p: VoxelPart, res: Dictionary) -> void:
		if ev.has_meta(&"pair") and f.slot in [0, 1] and ev.caster_id in [0, 1] and ev.caster_id != f.slot:
			var row: Dictionary = pairs[ev.caster_id]
			var id: String = ev.get_meta(&"pair")
			row[id + " hits"] = int(row.get(id + " hits", 0)) + 1
			row[id + " dmg"] = snappedf(float(row.get(id + " dmg", 0.0)) + float(res.get("dmg", 0.0)), 0.01))
	var u := m.court.get_node_or_null("UniquePairs")
	if u != null:
		if pair_menu != null:
			u.set_meta(&"bot_pair_menu", pair_menu.duplicate())
		if pair_menu == ["sound+light"] and OS.get_environment("ORDAN_WET_LANE") == "1":
			_wet_lane(m, u, left, right, sd)
		# A paid shot may miss without ever emitting a contact or an art cue.
		# UniquePairs attaches the event and slot before parenting each shot.
		u.child_entered_tree.connect(func(c: Node) -> void:
			if c is PairCast and c.ev.has_meta(&"unique_pair") and is_instance_valid(c.source):
				var row: Dictionary = pairs[c.source.slot]
				var id: String = c.spec.subject + "+" + c.spec.payload
				if pair_menu != null and id not in pair_menu and OS.get_environment("ORDAN_MENU_TRACE") == "1":
					var seat: DuelBot = left if c.source.slot == 0 else right
					var event: CastEvent = c.ev
					print("FOREIGN_PAID ", JSON.stringify({"seed": sd, "slot": event.slot, "pair": id,
						"recipe": seat._intent, "history": seat.history.slice(-12), "result": event.result.to_dict(),
						"packet": event.stroke.to_net(), "opts": seat.caster.read_opts(), "form": event.spec.form,
						"mana": [event.mana_before, event.mana_after], "charged": event.charged_at,
						"drawn": event.time, "fired": event.fired_at, "auto": event.auto_fired}))
				row[id] = int(row.get(id, 0)) + 1)
	var time_cap := seconds + Tuning.f("duel.bow_timeout_s") + 1.0
	var ended: bool = await Kit.wait_phase(parent, m, "over", int(ceil(time_cap * Engine.physics_ticks_per_second)))
	var result := m.last.duplicate(true)
	result["ended"] = ended
	result["hits"] = hits
	result["history"] = [left.history, right.history]
	result["pairs"] = pairs
	result["pair_contacts"] = contacts
	result["mana"] = [left.caster.pool.mana, right.caster.pool.mana]
	result["wards"] = [DuelWard.of(left.wizard).hp, DuelWard.of(right.wizard).hp]
	print("duel %d / %d seed %d t %.2f winner %d (%s) hits %s mana %s Wards %s lost %s" %
		[left_tier, right_tier, sd, m.clock, int(result.get("winner_slot", -1)), result.get("cause", "unfinished"),
			hits, result.mana, result.wards, result.get("voxels_lost", [])])
	await Kit.close(parent, m)
	return result


## The starting lane alone is wet. Player-sized puddles ground themselves,
## expire and react to other spells. Nobody acquires a direct status here.
static func _wet_lane(m: DuelMatch, u: Node, left: DuelBot, right: DuelBot, sd: int) -> void:
	var water: Node = u.water_floor
	m.phase_changed.connect(func(phase: String, _round: int) -> void:
		if phase != "fight":
			return
		var a: Vector3 = left.wizard.f.torso.global_position.slide(Vector3.UP)
		var b: Vector3 = right.wizard.f.torso.global_position.slide(Vector3.UP)
		var dry: bool = not u.soaked(a) and not u.soaked(b) and water.pools.is_empty()
		for at: Vector3 in [a, b]:
			var toward := at.direction_to((a + b) * 0.5)
			for step in 4:
				water.splash_at(at + toward * (float(step) * 1.65))
		var patches := []
		for p: Dictionary in water.pools:
			patches.append([p.at.x, p.at.y, p.at.z, p.r, p.left])
		print("WATER_LANE ", JSON.stringify({"seed": sd, "dry": dry, "standing": [water.wet_at(a), water.wet_at(b)], "patches": patches})))
	for seat: DuelBot in [left, right]:
		seat.acted.connect(func(entry: Dictionary) -> void:
			if entry.what != "pair":
				return
			var seen: Dictionary = seat._seen.foe
			var spot: Vector3 = (seen.pos as Vector3).slide(Vector3.UP)
			print("WATER_PLAN ", JSON.stringify({"seed": sd, "slot": seat.wizard.slot, "other": seen.slot,
				"pair": entry.pair, "why": entry.why, "clock": m.clock, "wet": water.wet_at(spot)})))
	u.child_entered_tree.connect(func(node: Node) -> void:
		if node is PairCast and node.ev.has_meta(&"unique_pair") and is_instance_valid(node.source):
			var ev: CastEvent = node.ev
			print("WATER_PAID ", JSON.stringify({"seed": sd, "slot": ev.slot, "cast": node.get_instance_id(),
				"pair": node.spec.subject + "+" + node.spec.payload, "form": node.spec.form, "clock": m.clock,
				"mana": [ev.mana_before, ev.mana_after]})))
	u.said.connect(func(node: Node, event: String) -> void:
		if not node is PairCast or event not in ["pressure", "paid_off", "bubble", "blink", "dry"]:
			return
		var other: Fighter = m.wizard(1 - node.ev.slot).f
		var exact := true
		if event == "paid_off":
			exact = node.told[event] == other
		elif event != "bubble":
			exact = node.told[event] == other.get_instance_id()
		print("WATER_EVENT ", JSON.stringify({"seed": sd, "cast": node.get_instance_id(), "clock": m.clock,
			"event": event, "other": other.slot, "target": other.get_instance_id(), "exact": exact})))
	m.court.hits.landed.connect(func(ev: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
		if ev.get_meta(&"pair", "") == "sound+light" and f.slot in [0, 1] and ev.caster_id == 1 - f.slot:
			print("WATER_HIT ", JSON.stringify({"seed": sd, "slot": ev.caster_id, "other": f.slot, "clock": m.clock,
				"target": f.get_instance_id(), "limb": p.get_instance_id() if is_instance_valid(p) else 0,
				"momentum": ev.momentum(), "damage": float(res.get("dmg", 0.0))})))


static func measure(parent: Node, a: int, b: int, beginner := false) -> Dictionary:
	var tally := {"wins": 0, "losses": 0, "draws": 0, "errors": 0}
	for sd in range(1, 21):
		var r := await play(parent, a, b, sd, Tuning.f("duel.round_s"), beginner)
		if not r.ended:
			tally.errors += 1
		elif r.winner_slot == 0:
			tally.wins += 1
		elif r.winner_slot == 1:
			tally.losses += 1
		else:
			tally.draws += 1
	tally["winrate"] = float(tally.wins) / 20.0
	return tally
