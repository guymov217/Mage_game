extends "res://tests/winter_bind_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_spring_breeze_bolt_credit() -> void:
	await _bolt_credit("spring_breeze")


func test_fan_leaf_bolt_credit() -> void:
	await _bolt_credit("fan_leaf")


func test_frost_cocoon_bolt_credit() -> void:
	await _bolt_credit("frost_cocoon")


func test_rime_hoop_bolt_credit() -> void:
	await _bolt_credit("rime_hoop")


func test_wound_root_bolt_credit() -> void:
	await _bolt_credit("wound_root")


func test_razorleaf_bolt_credit() -> void:
	await _bolt_credit("razorleaf")


func test_spring_breeze_farther_attacker() -> void:
	await _crowded("spring_breeze", "shed")


func test_fan_leaf_farther_attacker() -> void:
	await _crowded("fan_leaf", "pod")


func test_rime_hoop_farther_attacker() -> void:
	await _crowded("rime_hoop", "chilled")


func test_wound_root_farther_attacker() -> void:
	await _crowded("wound_root", "cut")


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	return t.check(c.ev.mana_after < c.ev.mana_before, label + " drew mana")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(2 * HZ, func(): return _sweep_loss(w, a))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String, signature: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0, id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	var cone := id == "spring_breeze"
	f.teleport(near_.pos().slide(UP) + axis * (1.94 if cone else 1.15), true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * (2.43 if cone else 1.48))
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive and d.active.has(near_)
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos()), id + " bystander is closer"):
		await shut(d)
		return
	var reach := 3.0 if cone else 1.84
	if not t.check(c.brushes(enemy, d.player(), reach) != null and c.brushes(near_, d.player(), reach) != null,
			id + " both within reach"):
		await shut(d)
		return
	var far_w := {"trial": w.trial, "before": enemy.visual.cell_count(), "target": enemy.get_instance_id(),
		"struck": w.struck, "affected": false, "lost": 0}
	var victims := []
	c.body_affected.connect(func(body: Fighter) -> void:
		victims.append(body.get_instance_id())
		if body.get_instance_id() == far_w.target:
			far_w.affected = true)
	enemy.died.connect(func(body: Fighter, _why: String) -> void:
		_sweep_loss(far_w, body as Creature))
	var direct := []
	var notes: Dictionary = c.told
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await until(HZ, func(): return _sweep_loss(far_w, enemy))
	t.check(removed and notes.has(signature), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


## Same wounded teammate, same open lane. Air first closes the fresh cut.
## The reverse leaves a fan that bends a later piece of flying matter.
func test_breeze_or_leaf_on_the_same_wounded_ally() -> void:
	for id: String in ["spring_breeze", "fan_leaf"]:
		var m := await duel()
		await lane(m, 5.4, 5.0)
		var f := m.wizard(1).f
		f.set_meta(&"duel_side", 0)
		f.set_meta(&"duel_players", 4)
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if winter_paid(c, id, "bolt"):
			var notes: Dictionary = c.told
			var ledger: Dictionary = c._given
			var leg: VoxelPart = f.by_name.shinL
			leg.open_wound(Vector3.ZERO, Vector3.UP, false)
			leg.bleed = 1.0
			var site := f.torso.global_position.slide(UP) + UP * 1.08 + Vector3.RIGHT * 1.35
			await Kit.steps(self, HZ)
			if id == "spring_breeze":
				t.check(leg.bleed <= 0.0 and notes.get("sealed") == leg, "the passing front stitched this cut")
			else:
				t.check(leg.bleed > 0.0 and notes.has("planted"), "the fan leaves the wound open")
			var p := m.court.solid.spawn({"cast":8194, "mat":"stone_pebble", "school":"earth",
				"pos":site, "mass_kg":0.14, "size_m":0.08, "vel":Vector3.BACK * 0.9, "clash":false})
			p.g = 0.0
			await Kit.steps(self, 15)
			var changed := p.vel.x > 0.07 if id == "fan_leaf" else absf(p.vel.x) < 0.03
			t.check(p.in_flight() and changed,
				"%s changes late shot only while a fan remains, velocity %s" % [id, p.vel])
			t.check(not ledger.has(f.get_instance_id()) and not notes.has("paid_off"), "neither order hit the ally")
		await Kit.close(self, m)


## Both orders slow the wearer but only one holds both legs after a tap.
func test_same_light_knock_on_frozen_legs() -> void:
	for id: String in ["frost_cocoon", "rime_hoop"]:
		var m := await duel()
		await lane(m, 6.4, 5.0)
		var f := m.wizard(1).f
		var key := f.get_instance_id()
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if winter_paid(c, id, "bolt"):
			var knots: Dictionary = c.knots
			if t.check(await until(HZ, func(): return knots.has(key)), id + " reached a grounded rival"):
				var q: Dictionary = knots[key]
				await Kit.steps(self, 4)
				t.check(f.slow_timer > 0.0 and f.slow_factor < 1.0, id + " physically slows the wearer")
				t.check(q.limbs.size() == (2 if id == "frost_cocoon" else 1), id + " binds the intended legs")
				winter_hit(f, q.p, 1.8)
				await Kit.steps(self, 5)
				var kept := id == "frost_cocoon"
				t.check(knots.has(key) == kept and (f.slow_timer > 0.0) == kept, id + " only the two-leg braid holds")
		await Kit.close(self, m)


## At rest, Wound Root cannot feed itself with recoil. Razorleaf pays
## for follow-up teeth even against a caster who stands their ground.
func test_same_stationary_rival_under_both_edges() -> void:
	for id: String in ["wound_root", "razorleaf"]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		var hits := []
		var order := "blades+life" if id == "wound_root" else "life+blades"
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, limb: VoxelPart, result: Dictionary) -> void:
			if body == f and h.get_meta(&"pair", "") == order and result.has("dmg"):
				hits.append({"part":limb, "tooth":h.has_meta(&"leaf_tooth")}))
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if winter_paid(c, id, "bolt"):
			var notes: Dictionary = c.told
			var event := "rooted" if id == "wound_root" else "coil"
			if t.check(await until(HZ, func(): return notes.has(event)), id + " found a real limb"):
				await Kit.steps(self, 2 * HZ)
				if id == "wound_root":
					t.check(hits.size() == 1 and not notes.has("reopened"), "standing still avoids a second cut")
				elif t.check(hits.size() >= 2, "a planted foe faces the saw, hits %d" % hits.size()):
					t.check(hits[1].tooth and hits[0].part == hits[1].part, "the second cut follows the first")
		await Kit.close(self, m)
