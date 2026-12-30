extends "res://tests/root_floor_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


const MindBook := preload("res://scripts/duel/pairs/mind_lots.gd")
const ToneBook := preload("res://scripts/duel/pairs/tone_lots.gd")
const DIE_CASTS := ["mind_lot","view_lot","tone_lot","last_crash"]
const STOCK_CASTS := ["evil_eye","unwatched","dance","prop_blast"]


func test_ash_newt_bolt_credit() -> void:
	await _bolt_credit("ash_newt")


func test_ash_newt_ward_credit() -> void:
	await _guarded_credit("ash_newt")


func test_ash_newt_farther_attacker() -> void:
	await _crowded("ash_newt")


func test_hearth_hound_bolt_credit() -> void:
	await _bolt_credit("hearth_hound")


func test_hearth_hound_ward_credit() -> void:
	await _guarded_credit("hearth_hound")


func test_hearth_hound_farther_attacker() -> void:
	await _crowded("hearth_hound")


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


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
	if id in DIE_CASTS:
		var mind := id in ["mind_lot","view_lot"]
		var ticket: Dictionary = c.spec.get_meta(MindBook.TICKET if mind else ToneBook.TICKET,{})
		var first: bool = c.spec.subject=="chaos"
		if ticket.is_empty() or ticket!=c.ticket or ticket.serial!=c.cast_id or ticket.payer!=c.source.get_instance_id() or ticket.origin!=c.spec.subject+"+"+c.spec.payload or ticket.form!=form:
			return false
		if not (MindBook.valid(c,ticket,first) if mind else ToneBook.valid(c,ticket,first)):
			return false
		if ticket.tickets.size()!=1 or ticket.count!=ticket.deck.size() or ticket.deck.is_empty():
			return false
		var card: Dictionary = ticket.tickets[0]
		var order := MindBook.order(card.id,first) if mind else ToneBook.order(card.id,first)
		if card.id not in ticket.deck or card.order!=order or not is_equal_approx(float(ticket.price.base),float(ex.cost_parts.base)) or not is_equal_approx(float(ticket.price.tier),float(ex.cost_parts.tier)):
			return false
		if form=="imbue":
			if c.settled!=order or c.roll_ids!=[order] or not is_instance_valid(c.actor) or c.actor.get_parent()!=c:
				return false
			if c.actor.source!=c.source or c.actor.trial_id!=c.trial_id or c.actor.cast_id!=c.cast_id or not is_same(c.actor.struck,c.struck):
				return false
	return not ex.get("paid_in_blood",false) and is_equal_approx(spent,quote) and is_equal_approx(float(c.spec.mana_cost),quote) \
		and is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt) and is_zero_approx(ev.wound_bleed)


func _credit_contact(d: CreatureDirector,w: Dictionary,credit: Dictionary) -> void:
	if w.is_empty():
		return
	w.debt_before = d.caster.pool.blood_debt_total
	credit.target = w.target
	credit.caster = d.wizard.f.get_instance_id()
	var caster_slot: int = d.wizard.f.slot
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial<=0 or trial!=w.trial or f.get_instance_id()!=credit.target or h.momentum()<=0.0:
			return
		var root := instance_from_id(int(w.release)) as Node
		var spell: SpellSpec = d._blow.get("spec")
		if not is_instance_valid(root) or root.source!=d.wizard.f or root.trial_id!=trial or d._blow.id!=credit.target or spell==null:
			return
		var event: HitEvent = spell.get_meta(&"pair_contact",null)
		var key: String = root.spec.subject+"+"+root.spec.payload
		if event==null or event.caster_id!=caster_slot or event.momentum()<=0.0 or event.get_meta(&"pair","")!=key:
			return
		var actor := root
		if credit.id in DIE_CASTS:
			actor = instance_from_id(int(event.get_meta(&"rolled_actor",0))) as Node
			if not is_instance_valid(actor) or actor.get_parent()!=root or actor not in root.plays or actor.source!=root.source or actor.trial_id!=trial or actor.cast_id!=root.cast_id:
				return
			var card: Dictionary = root.ticket.tickets[0]
			if actor.ev==root.ev or actor.ev.spec!=actor.spec or actor.ev.caster!=root.ev.caster or actor.get_meta(&"rolled_receipt","")!=key or actor.spec.subject+"+"+actor.spec.payload!=card.order:
				return
			if root.actor!=actor or root.roll_ids!=[card.order] or not is_same(actor.struck,root.struck) or root.settled!=card.order or not is_same(actor._given,root._given):
				return
			credit.native=card.order
			credit.card=card.id
		if not actor.struck.has(credit.target) or spell.subject!=actor.spec.subject or spell.payload!=actor.spec.payload or spell.form!=actor.spec.form:
			return
		var part: Array = actor._last_surface.get(credit.target,[])
		if part.size()!=3 or not event.point.is_finite() or not event.point.is_equal_approx(part[1]):
			return
		var proxy: VoxelPart = part[0]
		if not is_instance_valid(proxy) or proxy.fighter!=f or proxy.missing or proxy.severed or event.part!=String(proxy.part_name):
			return
		credit.original=event
		credit.receiver=f.get_instance_id()
		credit.surface=proxy
		credit.actor=actor.get_instance_id()
		credit.serial=root.cast_id
		credit.serial_trial=trial
		credit.cast_event=root.ev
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


func _expose_quarry(c: Node,event: String) -> void:
	if event=="quarry" and c.spec.subject+"+"+c.spec.payload=="animation+psychic":
		var tool: Node3D = c.walkers.back()
		c.lit_segment(tool.global_position-UP*0.11,tool.global_position+UP*0.16,0.18)


func _stock_for(id: String,d: CreatureDirector) -> void:
	if id in STOCK_CASTS:
		await _supply(d,d.active[0])
	if id=="unwatched":
		pairs_in(d).said.connect(_expose_quarry)


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","paid_off","returned","board","reversed","cushioned","deep","rung","silenced","fitted","rang","shard","burned","landed_on","dazed"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary,credit: Dictionary,uid: int,coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	var surface := credit.get("surface") as VoxelPart
	if hit==null or hit.school!=credit.get("school") or not is_instance_valid(surface) or hit.momentum()<=0.0:
		return false
	if not is_instance_valid(surface.fighter) or surface.fighter.get_instance_id()!=uid or notes.get("paid_off")!=surface.fighter:
		return false
	if credit.id in DIE_CASTS:
		var first: bool = credit.id in ["view_lot","last_crash"]
		var native: String = MindBook.order(credit.card,first) if credit.id in ["mind_lot","view_lot"] else ToneBook.order(credit.card,first)
		return hit.get_meta(&"rolled_actor",0)==credit.actor and credit.native==native and notes.get("paid_orders")==1 and notes.get("orders")==[native] and notes.get("rolled")==native
	match credit.id:
		"unwatched":
			return hit.school=="animation" and int(hit.get_meta(&"origin_piece",0))!=0 and notes.has("board")
		"evil_eye":
			return hit.school=="psychic" or (hit.school=="animation" and int(hit.get_meta(&"origin_piece",0))!=0)
		"fault_bell":
			return hit.school=="gravity" and hit.velocity.normalized().dot(Vector3.DOWN)>0.99
		"chime_lane","double_beat":
			return hit.school=="sound"
		"bell_shirt":
			return hit.school=="alchemy"
		"prop_blast":
			return hit.school=="animation" and int(hit.get_meta(&"origin_piece",0))!=0 and hit.has_meta(&"instrument")
		"dance":
			return hit.school=="sound" or (hit.school=="animation" and int(hit.get_meta(&"origin_piece",0))!=0)
		"ash_newt","hearth_hound":
			return hit.school in ["beasts","fire"] and (notes.has("appeared") or notes.has("contact"))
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
	await _stock_for(id,d)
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
	await _stock_for(id,d)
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
	# A waiting animal sweeps from the previous shoulder position.
	# One long test warp evicts it before the actual attacker is present.
	var start := foot_of(f)
	var end := near_.pos().slide(UP)+axis*1.09
	var pieces := maxi(1,ceili(start.distance_to(end)/0.64))
	for i: int in pieces:
		f.teleport(start.lerp(end,float(i+1)/float(pieces)),true)
		await Kit.steps(self,2)
	if not t.check(is_instance_valid(c) and c.coat>0.0 and c.pets.size()==1 and is_instance_valid(c.pets[0])
			and c.pets[0].waiting and c.pets[0].get_meta(&"raised_by",-1)==f.get_instance_id() and not c.told.has("blocked")
			and not c.told.has("shed") and w.struck.is_empty() and not w.affected,id+" live companion reaches its wearer before the real strike"):
		await shut(d)
		return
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


func _rival_seed(m: DuelMatch,key: String,id: String,form := "bolt",wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var probe := SpellSpec.new()
	probe.subject = key.split("+")[0]
	probe.payload = key.split("+")[1]
	probe.form = form
	var from := m.wizard(1).f
	var at := m.wizard(0).f.torso.global_position
	var mind := key.contains("psychic")
	var offered := MindBook.deal(home,probe,from,at,home.serial+1) if mind else ToneBook.deal(home,probe,from,at,home.serial+1)
	if not t.check(not offered.is_empty() and id in offered.deck,"real opposing quote offers "+id):
		return
	for v: int in range(1,55001):
		var card := MindBook.draw(offered.deck,cfg,home.serial+1,v,first) if mind else ToneBook.draw(offered.deck,cfg,home.serial+1,v,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = v
			return
	t.check(false,"a real seed selects the paid order")


func _guarded_credit(id: String) -> void:
	var spec_key: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	var m := await duel()
	await lane(m,5.86,5.93)
	if id in STOCK_CASTS:
		_wood(m.court,foot_of(m.wizard(1).f)+Vector3.BACK*1.17)
		await Kit.steps(self,2)
	if id=="unwatched":
		pairs_of(m).said.connect(_expose_quarry)
	var wanted := "psychic" if id=="view_lot" else ("sound" if id=="last_crash" else "light")
	if id in DIE_CASTS:
		_rival_seed(m,spec_key,wanted)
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
		if id in DIE_CASTS:
			t.check(c.ticket.origin==spec_key and c.ticket.tickets[0].id==wanted,id+" one paid outcome before interception")
		if id=="fault_bell":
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


func test_firewild_bolt_credit() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,"firewild","bolt")
	w.debt_before = d.caster.pool.blood_debt_total
	var seeds := []
	d.yard.solid.contacted.connect(func(p: SolidPieces.Piece,hit: Dictionary) -> void:
		if p.school!="fire" or not hit.get("first",false) or p.ward_hit:
			return
		var cast: Node = p.get_meta(&"unique_pair",null)
		if not is_instance_valid(cast) or cast.get_instance_id()!=w.release or cast.cast_id!=p.cast or cast.trial_id!=w.trial:
			return
		var limb := hit.get("part") as VoxelPart
		if is_instance_valid(limb) and is_instance_valid(limb.fighter) and limb.fighter.get_instance_id()==w.target:
			seeds.append({"at":hit.at+hit.normal*0.06,"part":limb.part_name,"serial":p.cast}))
	var c := await cast_at(d,a,BOOK["firewild"])
	if _paid_in_room(d,c,w,"firewild","bolt"):
		var notes: Dictionary = c.told
		var serial: int = c.cast_id
		var lost := await _await_sweep_loss(w,HZ*4)
		t.check(lost and seeds.size()==1 and seeds.front().serial==serial and seeds.front().at.is_equal_approx(notes.get("opened",Vector3.INF)),"real seed opens on the credited toad, cells lost "+str(w.lost)+" notes "+str(notes.keys()))
	await shut(d)


func test_firewild_ward_credit() -> void:
	var m := await duel()
	await lane(m,5.86,5.93)
	var ci := m.court.caster
	var own := m.wizard(0).f
	var cs: Caster = m.casters[1]
	var ward := DuelWard.of(m.wizard(0))
	var watch := _watch_sweep(pairs_of(m),cs,own,"firewild","bolt")
	var hits := gravity_hits(m,own,"fire+nature")
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var first := ward.strikes.size()
	watch.debt_before = cs.pool.blood_debt_total
	var c := await rival_casts(m,BOOK["firewild"])
	if _paid_sweep(watch,cs,c,"firewild Ward") and t.check(_mana(c,"firewild","bolt",cs,watch) and c.source==m.wizard(1).f and c.ev.caster==m.wizard(1),"paid by the opposite hand"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return ward.strikes.size()>first) and DuelWard.held(m.wizard(0)),"a raised physical pane meets the seed")
		ci.unpress(1-ci.wand_hand())
		await Kit.steps(self,3*HZ)
		t.check(ward.strikes.size()==first+1 and float(ward.strikes[first].cost)>0.0 and hits.is_empty() and not watch.landed and not watch.affected and not watch.struck.has(watch.target) and not notes.has("opened") and not notes.has("gripped"),"intercepted seed spends the pane once, never opens behind it")
	else:
		ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_firewild_farther_attacker() -> void:
	var id := "firewild"
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	w.debt_before = d.caster.pool.blood_debt_total
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue"):
		await shut(d)
		return
	if not t.check(c.lasting and int(c.coat.left)==1 and c.source==f and not w.affected and w.struck.is_empty(),"one new thorn ready"):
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
			and w.struck.is_empty() and victims.is_empty() and c.told.has("shed") and int(c.coat.left)==0, id + " one real attacker before any reply")
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and notes.get("pressure")==far_w.target and notes.get("returned")==far_w.target)
	t.check(removed and notes.get("shed")==far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)
