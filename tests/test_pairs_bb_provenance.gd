extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_nightshade_bolt_credit() -> void:
	await _bolt_credit("nightshade")


func test_nightshade_ward_credit() -> void:
	await _guarded_credit("nightshade")


func test_nightshade_farther_attacker() -> void:
	await _crowded("nightshade")


func test_bramble_hide_bolt_credit() -> void:
	await _bolt_credit("bramble_hide")


func test_bramble_hide_ward_credit() -> void:
	await _guarded_credit("bramble_hide")


func test_bramble_hide_farther_attacker() -> void:
	await _crowded("bramble_hide")


func test_cloth_wake_bolt_credit() -> void:
	await _bolt_credit("cloth_wake")


func test_cloth_wake_ward_credit() -> void:
	await _guarded_credit("cloth_wake")


func test_cloth_wake_farther_attacker() -> void:
	await _crowded("cloth_wake")


func test_prop_shadow_bolt_credit() -> void:
	await _bolt_credit("prop_shadow")


func test_prop_shadow_ward_credit() -> void:
	await _guarded_credit("prop_shadow")


func test_prop_shadow_farther_attacker() -> void:
	await _crowded("prop_shadow")


func test_dusk_hound_bolt_credit() -> void:
	await _bolt_credit("dusk_hound")


func test_dusk_hound_ward_credit() -> void:
	await _guarded_credit("dusk_hound")


func test_dusk_hound_farther_attacker() -> void:
	await _crowded("dusk_hound")


func test_smoke_foldling_bolt_credit() -> void:
	await _bolt_credit("smoke_foldling")


func test_smoke_foldling_ward_credit() -> void:
	await _guarded_credit("smoke_foldling")


func test_smoke_foldling_farther_attacker() -> void:
	await _crowded("smoke_foldling")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _rider(notes: Dictionary, id: String, uid: int, coat: bool) -> bool:
	if notes.get("pressure", -1) != uid or (coat and not notes.has("shed")):
		return false
	match id:
		"nightshade":
			return notes.has("shoot")
		"bramble_hide":
			return notes.has("returned") if coat else notes.has("root") and notes.has("planted")
		"cloth_wake":
			return notes.get("woken", "") == "cloak" if coat else notes.has("woken")
		"prop_shadow":
			return notes.has("lifted") and notes.has("crumbled") and notes.get("risen", -1) == uid
		"dusk_hound":
			return notes.has("summon") and not notes.has("full")
		"smoke_foldling":
			return notes.has("summon") and notes.has("smoke") and notes.get("ambush", -1) == uid and int(notes.get("bites", 0)) == 1
	return false


func _lane_stock(id: String, yard: Courtyard, f: Fighter, target: Vector3, coat: bool) -> void:
	if id in ["smoke_foldling", "prop_shadow"]:
		const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
		for lamp: Light3D in Lamps.fixtures(yard):
			lamp.visible = false
	if id == "cloth_wake" and not coat:
		var fabric := BoxShape3D.new()
		fabric.size = Vector3(0.63, 1.16, 0.17)
		var off := f.torso.global_position.direction_to(target).cross(UP).normalized()
		var site := target.slide(UP) + off * 1.57
		Breakable.make(yard, "env_banner", "paper", site, 0.0, fabric, UP * 0.68, [], {}, false)
		await Kit.steps(self, 3)
	if id == "prop_shadow":
		await _supply_bench(id, yard, f, target)


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev and c.ev.get_meta(&"unique_pair", -1) == c.cast_id, label + " recognised and credited to this hand"):
		return false
	var paid := d.caster.events.slice(int(w.first)).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	return t.check(_mana(c, id, form) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	await _lane_stock(id, d.yard, d.wizard.f, a.pos(), false)
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, a) and _rider(notes, id, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	await _lane_stock(id, d.yard, f, near_.pos(), true)
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	if id in ["dusk_hound", "smoke_foldling"]:
		t.check(c.pets.size() == 1 and c.pets[0].waiting and c.pets[0].get_meta(&"raised_by", -1) == f.get_instance_id(), "the animal waits in the caster's real summon slot")
	if id == "prop_shadow":
		t.check(not c.prop.is_empty() and c.prop.body.get_meta(&"ord_woken_prop", -1) == c and not c.consumed, "the loose object is reserved until a rise")
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive and d.active.has(near_)
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos()), id + " bystander is closer"):
		await shut(d)
		return
	var reach := 1.84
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, enemy) and _rider(notes, id, far_w.target, true))
	t.check(removed and notes.get("returned", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, HZ if id in ["dusk_hound", "smoke_foldling"] else 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.86, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	await _lane_stock(id, m.court, m.wizard(1).f, own.torso.global_position, false)
	var watch := _watch_sweep(pairs_of(m), cs, own, id, "bolt")
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(not watch.is_empty() and _mana(c, id, "bolt") and paid.size() == 1
			and paid[0] == c.ev and c.ev.caster == m.wizard(1) and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id):
		var notes: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ if id in ["dusk_hound", "smoke_foldling"] else HZ)
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not notes.has("woken") and not notes.has("crumbled") and not notes.has("bite") and not notes.has("ambush")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _supply_bench(id: String, yard: Courtyard, f: Fighter, target: Vector3) -> void:
	if id != "prop_shadow":
		return
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	var at := f.torso.global_position
	if Shelf.nearest(yard,at,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var base := foot_of(f) + at.direction_to(target).cross(UP).normalized() * 1.87
		Breakable.make(yard,"env_bench","wood",base,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	t.check(not Shelf.nearest(yard,f.torso.global_position,false).is_empty(),id + " has tangible, reachable stock")
