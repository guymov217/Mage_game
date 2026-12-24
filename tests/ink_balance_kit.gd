extends RefCounted
## One complete, unattended, offline school-lab round. The bot controls
## both its movement and pen. The policy can only suggest a stroke.
const Kit := preload("res://tests/duel_c_kit.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const TOTAL := 812
const HZ := 120


# Same order as the live stroke/contact sweep in tests/spell_route.gd.
static func plan(index: int) -> Array:
	var all := GlyphShapes.all_symbols()
	if all.size() != 28 or index < 1 or index > TOTAL:
		return []
	if index <= all.size():
		return [all[index - 1]]
	var both := index - all.size() - 1
	return [all[floori(float(both) / all.size())], all[both % all.size()]]


class Specialist extends BotBrain:
	var chosen: Array = []

	func _init(profile: Dictionary, tactics: Dictionary, sd: int) -> void:
		super(profile, tactics, sd)

	# The usual delayed sight, body state, reserve, pen noise, reaction
	# speed, aiming, Ward and dash all still belong to the seated bot.
	func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
		if chosen.is_empty() or foe.is_empty() or float(me.mana) < float(rules.reserve):
			return {}
		for symbol: String in chosen:
			if symbol not in symbols:
				return {}
		return {"symbols":chosen.duplicate(), "ending":"bolt", "size":rules.sizes[1],
			"noise":rank.noise, "speed":float(rules.speed) * float(rank.speed_k),
			"comma_s":0.55, "charge_s":0.0, "delay":0.0, "feint":false, "echo":false,
			"high":false, "arm":false}


class Ledger extends RefCounted:
	var symbols: Array
	var test: Fighter
	var foe: Fighter
	var lab: Lab
	var total_hits := [0, 0]
	var issued := [0, 0]
	var guards := [0, 0]
	var dodges := [0, 0]
	var down_s := [0.0, 0.0]
	var streak := [0.0, 0.0]
	var longest := [0.0, 0.0]
	var decisions := 0
	var refused := 0
	var fizzles := 0
	var cancels := 0
	var cancel_reasons := {}
	var link_failures := 0
	var fired := {}
	var by_id := {}
	var _tickets := {}
	var _bodies := {}
	var _fronts := {}
	var impacts := {}
	var reactions := {}
	var clock := 0.0

	static func matches(ev: CastEvent, symbols: Array) -> bool:
		var r := ev.result
		var s := ev.spec
		if r == null or s == null or r.glyphs.size() != symbols.size() or r.echo or s.backfire \
				or r.quality != RecognitionResult.Quality.CLEAN or s.quality != RecognitionResult.Quality.CLEAN \
				or r.ending != "bolt" or s.form != "bolt" or s.copies != 1:
			return false
		for i in symbols.size():
			var g: RecognitionResult.Glyph = r.glyphs[i]
			if g.symbol != symbols[i] or g.school != GlyphBank.school_of(symbols[i]) or g.polarity != RecognitionResult.Polarity.NORMAL:
				return false
		return s.subject == GlyphBank.school_of(symbols[0]) \
			and s.payload == (GlyphBank.school_of(symbols[1]) if symbols.size() == 2 else "")


	# Recompute the ordered price independently from the actual read, cast
	# context and published factors. There are no wands, Echo or third glyph
	# in this policy. Live drawing drain and regeneration happen outside spend.
	static func payment(ev: CastEvent) -> Dictionary:
		var s := ev.spec
		var ex := Grammar.extras(s)
		var base := float(Grammar.school(s.subject).base_cost)
		var pair := not s.payload.is_empty()
		if pair:
			base = maxf(base, float(Grammar.school(s.payload).base_cost))
		var cost := base * float(Tuning.arr("mana.size_cost")[s.size_class]) * Grammar.charge_cost_of(ev.result)
		cost *= float(Grammar.ending("bolt").cost) * s.copies
		if pair:
			cost *= Tuning.f("mana.payload_cost")
			if Grammar.matrix_entry(s.subject, s.payload).get("tier") == "control":
				cost *= Tuning.f("combo.tier_cost_control")
		if s.perfect and not s.homing:
			cost *= Tuning.f("quality.perfect_cost")
		cost *= pow(1.0 + Tuning.f("mana.repeat_tax"), float(ex.get("repeats", 0)))
		if ev.stance == CastContext.IN_WATER and s.subject == "water":
			cost *= Tuning.f("mana.in_water_cost")
		# Siphon is supplied by the body's state, independent of the recipe.
		var factors: Dictionary = ex.get("cost_parts", {})
		cost *= float(factors.get("siphon", 1.0))
		var blood := bool(Grammar.school(s.subject).get("casts_with_blood", false))
		var mana := 0.0 if blood else cost
		var paid := minf(mana, ev.mana_before)
		var debt := cost * Tuning.f("blood.debt_rate") if blood else cost - paid
		var focus := minf(s.focus_cost, ev.focus_before)
		var delta := maxf(absf(mana - s.mana_cost), absf(paid - (ev.mana_before - ev.mana_after)))
		delta = maxf(delta, maxf(absf(debt - s.blood_debt), absf(debt - ev.blood_debt)))
		delta = maxf(delta, absf(focus - (ev.focus_before - ev.focus_after)))
		return {"at":ev.time, "size":s.size_class, "stance":ev.stance, "charge":s.charge,
			"repeat":int(ex.get("repeats", 0)), "perfect":s.perfect,
			"expected_mana":mana, "expected_paid":paid, "expected_debt":debt, "expected_focus":focus,
			"quoted_mana":s.mana_cost, "quoted_debt":s.blood_debt, "paid":ev.mana_before - ev.mana_after,
			"debt":ev.blood_debt, "focus":ev.focus_before - ev.focus_after,
			"ok":is_finite(delta) and delta <= 0.001 and paid + debt > 0.0}

	func bind(m: DuelMatch, left: DuelBot, ids: Array) -> void:
		symbols = ids
		test = m.wizard(0).f
		foe = m.wizard(1).f
		lab = m.court.get_node("PartyMagic").get("lab") as Lab
		for actor: DuelBot in [left, m.bot]:
			var slot := actor.wizard.slot
			actor.wizard.f.hit_taken.connect(_hit.bind(slot))
			actor.acted.connect(_acted.bind(slot))
		left.caster.refused.connect(func(_ev: CastEvent) -> void: refused += 1)
		left.caster.cancelled.connect(_cancelled)
		left.caster.fizzled.connect(func(_s: Stroke, _p: Vector3, _why: String) -> void: fizzles += 1)
		(m.court.get_node("DuelSpells") as DuelSpells).released.connect(_release.bind(m))
		m.court.solid.contacted.connect(_contact)
		lab.reacted.connect(_reaction)

	func sample(m: DuelMatch) -> void:
		# A delayed bolt can miss entirely, so contact alone is insufficient.
		for serial: int in _tickets:
			if not by_id.has(serial):
				_observe(serial)
		var dt := maxf(0.0, m.clock - clock)
		clock = m.clock
		for i in 2:
			if m.wizard(i).f.state == "down":
				down_s[i] += dt
				streak[i] += dt
				longest[i] = maxf(float(longest[i]), float(streak[i]))
			else:
				streak[i] = 0.0

	func _hit(_f: Fighter, _res: Dictionary, slot: int) -> void:
		total_hits[slot] += 1

	func _cancelled(_stroke: Stroke, info: Dictionary) -> void:
		cancels += 1
		var reason: Variant = info.get("reason")
		if not reason is String or reason.is_empty():
			reason = "unknown"
		cancel_reasons[reason] = int(cancel_reasons.get(reason, 0)) + 1

	func _acted(entry: Dictionary, slot: int) -> void:
		if entry.what == "draw" and slot == 0:
			decisions += 1
		elif entry.what == "ward":
			guards[slot] += 1
		elif entry.what == "dodge":
			dodges[slot] += 1

	func _release(ev: CastEvent, copies: Array, m: DuelMatch) -> void:
		issued[ev.slot] += 1
		if ev.slot != 0 or not matches(ev, symbols):
			return
		var id := -1
		var route := "standard"
		if Lab.takes(ev.spec):
			route = "lab"
			if Lab.Pressure.matches(ev):
				var front := lab.pressure
				if is_instance_valid(front) and front.stage in ["gust","warning"] and Lab.Wire.paid(m, ev) and front.source == test and front.foe == foe \
						and is_same(ev.get_meta(&"pressure_cast",-1), lab.serial) and is_same(front.last.get("cast"), lab.serial) \
						and front.last.get("school") == ev.spec.subject and not by_id.has(lab.serial):
					id = lab.serial
					_fronts[id] = front.last
			elif Lab.Fold.matches(ev):
				_reserve(ev, m, &"fold_cast", lab.fold, &"shot", ev.spec.subject)
			elif Lab.Tides.matches(ev):
				_reserve(ev, m, &"tide_cast", lab.tide, &"jet", "water")
			elif Lab.GateBeast.matches(ev):
				_reserve(ev, m, &"beast_ticket", lab.beast, &"bite", "beasts")
			elif Lab.Resonance.matches(ev):
				_reserve(ev, m, &"resonance", lab.resonance, &"shot", ev.spec.subject)
			elif lab.last_body != null and lab.last_body.cast == lab.serial and lab.last_body.caster == test:
				id = lab.serial
				_bodies[id] = lab.last_body
		elif copies.size() == 1 and copies[0] is SpellFx:
			id = (copies[0] as SpellFx).id
			if not ev.spec.payload.is_empty():
				route = "mix"
				if not (copies[0] as SpellFx).has_meta("mixed_cast"):
					id = -1
		if id < 0 or by_id.has(id):
			link_failures += 1
		else:
			by_id[id] = ev
		# The caster clock includes the bow. Read the fight clock at the
		# actual release signal, before the next ledger sample.
		fired[ev] = {"id":id, "route":route, "auto":ev.auto_fired, "at":ev.fired_at, "round_s":m.clock}
		if route == "lab" and _tickets.has(lab.serial) and _tickets[lab.serial].event == ev:
			_observe(lab.serial)

	# Read the serial only while this is the current paid event. Later a
	# different cast can own lab.serial or lab.last_body. A ticket alone
	# is not a projectile (a roof can cancel a drop, a gate can intercept).
	func _reserve(ev: CastEvent, m: DuelMatch, tag: StringName, owner: Node, field: StringName, school: String) -> void:
		var serial := lab.serial
		if _tickets.has(serial) or by_id.has(serial) or not is_instance_valid(owner) or not Lab.Wire.paid(m, ev) \
				or ev.caster.f != test or not is_same(ev.get_meta(tag, -1), serial) or owner.get("source") != test:
			return
		var launch: Dictionary = owner.get("fired")
		if not is_same(launch.get("cast"), serial) or launch.get("caster") != test or launch.get("school") != school:
			return
		_tickets[serial] = {"event":ev, "owner":owner, "field":field, "school":school, "tag":tag, "last":owner.get("last")}

	# SolidPieces calls the impact handler before emitting contacted. It
	# may already have nulled jet/bite/shot. Verify the original callback
	# and body identity even when spawn and contact share a single tick.
	func _observe(serial: int, contact: SolidPieces.Piece = null) -> bool:
		var ticket: Dictionary = _tickets[serial]
		var owner: Node = ticket.owner
		var ev: CastEvent = ticket.event
		if not is_instance_valid(owner) or not is_same(ev.get_meta(ticket.tag, -1), serial) or owner.get("source") != test:
			return false
		var current: SolidPieces.Piece = owner.get(ticket.field)
		var p := contact if contact != null else current
		if p == null or p.cast != serial or p.owner_id != serial or p.caster != test or p.form != "bolt" or p.school != ticket.school \
				or not is_same(p.get_meta(&"school_trial", false), true) or not p.on_contact.is_valid() or p.on_contact.get_object() != owner:
			return false
		if _bodies.get(serial) == p:
			return true
		if current != p and (current != null or lab.last_body != p):
			return false
		if by_id.has(serial):
			# A clean miss can give a flank bite one retry. A reflected
			# Sound bolt has the same cast number but is never the original.
			if ticket.tag != &"beast_ticket" or owner.get("attempts") != 2 or _bodies[serial].contacts != 0:
				return false
		else:
			if ticket.tag == &"resonance" and owner.get("stage") != "out":
				return false
			by_id[serial] = ev
			fired[ev].id = serial
			link_failures -= 1
		_bodies[serial] = p
		return true

	# Count at most one first contact per exact attack, even when it
	# splinters. Do not assign collateral or mood effects to a direct hit.
	func _contact(p: SolidPieces.Piece, info: Dictionary) -> void:
		if p.caster != test or p.form != "bolt" or not info.get("first", false) or impacts.has(p.cast) or _fronts.has(p.cast):
			return
		if _tickets.has(p.cast) and not _observe(p.cast, p):
			return
		if not by_id.has(p.cast) or (_bodies.has(p.cast) and _bodies[p.cast] != p):
			return
		var part := info.get("part") as VoxelPart
		var guarded: bool = p.ward_hit or info.get("curtain", false)
		var found: bool = not guarded and info.get("body", false) and info.get("fighter") == foe \
			and is_instance_valid(part) and part.fighter == foe
		impacts[p.cast] = {"target":found, "guarded":guarded, "surface":str(info.kind),
			"impulse":float(info.J), "speed":float(info.get("speed", 0.0))}

	# Ambient school-lab reactions are context, not proof of a damaging hit.
	func _reaction(id: String, _at: Vector3, _amount: float) -> void:
		reactions[id] = int(reactions.get(id, 0)) + 1

	# Pressure is a travelling cone or a timed column, not a projectile.
	# Its paid serial identifies the field even on a miss. Only the exact
	# HitQueue receipt can identify a direct blow. A dropped Bolt or loose
	# pebble contributes neither a body nor a second hit to this spell.
	func _pressure_contacts() -> void:
		for serial: int in _fronts:
			var row: Dictionary = _fronts[serial]
			var ev := by_id.get(serial) as CastEvent
			if ev == null or not is_same(ev.get_meta(&"pressure_cast",-1), serial) or not is_same(row.cast, serial):
				continue
			var strike := row.event as HitEvent
			if row.result == "ward" and strike == null:
				impacts[serial] = {"target":false, "guarded":true, "surface":"ward"}
			elif strike != null and row.hits == 1 and strike.caster_id == 0 and strike.school == ev.spec.subject \
					and strike.get_meta(&"school_trial",false) and is_same(strike.get_meta(&"pressure_cast",-1), serial):
				impacts[serial] = {"target":true, "guarded":false, "surface":"pressure",
					"impulse":strike.momentum(), "speed":strike.velocity.length()}

	func report(left: DuelBot) -> Dictionary:
		_pressure_contacts()
		var paid := []
		var misses := {}
		var body := 0
		var guarded := 0
		var debt := 0.0
		for serial: int in _tickets:
			if not by_id.has(serial) and not _observe(serial):
				var ticket: Dictionary = _tickets[serial]
				var detail: Dictionary = ticket.last
				var reason := "intercepted" if detail.get("via") == "gulp" else str(detail.get("result", ""))
				fired[ticket.event]["unlinked_reason"] = reason if not reason.is_empty() else "no_body_observed"
		for ev: CastEvent in left.caster.events:
			debt += ev.blood_debt
			if not matches(ev, symbols):
				var key := ev.spec.subject + ">" + ev.spec.payload + "/" + ev.spec.form
				misses[key] = int(misses.get(key, 0)) + 1
				continue
			var bill := payment(ev)
			if fired.has(ev):
				var fire: Dictionary = fired[ev]
				bill["release"] = fire
				if impacts.has(fire.id):
					var contact: Dictionary = impacts[fire.id]
					bill["contact"] = contact
					body += int(contact.target)
					guarded += int(contact.guarded)
			paid.append(bill)
		return {"draws":decisions, "cancelled":cancels, "fizzles":fizzles, "refusals":refused,
			"cancel_reasons":cancel_reasons.duplicate(),
			"issued":issued, "exact":fired.size(), "unlinked":link_failures,
			"paid_events":left.caster.events.size(), "other_paid":misses, "bills":paid,
			"total_debt":debt, "pool_debt":left.caster.pool.blood_debt_total,
			"direct":body, "blocked":guarded, "lab_reactions":reactions, "hits_taken":total_hits,
			"guard_attempts":guards, "dodges":dodges, "down_s":down_s, "longest_down_s":longest,
			"blood_left":[test.blood, foe.blood]}


static func play(parent: Node, index: int, sd: int, tier: int, test_seconds := 0.0) -> Dictionary:
	var ids := plan(index)
	if ids.is_empty() or sd < 1 or tier < 1 or tier > Tuning.i("bot.levels"):
		return {}
	var order := []
	for symbol: String in ids:
		order.append(GlyphBank.school_of(symbol))
	var opts := {"mode":"bot", "foe":"bot", "school_lab":true, "party":true, "max_rounds":1,
		"bot_tier":tier, "probe":true, "arena":"courtyard", "seed":sd, "school_symbols":ids, "headless":true}
	if test_seconds > 0.0:
		opts["round_s"] = test_seconds
		opts["final_test_at_s"] = test_seconds + 1.0
	var m := DuelMatch.start(parent, opts)
	var picker := m.court.get_node("SchoolPicker") as Picker
	var rs := DuelMatch.round_seed(sd, 1)
	var left := DuelBot.drive(m.court, m.casters[0], tier, rs)
	# drive() restores the ordinary duel form list. Reapply the very same
	# picker vocabulary and Bolt restrictions a local player receives.
	picker._apply()
	var policy := Specialist.new(left.brain.rank, left.brain.rules, hash([rs, 0]))
	policy.chosen = ids.duplicate()
	left.brain = policy
	var pen := Guide.GuidePen.new(hash([rs, "flick"]))
	pen.direction = Picker.flick(ids.back())
	left.hand.synth = pen
	var ledger := Ledger.new()
	ledger.bind(m, left, ids)
	var ticks := ceili((m.round_s() + Tuning.f("duel.bow_timeout_s") + 2.0) * HZ)
	for _step in ticks:
		await parent.get_tree().physics_frame
		ledger.sample(m)
		if m.phase == "over":
			break
	var version := Engine.get_version_info()
	var row := ledger.report(left)
	row.merge({"case":index, "order":order, "symbols":ids, "seed":sd, "tier":tier,
		"engine":String(version.string) + "/" + String(version["hash"]), "hz":Engine.physics_ticks_per_second,
		"complete":m.phase == "over" and m.decided, "seconds":m.round_s(), "final_at":m.final_test_at_s(),
		"bowed":m.bowed.duplicate(), "winner":int(m.last.get("winner_slot", -2)),
		"elapsed":float(m.last.get("time_s", 0)), "cause":str(m.last.get("cause", "")),
		"voxels_lost":m.last.get("voxels_lost", []), "lab":bool(m.opts.school_lab) and not m.networked,
		"smoke":test_seconds > 0})
	await Kit.close(parent, m)
	return row
