extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const WitnessSight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_nerve_tic_bolt_credit() -> void:
	await _bolt_credit("nerve_tic")


func test_nerve_tic_ward_credit() -> void:
	await _guarded_credit("nerve_tic")


func test_nerve_tic_farther_attacker() -> void:
	await _crowded("nerve_tic")


func test_startled_release_bolt_credit() -> void:
	await _bolt_credit("startled_release")


func test_startled_release_ward_credit() -> void:
	await _guarded_credit("startled_release")


func test_startled_release_farther_attacker() -> void:
	await _crowded("startled_release")


func test_shell_shock_bolt_credit() -> void:
	await _bolt_credit("shell_shock")


func test_shell_shock_ward_credit() -> void:
	await _guarded_credit("shell_shock")


func test_shell_shock_farther_attacker() -> void:
	await _crowded("shell_shock")


func test_iron_mind_bolt_credit() -> void:
	await _bolt_credit("iron_mind")


func test_iron_mind_ward_credit() -> void:
	await _guarded_credit("iron_mind")


func test_iron_mind_farther_attacker() -> void:
	await _crowded("iron_mind")


func test_lotus_bolt_credit() -> void:
	await _bolt_credit("lotus")


func test_lotus_ward_credit() -> void:
	await _guarded_credit("lotus")


func test_lotus_farther_attacker() -> void:
	await _crowded("lotus")


func test_gaze_vine_bolt_credit() -> void:
	await _bolt_credit("gaze_vine")


func test_gaze_vine_ward_credit() -> void:
	await _guarded_credit("gaze_vine")


func test_gaze_vine_farther_attacker() -> void:
	await _crowded("gaze_vine")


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
	var caster_slot: int = d.wizard.f.slot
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
		credit.serial=actor.cast_id
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0:
				continue
			var h: HitEvent = e.contact
			if h.caster_id==caster_slot and h.momentum()>0.0 and h.get_meta(&"pair","")==order:
				credit.original=h)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial>0 and trial==w.trial and f.get_instance_id()==credit.target and p.fighter==f and h.momentum()>0.0 and result.has("removed") and not result.get("blocked",false):
			credit.school=h.school
			credit.landed=f.get_instance_id())


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","returned","paid_off","brow","rhythm","armed","witness","magnetic","thorn","rooted_gaze","entry","listening","heard","horizon","lifted","staggered","node","drift","scale_hit","buffeted"]:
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
		"nerve_tic":
			return hit.school=="lightning" and hit.kind=="burn" and _limb(notes,"entry",uid) and not hit.get_meta(&"current_link",true) and notes.get("rhythm")==uid
		"shell_shock":
			return hit.school=="metal" and hit.get_meta(&"measured_cast",0)==credit.actor and notes.get("witness")==uid
		"lotus":
			return hit.school=="nature" and hit.kind=="blunt" and _limb(notes,"thorn",uid)
		"startled_release","iron_mind","gaze_vine":
			var marker: String = {"startled_release":"armed","iron_mind":"magnetic","gaze_vine":"rooted_gaze"}[credit.id]
			return hit.school=="psychic" and hit.get_meta(&"mind_cast",-1)==credit.serial and _limb(notes,"brow",uid) and notes.get(marker)==uid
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
	if not _paid_in_room(d, c, w, id, "imbue"):
		await shut(d)
		return
	# These psychic sleeves live by their paid coat timer. The zone bit
	# belongs to placed structures, such as Gaze Vine's garden.
	var active: bool = c.lasting
	if id in ["startled_release","iron_mind"]:
		active = not c.lasting and not c.retired and not c.over() and c.source==f and c.coat<=c.spec.duration_s
	if not t.check(active and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	# Shell Shock needs sight of the original wand tip. Put the actual
	# attacker on the far flank, with the closer bystander off its sightline.
	var flank := axis
	if id=="shell_shock":
		var tip: Vector3 = c.ev.tip
		flank = (d.player()-tip).slide(UP).normalized().rotated(UP,PI/4.0)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + flank * 1.43)
	await Kit.steps(self, 2)
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive and d.active.has(near_)
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos()), id + " bystander is closer"):
		await shut(d)
		return
	if id=="shell_shock":
		var watching: bool = WitnessSight.sees(c,enemy,c.ev.tip)
		print("SHELL_VIEW ",watching," post=",d.player()," tip=",c.ev.tip," attacker=",enemy.pos()," near=",near_.pos())
		t.check(watching, "the farther witness sees the steel's actual source")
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
