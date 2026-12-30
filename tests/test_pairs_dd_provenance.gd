extends "res://tests/force_draw_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_force_press_bolt_credit() -> void:
	await _bolt_credit("force_press")


func test_force_press_ward_credit() -> void:
	await _guarded_credit("force_press")


func test_force_press_farther_attacker() -> void:
	await _crowded("force_press")


func test_blood_sigil_bolt_credit() -> void:
	await _bolt_credit("blood_sigil")


func test_blood_sigil_ward_credit() -> void:
	await _guarded_credit("blood_sigil")


func test_blood_sigil_farther_attacker() -> void:
	await _crowded("blood_sigil")


func test_force_brace_bolt_credit() -> void:
	await _bolt_credit("force_brace")


func test_force_brace_ward_credit() -> void:
	await _guarded_credit("force_brace")


func test_force_brace_farther_attacker() -> void:
	await _crowded("force_brace")


func test_life_seal_bolt_credit() -> void:
	await _bolt_credit("life_seal")


func test_life_seal_ward_credit() -> void:
	await _guarded_credit("life_seal")


func test_life_seal_farther_attacker() -> void:
	await _crowded("life_seal")


func test_snap_well_bolt_credit() -> void:
	await _bolt_credit("snap_well")


func test_snap_well_ward_credit() -> void:
	await _guarded_credit("snap_well")


func test_snap_well_farther_attacker() -> void:
	await _crowded("snap_well")


func test_drive_down_bolt_credit() -> void:
	await _bolt_credit("drive_down")


func test_drive_down_ward_credit() -> void:
	await _guarded_credit("drive_down")


func test_drive_down_farther_attacker() -> void:
	await _crowded("drive_down")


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
	if id in ["sure_hand","high_draw"]:
		var ticket: Dictionary=c.spec.get_meta(ForceCards.TICKET,{})
		if ticket.is_empty() or ticket.origin!=c.spec.subject+"+"+c.spec.payload or ticket.serial!=c.cast_id or ticket.form!=form or ticket.tickets.size()!=1:
			return false
		var first := id=="high_draw"
		var options := ForceCards.pool(c.home.table(),form,first,bool(ticket.stock),bool(ticket.slots))
		var card := ForceCards.draw(options,c.cfg,ticket.serial,c.home.room.seed_of(),first)
		if card!=ticket.tickets[0] or card.get("order")!=c.settled or c.plays.size()!=1 or not is_instance_valid(c.actor):
			return false
		if c.actor.source!=c.source or c.actor.trial_id!=c.trial_id or c.actor.cast_id!=c.cast_id or not is_same(c.actor.struck,c.struck):
			return false
		if not is_equal_approx(float(ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)):
			return false
		if ticket.blood:
			var vein_cost := quote*float(Grammar.school("blood").base_cost)/float(ticket.price.base)
			var remainder := quote-vein_cost
			var actual := minf(maxf(0.0,float(ev.mana_before)),remainder)
			var total := vein_cost*Tuning.f("blood.debt_rate")+remainder-actual
			return c.settled=="blood+arcane" and ex.paid_in_blood and ex.hound_price and ev.open_cut>0 and is_equal_approx(charged,total) and is_equal_approx(ev.blood_debt,total) and is_equal_approx(spent,actual) and is_equal_approx(c.spec.mana_cost,remainder) and is_equal_approx(c.spec.blood_debt,total)
	if c.spec.subject=="blood":
		# A split uses one quote. Only the premium above Blood's share draws mana.
		var base := float(Grammar.school("blood").base_cost)
		var tariff := maxf(base,float(Grammar.school(c.spec.payload).base_cost))
		if base<=0.0 or not is_equal_approx(float(ex.cost_parts.base),tariff):
			return false
		if id!="blood_sigil" or c.spec.payload!="arcane" or tariff<=base or not ex.get("sigil_price",false):
			return false
		var vein := quote*(base/tariff)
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
	return not ex.get("paid_in_blood",false) and not ex.get("sigil_price",false) and is_equal_approx(spent,quote) and is_equal_approx(float(c.spec.mana_cost),quote) \
		and is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt) and is_zero_approx(ev.wound_bleed)


func _credit_contact(d: CreatureDirector, w: Dictionary, credit: Dictionary) -> void:
	if w.is_empty():
		return
	w.debt_before = d.caster.pool.blood_debt_total
	credit.target = w.target
	credit.caster = d.wizard.f.get_instance_id()
	var caster_slot: int = d.wizard.f.slot
	pairs_in(d).said.connect(func(actor: Node, tag: String):
		if tag!="paid_off" or actor.trial_id!=w.trial or actor.source!=d.wizard.f:
			return
		var paid := instance_from_id(int(w.release)) as Node
		if not is_instance_valid(paid) or actor.cast_id!=paid.cast_id:
			return
		var order: String = paid.spec.subject+"+"+paid.spec.payload
		if actor!=paid:
			if credit.id not in ["sure_hand","high_draw"] or actor.get_parent()!=paid or actor!=paid.actor or actor.ev==paid.ev or actor.ev.spec!=actor.spec:
				return
			if actor.get_meta(&"rolled_receipt","")!=order or actor.ev.caster!=paid.ev.caster or actor.spec.subject+"+"+actor.spec.payload!=paid.settled:
				return
			credit.native=paid.settled
		elif credit.id in ["sure_hand","high_draw"]:
			return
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
			credit.cast_event=paid.ev
			credit.serial_trial=w.trial)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial<=0 or trial!=w.trial or f.get_instance_id()!=credit.target or h.momentum()<=0.0:
			return
		# The director chooses the surviving section at the same world point.
		# The flight proxy and the section need not have the same name.
		# The furniture charge only pays off after this director confirms the first blow.
		if credit.id=="force_ram":
			var ram := instance_from_id(int(w.release)) as Node
			if not is_instance_valid(ram) or ram.source!=d.wizard.f or ram.trial_id!=trial:
				return
			for root_hit: HitEvent in ram._bench_contacts.waiting:
				var entry: Dictionary = ram._bench_contacts.waiting[root_hit]
				var arrival: Dictionary = root_hit.get_meta(&"forge_arrival",{})
				if entry.f!=f or entry.h!=root_hit or root_hit.caster_id!=caster_slot or root_hit.get_meta(&"pair","")!="animation+arcane":
					continue
				if arrival.get("receiver")!=p or arrival.get("trial")!=trial or arrival.get("target")!=credit.target or root_hit.part!=String(entry.p.part_name):
					continue
				credit.merge({"original":root_hit,"actor":ram.get_instance_id(),"receiver":credit.target,"surface":entry.p,
					"serial":ram.cast_id,"serial_trial":trial,"cast_event":ram.ev,"prop":ram.prop.id},true)
		var original: HitEvent = credit.get("original")
		if original==null or credit.get("serial_trial",-1)!=trial or d.projectiles.event_for(trial)!=credit.get("cast_event"):
			return
		if not h.point.is_equal_approx(original.point) or h.school!=original.school:
			return
		if not is_instance_valid(p) or p.fighter!=f or h.part.is_empty() or f.body_for(h.part)!=p:
			return
		if result.has("removed") and not result.get("blocked",false) and not result.get("cocoon",false) and not result.get("clot",false) and not result.get("stopped",false) and not result.get("deflected",false):
			credit.school=h.school
			credit.section=h.part
			credit.body=p
			credit.landed=f.get_instance_id())


func _wood(yard: Node,at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var b := Breakable.make(yard,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model = false


func _supply(d: CreatureDirector,a: Creature) -> void:
	var to: Vector3 = (d.player()-a.pos()).slide(UP).normalized()
	for step: float in [1.31,2.63,4.83]:
		_wood(d.yard,a.pos()+to*step+to.cross(UP)*1.12)
	await Kit.steps(self,2)


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","paid_off","returned","sender","hit","pressed","marked","stamped","elbow","knee","parasite",
			"well","snap","caught","lens","sealed","carried","nose","contact","skin","scale_hit"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	var surface := credit.get("surface") as VoxelPart
	if hit==null or hit.school!=credit.get("school") or not is_instance_valid(surface) or hit.momentum()<=0.0:
		return false
	if not is_instance_valid(surface.fighter) or surface.fighter.get_instance_id()!=uid or notes.get("paid_off")!=surface.fighter:
		return false
	if credit.id in ["force_brace","force_guard","force_press","snap_well","emerald_lens"]:
		if hit.school!="arcane" or hit.kind!="blunt" or hit.get_meta(&"force_order",0)!=credit.actor or notes.get("hit")!=surface:
			return false
	if credit.id not in ["sure_hand","high_draw"] and (not hit.get_meta(&"bone_safe",false) or not hit.get_meta(&"school_trial",false)):
		return false
	match credit.id:
		"force_press":
			# A clean target has no earlier wound to cash. The force strike may not consume its own cut.
			return not notes.has("pressed") and not notes.has("pulses") and not notes.has("loss")
		"blood_sigil":
			return hit.school=="blood" and hit.kind=="cut" and hit.wet>0.0 and hit.get_meta(&"red_eye",0)==credit.actor \
				and notes.get("skin")==surface.fighter and notes.get("marked")==uid and notes.get("stamped")==surface and (not coat or notes.get("sender")==surface.fighter)
		"force_brace":
			return notes.get("knee")==surface and surface.fighter.has_meta(&"ord_brace_joint") and surface.fighter.get_meta(&"ord_brace_joint")==instance_from_id(int(credit.actor))
		"life_seal":
			return hit.school=="life" and hit.get_meta(&"living_scale",0)==credit.actor and notes.get("parasite")==uid
		"snap_well":
			return _point_record(notes,"well") and _point_record(notes,"snap") and not notes.snap.is_zero_approx()
		"drive_down":
			return hit.school=="gravity" and hit.velocity.normalized().dot(Vector3.DOWN)>0.99 and _point_record(notes,"landed")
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
	if id in ["force_guard","force_ram"]:
		await _supply(d,d.active[0])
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
	if id in ["force_guard","force_ram"]:
		await _supply(d,d.active[0])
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
	var spec_key: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	var m := await duel({"seed":force_seed(spec_key,"metal")} if id in ["sure_hand","high_draw"] else {})
	await lane(m, 5.86, 5.0)
	if id in ["force_guard","force_ram"]:
		_wood(m.court,foot_of(m.wizard(1).f)+Vector3.BACK*1.17)
		await Kit.steps(self,2)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append([h,_p,_res]))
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
		if id=="drive_down":
			var landed := await until(2*HZ,func():return events.size()>0 and notes.get("paid_off")==own)
			t.check(landed and DuelWard.held(m.wizard(0)) and pane.strikes.size()==first and not notes.has("ward"),"a frontal Ward leaves the overhead column open")
			ci.unpress(1-ci.wand_hand())
			await Kit.steps(self,HZ)
			if t.check(events.size()==1,"one paid vertical impact"):
				var h: HitEvent = events[0][0]
				var limb: VoxelPart = events[0][1]
				var res: Dictionary = events[0][2]
				t.check(h.caster_id==m.wizard(1).f.slot and h.school=="gravity" and h.momentum()>0.0 and h.velocity.normalized().dot(Vector3.DOWN)>0.99
					and is_instance_valid(limb) and limb.fighter==own and not res.is_empty() and not res.get("blocked",false)
					and notes.has("landed") and notes.get("pressure")==own.get_instance_id() and watch.landed and watch.affected
					and watch.struck.has(watch.target) and pane.strikes.size()==first,"paid drop through the open ceiling")
			await Kit.close(self,m)
			return
		if id in ["sure_hand","high_draw"]:
			t.check(c.settled==ForceCards.order("metal",id=="high_draw"),"specific live Ward challenger")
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
