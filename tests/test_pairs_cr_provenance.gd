extends "res://tests/mouth_draw_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_gullet_bolt_credit() -> void:
	await _bolt_credit("gullet")


func test_gullet_ward_credit() -> void:
	await _guarded_credit("gullet")


func test_gullet_farther_attacker() -> void:
	await _crowded("gullet")


func test_blink_beast_bolt_credit() -> void:
	await _bolt_credit("blink_beast")


func test_blink_beast_ward_credit() -> void:
	await _guarded_credit("blink_beast")


func test_blink_beast_farther_attacker() -> void:
	await _crowded("blink_beast")


func test_adrift_bolt_credit() -> void:
	await _bolt_credit("adrift")


func test_adrift_ward_credit() -> void:
	await _guarded_credit("adrift")


func test_adrift_farther_attacker() -> void:
	await _crowded("adrift")


func test_momentum_mine_bolt_credit() -> void:
	await _bolt_credit("momentum_mine")


func test_momentum_mine_ward_credit() -> void:
	await _guarded_credit("momentum_mine")


func test_momentum_mine_farther_attacker() -> void:
	await _crowded("momentum_mine")


func test_mooring_bolt_credit() -> void:
	await _bolt_credit("mooring")


func test_mooring_ward_credit() -> void:
	await _guarded_credit("mooring")


func test_mooring_farther_attacker() -> void:
	await _crowded("mooring")


func test_seeking_pod_bolt_credit() -> void:
	await _bolt_credit("seeking_pod")


func test_seeking_pod_ward_credit() -> void:
	await _guarded_credit("seeking_pod")


func test_seeking_pod_farther_attacker() -> void:
	await _crowded("seeking_pod")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _mana(c: Node, id: String, form: String, pen: Caster, observed: Dictionary) -> bool:
	if not is_instance_valid(c) or not _story_receipt(c,id,form) or c.spec!=c.ev.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	var ev: CastEvent = c.ev
	if ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN:
		return false
	var mana := float(c.spec.mana_cost)
	var charged := float(pen.pool.blood_debt_total)-float(observed.debt_before)
	if not is_equal_approx(ev.mana_before-ev.mana_after,mana):
		return false
	return mana>0.0 and is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt)


# The original surface event carries pair metadata. The creature director
# rebuilds a separate hit event before it emits the accepted trial.
func _credit_contact(d: CreatureDirector, w: Dictionary, credit: Dictionary) -> void:
	if w.is_empty():
		return
	w.debt_before = d.caster.pool.blood_debt_total
	credit.target = w.target
	var owner: int = d.wizard.f.slot
	pairs_in(d).said.connect(func(actor: Node, tag: String):
		if tag!="paid_off" or actor.trial_id!=w.trial or actor.source!=d.wizard.f:
			return
		var paid := instance_from_id(int(w.release)) as Node
		if not is_instance_valid(paid) or actor.cast_id!=paid.cast_id:
			return
		var order: String = paid.spec.subject+"+"+paid.spec.payload
		if actor!=paid:
			return
		var receiver := actor.told[tag] as Fighter
		if not is_instance_valid(receiver) or receiver.get_instance_id()!=credit.target:
			return
		credit.receiver=receiver.get_instance_id()
		credit.actor=actor.get_instance_id()
		if credit.id=="mooring":
			# Living Scale samples the payload polarity from this paid stroke.
			credit.scale = Tuning.f("size.payload_step_down" if paid.ev.result.glyphs[1].polarity==RecognitionResult.Polarity.REVERSED else "size.payload_step_up")
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0:
				continue
			var h: HitEvent = e.contact
			if h.caster_id==owner and h.momentum()>0.0 and h.get_meta(&"pair","")==order:
				credit.original=h)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial>0 and trial==w.trial and f.get_instance_id()==credit.target and p.fighter==f and h.momentum()>0.0 and result.has("removed") and not result.get("blocked",false):
			credit.school=h.school
			credit.landed=f.get_instance_id())


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","returned","paid_off","bite","hit","drift","boosted","tethered","intercepted","scale_hit","brush","shocked","floating","on_toes","keel","lifted","caught"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	if hit==null or hit.school!=credit.get("school"):
		return false
	match credit.id:
		"gullet","blink_beast":
			var bite: bool = _limb(notes,"bite",uid) and notes.get("mass",0.0)>0.0 and notes.get("push",0.0)>0.0
			if credit.id=="gullet":
				return bite and credit.school=="beasts"
			return bite and credit.school=="space" and _point_record(notes,"exit") and notes.get("blink",0)>0 and _point_record(notes,"angle")
		"adrift":
			return credit.school=="arcane" and _limb(notes,"hit",uid)
		"momentum_mine":
			return credit.school=="levitation" and notes.get("scale_hit")==1.0 \
				and (not notes.has("boosted") or (notes.boosted==uid and _point_record(notes,"impulse")))
		"mooring":
			return credit.school=="life" and hit.get_meta(&"living_scale",0)==credit.actor and notes.get("scale_hit")==credit.scale
		"seeking_pod":
			return credit.school=="levitation" and notes.get("scale_hit")==1.0 and (not notes.has("intercepted") or notes.intercepted==uid)
	return false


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
	return t.check(_mana(c, id, form, d.caster, w) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	_credit_contact(d, w, credit)
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, credit, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	_credit_contact(d, w, credit)
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	if id in ["gullet","blink_beast"]:
		# Moving the wearer across the room tears the real shoulder pet
		# loose. Bring the intact bystander to that same spacing instead.
		var pose := near_.torso.global_transform
		pose.origin = d.player().slide(UP) + UP * near_.pos().y - axis * 1.09
		near_.set_pose(pose)
	else:
		f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	await Kit.steps(self, 2)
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
	credit.target = far_w.target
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
			and w.struck.is_empty() and victims.is_empty() and c.told.has("shed") and is_zero_approx(c.coat), id + " one real attacker before any reply")
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and _rider(notes, credit, far_w.target, true))
	t.check(removed and _returned(notes,credit,far_w.target), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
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
	var pane := DuelWard.of(m.wizard(0))
	var first := pane.strikes.size()
	var watch := _watch_sweep(pairs_of(m), cs, own, id, "bolt")
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	watch.debt_before = cs.pool.blood_debt_total
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(not watch.is_empty() and _mana(c, id, "bolt", cs, watch) and paid.size() == 1
			and paid[0] == c.ev and c.ev.caster == m.wizard(1) and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id):
		var notes: Dictionary = c.told
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		if id=="blink_beast" and t.check(await until(HZ/2,func():return notes.has("exit")),"actual Beast warning"):
			var offset: Vector3 = notes.exit-own.torso.global_position
			var yaw := atan2(offset.x,offset.z)
			m.cams[0].yaw = yaw
			m.wizard(0).face_yaw = yaw
		t.check(await until(2*HZ,func():return notes.has("ward")) and DuelWard.held(m.wizard(0)),id+" paid Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(pane.strikes.size()==first+1 and float(pane.strikes[first].cost)>0.0, id+" one real frontal Ward payment")
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and _no_body_rider(notes)
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_real_lucky_exit_announces_a_single_overhead_beast_and_keeps_its_owner() -> void:
	var m := await duel({"seed":_seed_for("space+chaos","beasts","above")})
	await lane(m,5.73,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,"space+chaos")
	var c := await cast_pair(m,BOOK["lucky_exit"],"bolt",f.torso.global_position)
	if windy_paid(c,"lucky_exit","bolt"):
		_paid_once(c)
		var child: Node = c.actor
		var notes: Dictionary = c.told
		if t.check(c.face=="above" and c.settled=="space+beasts" and is_instance_valid(child),"one physical Beast roll in a supported room"):
			if t.check(await until(HZ/2,func():return notes.has("exit")),"notice before the overhead approach"):
				var q: Dictionary = child.gates[0]
				var offset: Vector3 = q.exit-q.at
				t.check(offset.y>2.0 and offset.slide(Vector3.UP).length()<0.08 and child.pets.size()==1,"the hunter is above the mark and uses one slot")
				t.check(hits.is_empty() and child.source==m.wizard(0).f and child.cast_id==c.cast_id,"warning alone never hurts or spends a second cast")
				t.check(await until(HZ,func():return notes.has("bite") and hits.size()==1),"one actual first tackle credited to the paid order")
	await Kit.close(self,m)
