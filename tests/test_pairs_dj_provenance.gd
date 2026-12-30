extends "res://tests/brass_draw_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


const Draw := preload("res://scripts/duel/pairs/prop_draw_lots.gd")


func test_volatile_bolt_credit() -> void:
	await _bolt_credit("volatile")


func test_volatile_ward_credit() -> void:
	await _guarded_credit("volatile")


func test_volatile_farther_attacker() -> void:
	await _crowded("volatile")


func test_patchwork_bolt_credit() -> void:
	await _bolt_credit("patchwork")


func test_patchwork_ward_credit() -> void:
	await _guarded_credit("patchwork")


func test_patchwork_farther_attacker() -> void:
	await _crowded("patchwork")


func test_lucky_prop_bolt_credit() -> void:
	await _bolt_credit("lucky_prop")


func test_lucky_prop_ward_credit() -> void:
	await _guarded_credit("lucky_prop")


func test_lucky_prop_farther_attacker() -> void:
	await _crowded("lucky_prop")


func test_spinning_prop_bolt_credit() -> void:
	await _bolt_credit("spinning_prop")


func test_spinning_prop_ward_credit() -> void:
	await _guarded_credit("spinning_prop")


func test_spinning_prop_farther_attacker() -> void:
	await _crowded("spinning_prop")


func test_carousel_bolt_credit() -> void:
	await _bolt_credit("carousel")


func test_carousel_ward_credit() -> void:
	await _guarded_credit("carousel")


func test_carousel_farther_attacker() -> void:
	await _crowded("carousel")


func test_flip_drop_bolt_credit() -> void:
	await _bolt_credit("flip_drop")


func test_flip_drop_ward_credit() -> void:
	await _guarded_credit("flip_drop")


func test_flip_drop_farther_attacker() -> void:
	await _crowded("flip_drop")


func prop_draw_seed(m: DuelMatch,key: String,id: String,form := "bolt",seat := 0,wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var f := m.wizard(seat).f
	var mask := Draw.availability(home,f)
	var deck := Draw.pool(Pairs.table(),form,first,mask,Draw.RoomSeats.summon_space(home,f),false,Draw.can_pay(f))
	if not t.check(id in deck,"fixture supports "+id):
		return
	for seed_value in range(1,55001):
		var card := Draw.draw(deck,cfg,home.serial+1,seed_value,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = seed_value
			return
	t.check(false,"a deterministic room seed selects the registered order")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return (notes.has("shed") or (_credit.id=="lucky_prop" and _credit.get("burst_spent",false))) and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _mana(c: Node, id: String, form: String, pen: Caster, observed: Dictionary) -> bool:
	if not is_instance_valid(c) or c.ev.stroke==null or c.spec.form!=form or c.spec!=c.ev.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	if c.spec.subject!=GlyphBank.school_of(BOOK[id][0]) or c.spec.payload!=GlyphBank.school_of(BOOK[id][1]) or not c.home.room.spent(c.ev):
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
	if id in ["volatile","patchwork","lucky_prop","spinning_prop","orb_wheel","light_lot"]:
		const BrassCase := preload("res://scripts/duel/pairs/brass_lots.gd")
		const PropCase := preload("res://scripts/duel/pairs/prop_draw_lots.gd")
		const WheelCase := preload("res://scripts/duel/pairs/wheel_lots.gd")
		var brass := id in ["volatile","patchwork"]
		var wheel := id in ["orb_wheel","light_lot"]
		var token: StringName = BrassCase.TICKET if brass else (WheelCase.TICKET if wheel else PropCase.TICKET)
		var ticket: Dictionary = c.spec.get_meta(token,{})
		var first: bool = c.spec.subject=="chaos"
		if ticket.is_empty() or ticket.serial!=c.cast_id or ticket.payer!=c.source.get_instance_id() or ticket.origin!=c.spec.subject+"+"+c.spec.payload or ticket.form!=form:
			return false
		var available: Array
		if brass:
			available=BrassCase.pool(c.home.table(),form,first,bool(ticket.stock),bool(ticket.slots),bool(ticket.ally),bool(ticket.arm))
		elif wheel:
			available=WheelCase.pool(c.home.table(),form,first)
		else:
			available=PropCase.pool(c.home.table(),form,first,int(ticket.stock),bool(ticket.slots),bool(ticket.ally),bool(ticket.arm))
		if available.is_empty() or available.size()!=ticket.count:
			return false
		var order := ""
		if id=="orb_wheel":
			if not ticket.tickets.is_empty() or ticket.blood or c.options!=available:
				return false
		else:
			if ticket.tickets.size()!=1:
				return false
			var card: Dictionary = ticket.tickets[0]
			order=BrassCase.order(card.id,first) if brass else (WheelCase.order(card.id,first) if wheel else PropCase.order(card.id,first))
			if card.id not in available or card.order!=order:
				return false
			if id=="volatile":
				if c.hidden!=card.id or c.told.get("paid_orders")!=1:
					return false
			else:
				if c.settled!=order or not is_instance_valid(c.actor) or c.actor.get_parent()!=c or c.actor.spec.subject+"+"+c.actor.spec.payload!=order:
					return false
				if c.actor.source!=c.source or c.actor.trial_id!=c.trial_id or c.actor.cast_id!=c.cast_id or not is_same(c.actor.struck,c.struck):
					return false
		if ticket.blood!=(order in ["blood+alchemy","blood+animation"]):
			return false
		if not is_equal_approx(float(ticket.price.base),float(ex.cost_parts.base)) or not is_equal_approx(float(ticket.price.tier),float(ex.cost_parts.tier)):
			return false
		if ticket.blood:
			var base := float(Grammar.school("blood").base_cost)
			var cut := quote*minf(1.0,base/float(ticket.price.base))
			var debt := cut*Tuning.f("blood.debt_rate")
			return order in ["blood+alchemy","blood+animation"] and ex.paid_in_blood and debt>0.0 and ev.open_cut>0.0 \
				and is_equal_approx(charged,debt) and is_equal_approx(ev.blood_debt,debt) and is_equal_approx(c.spec.blood_debt,debt) \
				and is_equal_approx(ev.wound_bleed,debt*Tuning.f("blood.debt_bleed_per_mana")) \
				and is_equal_approx(spent,quote-cut) and is_equal_approx(c.spec.mana_cost,quote-cut)
	return not ex.get("paid_in_blood",false) and is_equal_approx(spent,quote) and is_equal_approx(float(c.spec.mana_cost),quote) \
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
			if credit.id not in ["patchwork","lucky_prop","spinning_prop","light_lot"] or actor.get_parent()!=paid or actor!=paid.actor or actor.ev==paid.ev or actor.ev.spec!=actor.spec:
				return
			if actor.get_meta(&"rolled_receipt","")!=order or actor.ev.caster!=paid.ev.caster or actor.spec.subject+"+"+actor.spec.payload!=paid.settled:
				return
			credit.native=paid.settled
		elif credit.id in ["patchwork","lucky_prop","spinning_prop","light_lot"]:
			return
		var receiver := actor.told[tag] as Fighter
		if not is_instance_valid(receiver) or receiver.get_instance_id()!=credit.target:
			return
		var surface: Array = actor._last_surface.get(credit.target,[])
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0 or e.spec!=actor.ev.spec:
				continue
			var h: HitEvent = e.contact
			if h.caster_id!=caster_slot or h.momentum()<=0.0 or h.get_meta(&"pair","")!=order or e.school!=h.school:
				continue
			if not h.point.is_finite() or not h.point.is_equal_approx(e.at):
				continue
			if surface.size()!=3 or not h.point.is_equal_approx(surface[1]):
				continue
			var proxy: VoxelPart = surface[0]
			if not is_instance_valid(proxy) or h.part!=String(proxy.part_name):
				continue
			if not is_instance_valid(proxy) or proxy.fighter!=receiver or proxy.missing or proxy.severed:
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
		if credit.id=="twin_fall" or credit.id in ["lucky_prop","spinning_prop"]:
			var ram := instance_from_id(int(w.release)) as Node
			if not is_instance_valid(ram) or ram.source!=d.wizard.f or ram.trial_id!=trial:
				return
			var carrier: Node = ram.actor if credit.id!="twin_fall" else ram
			if not is_instance_valid(carrier) or carrier.source!=ram.source or carrier.trial_id!=trial or carrier.cast_id!=ram.cast_id:
				return
			if not "_bench_contacts" in carrier and not credit.has("original"):
				return
			if carrier!=ram:
				if carrier.get_parent()!=ram or carrier.get_meta(&"rolled_receipt","")!=ram.spec.subject+"+"+ram.spec.payload or carrier.spec.subject+"+"+carrier.spec.payload!=ram.settled or carrier.ev.caster!=ram.ev.caster:
					return
				credit.native=ram.settled
			var pending: Dictionary = carrier._bench_contacts.waiting if "_bench_contacts" in carrier else {}
			for root_hit: HitEvent in pending:
				var entry: Dictionary = carrier._bench_contacts.waiting[root_hit]
				var arrival: Dictionary = root_hit.get_meta(&"forge_arrival",{})
				if entry.f!=f or entry.h!=root_hit or root_hit.caster_id!=caster_slot or root_hit.get_meta(&"pair","")!=ram.spec.subject+"+"+ram.spec.payload:
					continue
				if arrival.get("receiver")!=p or arrival.get("trial")!=trial or arrival.get("target")!=credit.target or root_hit.part!=String(entry.p.part_name):
					continue
				credit.merge({"original":root_hit,"actor":carrier.get_instance_id(),"receiver":credit.target,"surface":entry.p,
					"serial":ram.cast_id,"serial_trial":trial,"cast_event":ram.ev,"prop":carrier.prop.id},true)
		# The actor can acknowledge the contact after Rooms has already removed
		# its waiting item. Take the precise original from this director blow.
		if credit.id=="patchwork":
			var root := instance_from_id(int(w.release)) as Node
			var spell: SpellSpec = d._blow.get("spec")
			if not is_instance_valid(root) or root.source!=d.wizard.f or root.trial_id!=trial or d._blow.id!=credit.target or spell==null:
				return
			var child: Node = root.actor
			var event: HitEvent = spell.get_meta(&"pair_contact",null)
			if not is_instance_valid(child) or child.get_parent()!=root or child.trial_id!=trial or child.cast_id!=root.cast_id or child.source!=root.source or event==null:
				return
			var recipient: int = f.get_instance_id()
			var part: Array = child._last_surface.get(recipient,[])
			if part.size()!=3 or not is_instance_valid(part[0]) or part[0].fighter!=f or part[0].missing or part[0].severed or String(part[0].part_name)!=event.part or not event.point.is_equal_approx(part[1]):
				return
			if event.caster_id!=caster_slot or event.momentum()<=0.0 or event.get_meta(&"pair","")!="chaos+alchemy" or event.get_meta(&"rolled_actor",0)!=child.get_instance_id():
				return
			if child.ev==root.ev or child.ev.spec!=child.spec or child.ev.caster!=root.ev.caster or child.get_meta(&"rolled_receipt","")!="chaos+alchemy" or child.spec.subject+"+"+child.spec.payload!=root.settled:
				return
			if not is_same(child.struck,root.struck) or not root.struck.has(recipient) or spell.subject!=child.spec.subject or spell.payload!=child.spec.payload or spell.form!=child.spec.form:
				return
			if event.get_meta(&"ord_quilt_cast",-1)!=root.cast_id:
				return
			credit.merge({"original":event,"actor":child.get_instance_id(),"receiver":recipient,"surface":part[0],"native":root.settled,
				"serial":root.cast_id,"serial_trial":trial,"cast_event":root.ev},true)
			print("ROLL_CONTACT ",credit.id," actor=",credit.actor," native=",credit.native," trial=",trial," cast=",credit.serial," recipient=",recipient," surface=",event.part," limb=",h.part," J=",event.momentum())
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
	_wood(d.yard,d.player().slide(UP)+to.cross(UP)*1.17)
	for step: float in [1.31,2.63,4.83]:
		_wood(d.yard,a.pos()+to*step+to.cross(UP)*1.12)
	await Kit.steps(self,2)


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","paid_off","returned","scale_hit","contact","lit","orbit","beast_tipped","watching","crash","together","pad_up","body_bank","settled_gate"]:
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
	if credit.id in ["patchwork","lucky_prop","spinning_prop","light_lot"]:
		return hit.get_meta(&"rolled_actor",0)==credit.actor and notes.get("rolled")==credit.native \
			and notes.get("orders")==[credit.native] and notes.get("paid_orders")==1 and not notes.has("invalid_ticket")
	if not hit.get_meta(&"school_trial",false):
		return false
	match credit.id:
		"volatile":
			return hit.school=="alchemy" and hit.get_meta(&"transmute_owner",0)==credit.actor and notes.get("contact")==surface and notes.get("lit")==1 and notes.get("paid_orders")==1 and (not coat or notes.get("tagged_sender")==uid)
		"carousel":
			return hit.school=="levitation" and notes.get("orbit")==uid
		"flip_drop":
			return hit.school=="gravity" and hit.velocity.normalized().dot(Vector3.DOWN)>0.99 and _point_record(notes,"landed") and notes.get("beast_tipped")==uid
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
	if id in ["lucky_prop","spinning_prop","ceiling_drop","twin_fall"]:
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
	if id in ["lucky_prop","spinning_prop","ceiling_drop","twin_fall"]:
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
	if id=="lucky_prop" and notes.has("burst_coat"):
		var native: Node = c.actor
		credit.burst_spent = is_instance_valid(native) and native.cast_id==c.cast_id and native.trial_id==w.trial and native.source==f and native.get_meta(&"rolled_receipt","")=="animation+chaos" and native.coat<=0.0 and not native._answer.is_empty()
		print("PROP_SPENT ",id," serial=",c.cast_id," trial=",w.trial," spent=",credit.burst_spent," victims=",victims)
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty() and (c.told.has("shed") or credit.get("burst_spent",false)) and is_zero_approx(c.coat), id + " one real attacker before any reply")
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and _rider(notes, credit, far_w.target, true))
	t.check(removed and _returned(notes,credit,far_w.target), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var spec_key: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	var school: String = {"volatile": "water", "patchwork": "water", "lucky_prop": "arcane", "spinning_prop": "fire"}.get(id,"")
	var m := await duel({"seed":brass_seed(spec_key,school)} if id in ["volatile","patchwork"] else {})
	await lane(m,5.86,5.93)
	if id in ["lucky_prop","spinning_prop","ceiling_drop","twin_fall"]:
		_wood(m.court,foot_of(m.wizard(0).f)+Vector3.BACK*1.17)
		_wood(m.court,foot_of(m.wizard(1).f)+Vector3.BACK*1.17)
		await Kit.steps(self,2)
	if id in ["lucky_prop","spinning_prop"]:
		prop_draw_seed(m,spec_key,school,"bolt",1)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	t.check(is_zero_approx(own.armor_weight()) and is_zero_approx(m.wizard(1).f.armor_weight()),id+" two real unarmored wizards")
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
		if not school.is_empty() and id!="orb_wheel":
			var selected: String = (school+"+"+c.spec.payload) if c.spec.subject=="chaos" else (c.spec.subject+"+"+school)
			t.check(("alchemy+"+c.hidden if id=="volatile" else c.settled)==selected,id+" native order on the live opposing hand")
		if id=="flip_drop":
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
