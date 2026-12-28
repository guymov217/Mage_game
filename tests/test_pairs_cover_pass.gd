extends "res://tests/mouth_kit.gd"
const ID := "cover_pass"
const ORDER := "blades+space"
const AK_HANDS := ["sail_gate", "flank_draught", "frozen_gate", "kneecap", "cover_pass", "rear_edge"]


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_a_real_bolt_can_only_cross_one_thin_static_body() -> void:
	for mode: String in ["thin", "thick", "double", "sealed", "moved"]:
		var m := await duel()
		await lane(m, 8.2, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one launched edge"):
			var notes: Dictionary = c.told
			var cap: float = c.budget
			var p: SolidPieces.Piece = c.thrown[0]
			var d := p.vel.normalized()
			var start := p.pos
			var width := Tuning.f("combo.cover_pass.max_m") + 0.57 if mode == "thick" else 0.41
			var wall_ := flue_cover(m.court, start + d * 2.72, Vector3(width, 2.77, 2.84))
			if mode == "double":
				flue_cover(m.court, start + d * 4.83, Vector3(0.37, 2.77, 2.84))
			if mode != "thick" and t.check(await until(HZ / 2, func(): return notes.has("slit")), "first face found"):
				var q: Dictionary = c.seams_out[0]
				var out := []
				c.paint(out)
				t.check(q.body == wall_ and float(q.m) < 0.64 and not q.spent and out.size() >= 70, "two mouths bracket the real surface")
				if mode == "sealed":
					pairs_of(m).touch("arcane", "bolt", q.exit)
				elif mode == "moved":
					wall_.global_position += Vector3.BACK * 3.47
			await Kit.steps(self, HZ * 2)
			if mode == "thin":
				if t.check(hits.size() == 1 and notes.has("smaller") and notes.has("through"), "one real cut on the far side"):
					var h: HitEvent = hits[0].h
					t.check(h.has_meta(&"cover_exit") and not h.can_sever and h.momentum() < cap, "a size step and no new sever permission")
					t.check(h.velocity.dot(d) > 0.0 and is_equal_approx(float(h.get_meta(&"depth_k")), float(Tuning.value("lab.cover_pass").depth[0])), "the smaller depth, same direction")
			else:
				t.check(hits.is_empty() and not notes.has("through"), "no cut after " + mode)
				if mode == "sealed":
					t.check(notes.has("sealed") and not notes.has("smaller"), "Arcane in the mouth")
				elif mode == "thick":
					t.check(not notes.has("slit"), "too thick to enter")
				elif mode == "double":
					t.check(notes.has("smaller"), "the second wall stops the outgoing crescent")
				else:
					t.check(notes.has("closed"), "moving the solid invalidates the measured exit")
		await Kit.close(self, m)


func test_earth_blunts_the_real_edge() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one physical blade"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var v := p.vel
		pairs_of(m).touch("earth", "bolt", p.pos)
		t.check(p.has_meta(&"blunted") and v.angle_to(p.vel) > 0.54 and p.vel.length() < v.length() * 0.54, "turned and slowed")
		await Kit.steps(self, HZ)
		t.check(not notes.has("through") and not notes.has("pressure"), "no gate for a spent edge")
	await Kit.close(self, m)


func test_no_wall_damage_can_beat_the_warning() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f))
	if windy_paid(c, ID, "wall"):
		await Kit.steps(self, HZ / 3)
		t.check(hits.is_empty() and c.struck.is_empty(), "wait for the whole warning")
		t.check(await until(HZ, func(): return hits.size() == 1), "one crossing cut")
	await Kit.close(self, m)


func _ak_team(d: CreatureDirector, a: Creature, owner: int) -> void:
	d.wizard.f.set_meta(&"duel_players", 4)
	d.wizard.f.set_meta(&"duel_side", 0)
	a.memory["summoner"] = owner


func _ak_paid(d: CreatureDirector, c: Node, w: Dictionary, tag: String, form: String) -> bool:
	var label := tag + " " + form
	if not t.check(not w.is_empty(), label + " must be tracked") or not _paid_sweep(w, d.caster, c, label):
		return false
	return t.check(c.source == d.wizard.f and c.source.slot == 0 and _story_receipt(c, tag, form)
		and c.ev.mana_before > c.ev.mana_after and c.budget > 0.0 and c.trial_id == w.trial and int(w.trial) > 0
		and d.projectiles.event_for(c.trial_id) == c.ev, label + " has one paid cast and its own Story trial")


func test_ak_paid_guards_read_the_current_summoner() -> void:
	for tag: String in AK_HANDS:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var w := _watch_sweep(pairs_in(d), d.caster, a, tag, "imbue")
		var c := await coat_in_room(d, a, BOOK[tag])
		if _ak_paid(d, c, w, tag, "imbue") and t.check(c.home.can_hit(a), tag + " has a live target"):
			for owner: int in [-1, 0, 1, 2, 3, -1]:
				_ak_team(d, a, owner)
				var accepts: bool
				if tag == ID:
					accepts = c.others().has(a)
				elif tag in ["sail_gate", "flank_draught"]:
					accepts = c.ready_for(a)
				else:
					accepts = c.eligible(a)
				t.check(accepts == (owner < 0 or owner >= 2), "%s reads live owner %d" % [tag, owner])
			a.memory.erase("summoner")
			t.check(c.struck.is_empty() and not w.affected, tag + " selection spends no hit")
		await shut(d)


func test_cover_pass_rechecks_owner_when_the_real_blade_meets_a_body() -> void:
	for owner: int in [0, 1]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var target := a.get_instance_id()
		_ak_team(d, a, 2)
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
		var c := await cast_at(d, a, BOOK[ID])
		if _ak_paid(d, c, w, ID, "bolt") and t.check(c.thrown.size() == 1 and c.others().has(a), "one blade in flight toward an enemy"):
			var edge: SolidPieces.Piece = c.thrown[0]
			var contact := []
			var spent: Dictionary = c._given
			var notes: Dictionary = c.told
			d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary) -> void:
				if piece == edge and hit.get("first", false) and hit.get("fighter") == a:
					contact.append(hit.part))
			a.memory["summoner"] = owner
			t.check(c.home.can_hit(a) and not c.others().has(a), "same body is now protected")
			t.check(await until(2 * HZ, func(): return not contact.is_empty()), "the physical edge actually struck the protected body")
			await Kit.steps(self, HZ / 3)
			t.check(contact.size() == 1 and is_instance_valid(a) and a.visual.cell_count() == w.before
				and a.last_spell_id != w.trial and not w.affected and not w.struck.has(target)
				and not spent.has(target) and not notes.has("paid_off") and not notes.has("pressure"),
				"the ally stops the edge without losing cells or taking recoil")
		await shut(d)


func test_cover_pass_raise_keeps_its_only_shot_for_an_enemy() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	_ak_team(d, a, 1)
	var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "raise")
	var c := await cast_at(d, a, BOOK[ID], "raise")
	if _ak_paid(d, c, w, ID, "raise"):
		var notes: Dictionary = c.told
		var after := float(c.cfg.hunt_s) + 0.1
		await until(2 * HZ, func(): return not is_instance_valid(c) or c.age > after)
		if t.check(is_instance_valid(c) and c.age > after and c.hunt.is_finite() and not notes.has("hunted")
				and c.thrown.is_empty() and not w.affected, "the armed crescent did not hunt the friendly summon"):
			var from: Vector3 = c.hunt + UP * float(c.cfg.rise_m)
			var point: Vector3 = c.skin_at(a, from)
			t.check(from.distance_to(point) < float(c.cfg.hunt_m) and c.sees(from, point), "same body is in range and exposed")
			a.memory["summoner"] = 2
			t.check(await until(HZ, func(): return notes.has("hunted")), "when the owner changes the real blade launches")
			t.check(await until(2 * HZ, func(): return _sweep_loss(w, a)), "the hostile summon now loses cells to the original raised blade")
	await shut(d)


func test_ak_paid_bolts_exert_force_on_a_moving_enemy_without_borrowing_an_impact() -> void:
	for tag: String in AK_HANDS:
		await _ak_moving_bolt(tag)


func _ak_moving_bolt(tag: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	_ak_team(d, a, 2)
	var home := pairs_in(d)
	var w := _watch_sweep(home, d.caster, a, tag, "bolt")
	var sample := {"travel": 0.0, "push": {}, "tick": -1, "matched": false}
	var school := GlyphBank.school_of(BOOK[tag][0])
	if school == "space":
		school = GlyphBank.school_of(BOOK[tag][1])
	# A modest physical approach along the lane, independent of the toad's
	# choice to pause and gape during drawing. No trial, injury or push event.
	home.child_entered_tree.connect(func(child: Node) -> void:
		if child.get_instance_id() == w.get("release", 0):
			sample["start"] = a.pos()
			var axis := (d.player() - a.pos()).slide(UP).normalized()
			a.kick(axis * a.total_mass() * 0.75))
	d.yard.knock.pushed.connect(func(body: Fighter, info: Dictionary) -> void:
		if body == a and not sample.matched and sample.has("start") and info.get("school") == school and info.get("part") == "":
			sample.push = info
			sample.tick = Engine.get_physics_frames())
	home.said.connect(func(cast: Node, event: String) -> void:
		if event != "paid_off" or cast.get_instance_id() != w.get("release", 0) or cast.told.paid_off != a or not sample.has("start"):
			return
		# Knockback.push_only is synchronous. The room's damaging strike
		# follows separately, so it cannot stand in for the cast's recoil.
		sample.travel = (a.pos() - (sample.start as Vector3)).slide(UP).length()
		sample.matched = sample.tick == Engine.get_physics_frames() and is_same(sample.push, a.last_knock))
	var c := await cast_at(d, a, BOOK[tag])
	if _ak_paid(d, c, w, tag, "bolt"):
		var spent: Dictionary = c._given
		var budget: float = c.budget
		var lost := await until(2 * HZ, func(): return _sweep_loss(w, a))
		var debit := float(spent.get(w.target, 0.0))
		var p: Dictionary = sample.push
		t.check(lost and debit > 0.0 and debit <= budget + 0.001, tag + " paid its own contact and removed cells within budget")
		t.check(sample.matched and float(sample.travel) > 0.005 and float(p.get("P", 0.0)) > 0.0
			and float(p.get("dv", 0.0)) > 0.0 and (p.get("v", Vector3.ZERO) as Vector3).length() > 0.0,
			"%s moved %.4f m before its own nonzero recoil, trial %s" % [tag, sample.travel, w.trial])
	await shut(d)
