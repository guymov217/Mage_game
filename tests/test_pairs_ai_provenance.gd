extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_ice_bowl_bolt_credit() -> void:
	await _bolt_credit("ice_bowl")


func test_ice_bowl_ward_credit() -> void:
	await _guarded_credit("ice_bowl")


func test_ice_bowl_farther_attacker() -> void:
	await _crowded("ice_bowl", "returned")


func test_downspike_bolt_credit() -> void:
	await _bolt_credit("downspike")


func test_downspike_ward_credit() -> void:
	await _guarded_credit("downspike")


func test_downspike_farther_attacker() -> void:
	await _crowded("downspike", "returned")


func test_trawl_bolt_credit() -> void:
	await _bolt_credit("trawl")


func test_trawl_ward_credit() -> void:
	await _guarded_credit("trawl")


func test_trawl_farther_attacker() -> void:
	await _crowded("trawl", "returned")


func test_palm_pin_bolt_credit() -> void:
	await _bolt_credit("palm_pin")


func test_palm_pin_ward_credit() -> void:
	await _guarded_credit("palm_pin")


func test_palm_pin_farther_attacker() -> void:
	await _crowded("palm_pin", "returned")


func test_crease_bolt_credit() -> void:
	await _bolt_credit("crease")


func test_crease_ward_credit() -> void:
	await _guarded_credit("crease")


func test_crease_farther_attacker() -> void:
	await _crowded("crease", "returned")


func test_guillotine_bolt_credit() -> void:
	await _bolt_credit("guillotine")


func test_guillotine_ward_credit() -> void:
	await _guarded_credit("guillotine")


func test_guillotine_farther_attacker() -> void:
	await _crowded("guillotine", "returned")


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	return t.check(_story_receipt(c, id, form), label + " exact payment")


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
	var removed := await until(HZ, func(): return _sweep_loss(far_w, enemy))
	t.check(removed and notes.has(signature), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var turn_exit := id in ["backdraft", "side_crush", "flank_draught", "kneecap", "rear_edge"]
	for turn: bool in ([false, true] if turn_exit else [false]):
		await _one_ward(id, turn_exit, turn)


func _one_ward(id: String, turn_exit: bool, turn: bool) -> void:
	var above := id in ["slag", "deluge", "meteor", "downburst", "downspike", "palm_pin", "guillotine", "cascade"]
	var m := await plain({"book":wide()}) if above and id != "cascade" else await duel()
	await lane(m, 6.0 if above else 5.9, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 23)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(_story_receipt(c, id, "bolt") and paid.size() == 1 and paid[0] == c.ev and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt"):
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		var taps := []
		c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
		var gate := {}
		if turn_exit and id in ["backdraft", "flank_draught"] and t.check(c.gates.size() == 1, "one visible exit"):
			gate = c.gates[0]
			if turn:
				aim_at(m, gate.exit)
		elif (id == "cascade" or (turn_exit and id not in ["backdraft", "flank_draught"])) and t.check(c.marks.size() == 1, "one fixed outlet"):
			gate = c.marks[0].gate
			if turn:
				aim_at(m, c.marks[0].exit)
		await Kit.steps(self, 2 * HZ if above else HZ)
		if turn_exit or id == "cascade":
			t.check(gate.get("passes", 0) == 1, "one physical passage")
		if above or (turn_exit and not turn):
			t.check(not notes.has("ward") and notes.get("paid_off") == own and strikes.has(own.get_instance_id()) and taps == [own.get_instance_id()] and not events.is_empty(),
				id + " reaches the open side of the real Ward, seen " + str(notes.keys()))
		else:
			t.check(notes.has("ward") and not notes.has("paid_off") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
				id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_paid_fall_guards_read_live_team_and_owner() -> void:
	for id: String in ["crease","guillotine","ice_bowl","downspike","trawl","palm_pin"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var w := _watch_sweep(pairs_in(d),d.caster,a,id,"imbue")
		var c := await coat_in_room(d,a,BOOK[id])
		if _paid_in_room(d,c,w,id,"imbue") and t.check(c.source==d.wizard.f and c.source.slot==0 and c.home.can_hit(a),id+" active caster and target"):
			c.source.set_meta(&"duel_players",4)
			c.source.set_meta(&"duel_side",0)
			for owner: int in [-1,0,1,2,3,-1]:
				a.memory["summoner"] = owner
				var hostile := owner<0 or owner>=2
				var accepts: bool = c._enemy(a) if id=="crease" else c.eligible(a)
				t.check(accepts==hostile,"%s checks live summoned body of seat %s" % [id,owner])
			a.memory.erase("summoner")
			t.check(c.struck.is_empty(),id+" never spends a contact on the guard probe")
		await shut(d)


func test_paid_crease_does_not_cut_a_teammates_summon() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	d.wizard.f.set_meta(&"duel_players",4)
	d.wizard.f.set_meta(&"duel_side",0)
	a.memory["summoner"] = 1
	var w := _watch_sweep(pairs_in(d),d.caster,a,"crease","bolt")
	var c := await cast_at(d,a,BOOK.crease)
	if _paid_in_room(d,c,w,"crease","bolt"):
		var notes: Dictionary = c.told
		var credit: Dictionary = c._given
		var before := int(w.before)
		var target := a.get_instance_id()
		t.check(await until(2*HZ,func(): return notes.has("ridge")),"the paid blade leaves its line")
		await Kit.steps(self,HZ/2)
		t.check(is_instance_valid(a) and a.visual.cell_count()==before and not w.affected and not w.struck.has(target) and not credit.has(target) and not notes.has("caught") and not notes.has("paid_off"),"no cut or hauling the allied body")
	await shut(d)
