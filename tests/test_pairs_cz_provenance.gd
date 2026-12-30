extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const MagnetGrip := preload("res://scripts/duel/pairs/grip.gd")
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_wound_spark_bolt_credit() -> void:
	await _bolt_credit("wound_spark")


func test_wound_spark_ward_credit() -> void:
	await _guarded_credit("wound_spark")


func test_wound_spark_farther_attacker() -> void:
	await _crowded("wound_spark")


func test_crimson_chain_bolt_credit() -> void:
	await _bolt_credit("crimson_chain")


func test_crimson_chain_ward_credit() -> void:
	await _guarded_credit("crimson_chain")


func test_crimson_chain_farther_attacker() -> void:
	await _crowded("crimson_chain")


func test_thorn_crown_bolt_credit() -> void:
	await _bolt_credit("thorn_crown")


func test_thorn_crown_ward_credit() -> void:
	await _guarded_credit("thorn_crown")


func test_thorn_crown_farther_attacker() -> void:
	await _crowded("thorn_crown")


func test_blood_thread_bolt_credit() -> void:
	await _bolt_credit("blood_thread")


func test_blood_thread_ward_credit() -> void:
	await _guarded_credit("blood_thread")


func test_blood_thread_farther_attacker() -> void:
	await _crowded("blood_thread")


func test_wound_briar_bolt_credit() -> void:
	await _bolt_credit("wound_briar")


func test_wound_briar_ward_credit() -> void:
	await _guarded_credit("wound_briar")


func test_wound_briar_farther_attacker() -> void:
	await _crowded("wound_briar")


func test_red_hedge_bolt_credit() -> void:
	await _bolt_credit("red_hedge")


func test_red_hedge_ward_credit() -> void:
	await _guarded_credit("red_hedge")


func test_red_hedge_farther_attacker() -> void:
	await _crowded("red_hedge")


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
	if ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN or ev.caster!=pen.wizard:
		return false
	var ex := Grammar.extras(c.spec)
	var quote := 1.0
	for factor: Variant in ex.cost_parts.values():
		quote *= float(factor)
	var spent := float(ev.mana_before)-float(ev.mana_after)
	var charged := float(pen.pool.blood_debt_total)-float(observed.debt_before)
	if quote<=0.0:
		return false
	if c.spec.subject=="blood":
		# A split uses one quote. Only the premium above Blood's share draws mana.
		var base := float(Grammar.school("blood").base_cost)
		var tariff := maxf(base,float(Grammar.school(c.spec.payload).base_cost))
		if base<=0.0 or not is_equal_approx(float(ex.cost_parts.base),tariff):
			return false
		var vein := quote
		if id!="red_veil":
			if not BLOOD_SPLIT.has(c.spec.payload) or not ex.get(BLOOD_SPLIT[c.spec.payload],false):
				return false
			vein = quote*base/tariff
		elif c.spec.payload!="light" or BLOOD_SPLIT.has(c.spec.payload):
			return false
		var premium := maxf(0.0,quote-vein)
		var mana := minf(maxf(0.0,float(ev.mana_before)),premium)
		var price := vein*Tuning.f("blood.debt_rate")
		var due := price+maxf(0.0,premium-mana)
		var side := CastBody.side_of(ev.hand)
		if not pen.wizard.f.arm.has(side):
			return false
		var fore: VoxelPart = pen.wizard.f.arm[side].fore
		if not is_instance_valid(fore) or fore.missing or fore.severed or fore.bleed<=0.0 or ev.open_cut<=0.0:
			return false
		return ex.paid_in_blood and price>0.0 and is_equal_approx(spent,mana) and is_equal_approx(float(c.spec.mana_cost),premium) \
			and is_equal_approx(float(ex.blood_price),price) and is_equal_approx(charged,due) \
			and is_equal_approx(float(ev.blood_debt),due) and is_equal_approx(float(c.spec.blood_debt),due) \
			and is_equal_approx(float(ev.wound_bleed),due*Tuning.f("blood.debt_bleed_per_mana"))
	return c.spec.payload=="blood" and not ex.paid_in_blood and is_equal_approx(spent,quote) and is_equal_approx(float(c.spec.mana_cost),quote) \
		and is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt) and is_zero_approx(ev.wound_bleed)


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
		if not is_instance_valid(paid) or actor!=paid or actor.cast_id!=paid.cast_id:
			return
		var order: String = paid.spec.subject+"+"+paid.spec.payload
		var receiver := actor.told[tag] as Fighter
		if not is_instance_valid(receiver) or receiver.get_instance_id()!=credit.target:
			return
		var surface: Array = actor._last_surface.get(credit.target,[])
		if surface.size()!=3:
			return
		var proxy := surface[0] as VoxelPart
		if not is_instance_valid(proxy) or proxy.fighter!=receiver or proxy.missing or proxy.severed:
			return
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0 or e.spec!=actor.ev.spec:
				continue
			var h: HitEvent = e.contact
			if h.caster_id!=caster_slot or h.momentum()<=0.0 or h.get_meta(&"pair","")!=order or e.school!=h.school:
				continue
			if not h.point.is_finite() or h.part!=String(proxy.part_name) or not h.point.is_equal_approx(surface[1]) or not h.point.is_equal_approx(e.at):
				continue
			credit.receiver=receiver.get_instance_id()
			credit.actor=actor.get_instance_id()
			credit.serial=actor.cast_id
			credit.surface=proxy
			credit.original=h
			credit.cast_event=actor.ev
			credit.serial_trial=w.trial)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial<=0 or trial!=w.trial or f.get_instance_id()!=credit.target or h.momentum()<=0.0:
			return
		# The director chooses the surviving section at the same world point.
		# The flight proxy and the section need not have the same name.
		var original: HitEvent = credit.get("original")
		if original==null or credit.get("serial_trial",-1)!=trial or d.projectiles.event_for(trial)!=credit.get("cast_event"):
			return
		if not h.point.is_equal_approx(original.point) or h.school!=original.school:
			return
		if not is_instance_valid(p) or p.fighter!=f or h.part.is_empty() or f.body_for(h.part)!=p:
			return
		if result.has("removed") and not result.get("blocked",false):
			credit.school=h.school
			credit.section=h.part
			credit.body=p
			credit.landed=f.get_instance_id())


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","paid_off","returned","sender","skin","entry","cut","wet_part","linked","charge",
			"limp","disarmed","pricked","iron_target","pin","stitched","sprout","scratched","thorn","drank",
			"red","pit","lit_cut","frenzy","brow","seen","faint","drum","heard","staggered","mist","washed"]:
		if notes.has(tag):
			return false
	return true


func _blood_cut(h: HitEvent, credit: Dictionary, notes: Dictionary, uid: int, coat: bool) -> bool:
	var skin := notes.get("skin") as Creature
	if not is_instance_valid(skin) or skin.get_instance_id()!=uid or (coat and notes.get("sender")!=skin):
		return false
	return h.school=="blood" and h.kind=="cut" and h.get_meta(&"red_eye",-1)==credit.actor \
		and h.get_meta(&"school_trial",false) and float(h.get_meta(&"depth_k",0.0))>0.0 and h.wet>0.0


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	var surface := credit.get("surface") as VoxelPart
	if hit==null or hit.school!=credit.get("school") or not hit.get_meta(&"bone_safe",false) or not is_instance_valid(surface):
		return false
	if not is_instance_valid(surface.fighter) or surface.fighter.get_instance_id()!=uid or notes.get("paid_off")!=surface.fighter:
		return false
	match credit.id:
		"wound_spark":
			return _blood_cut(hit,credit,notes,uid,coat) and int(notes.get("cuts",-1))>=0 and float(notes.get("gain",0.0))>=1.0 and float(notes.get("charge",0.0))>0.0 and not notes.has("grounded")
		"crimson_chain":
			return hit.school=="lightning" and hit.kind=="burn" and hit.get_meta(&"ord_crimson_chain",-1)==credit.actor \
				and not hit.get_meta(&"current_link",true) and hit.charge_e>0.0 and notes.get("entry")==surface and notes.get("cut")==uid and notes.get("wet_part")==surface
		"thorn_crown":
			# A toad has no wielded wand. Record the creature's own tissue contact.
			return _blood_cut(hit,credit,notes,uid,coat) and not notes.has("disarmed") and not notes.has("pricked")
		"blood_thread":
			# Story iron attaches to the surviving section. Only wizard tissue accepts a stitch.
			var body := credit.get("body") as VoxelPart
			return hit.school=="metal" and hit.kind=="blunt" and hit.get_meta(&"measured_cast",0)==credit.actor \
				and notes.get("iron_target")==surface and is_instance_valid(body) and notes.get("pin")==body.get_instance_id()
		"wound_briar":
			return _blood_cut(hit,credit,notes,uid,coat) and notes.get("sprout")==surface
		"red_hedge":
			# The shin strike sets crush on this exact hit. Only wizard
			# wounds enter the actor's clean vs scratched callback.
			return hit.school=="nature" and hit.kind=="blunt" and notes.get("thorn")==surface \
				and surface.fighter is Creature and float(hit.get_meta(&"crush",0.0))>0.0 \
				and not notes.has("scratched") and not notes.has("clean")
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
	var active: bool = c.lasting
	if not t.check(active and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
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
	await lane(m, 5.86, 2.6 if id in ["wound_spark","crimson_chain"] else 5.0)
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
