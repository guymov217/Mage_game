extends "res://tests/clutter_kit.gd"
## Select the seed only after the fixture has supplied real props and slots.
const Draw := preload("res://scripts/duel/pairs/prop_draw_lots.gd")


func windy_paid(c: Node,id: String,form: String) -> bool:
	if is_instance_valid(c) and c.spec!=null and c.spec.has_meta(Draw.TICKET) and c.ticket.get("blood",false):
		return t.check(c.ev.stroke!=null and c.spec.subject==GlyphBank.school_of(BOOK[id][0]) and c.spec.payload==GlyphBank.school_of(BOOK[id][1]) and c.spec.form==form and c.ev.blood_debt>0.0,"one genuine forearm payment")
	return super(c,id,form)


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


func prop_draw_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(Draw.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	Draw.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)*(1.0-float(c.cfg.get("reserve",0.0)))/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func prop_draw_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := Draw.pool(Pairs.table(),form,first,63)
		var no_slot := Draw.pool(Pairs.table(),form,first,63,false,false,false)
		t.check(options.size()>=9 and not options.has("chaos") and not options.has("animation"),"distinct registered cells")
		t.check((no_slot.is_empty() if first else not no_slot.has("telekinesis")),"real stock and payment locks")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Draw.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"registered native ending for "+id)
		t.check(Draw.pool(Pairs.table(),form,first,0).is_empty(),"no unsupported animation")
	var deck := Draw.pool(Pairs.table(),"bolt",first,63)
	var seen := {}
	var correct := 0
	for i in range(1,2401):
		var card := Draw.draw(deck,cfg,57,i,first)
		if not t.check(card==Draw.draw(deck,cfg,57,i,first),"same seed and order"):
			return
		seen[card.id] = int(seen.get(card.id,0))+1
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==deck.size(),"every available body was drawn")
	if first:
		t.check(correct>1260 and correct<1620,"a useful but fallible colour clue")
	else:
		t.check(correct==0,"sealed trace")


func prop_draw_ward(id: String,key: String) -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	prop_draw_seed(m,key,"fire" if key.begins_with("chaos+") else "arcane","bolt",1)
	var ci := m.court.caster
	var hits := gravity_hits(m,m.wizard(0).f,key)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[id])
	if windy_paid(c,id,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("ward") and hits.is_empty() and not notes.has("pressure"),"a real facing Ward stops this ordered child")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


## The real rival pays for the incoming Bolt. Do not trigger the reply by hand.
func prop_rival(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id],{"pairs_both_seats":true,"foe":"still"})
	await lane(m,4.9,5.93)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	prop_draw_seed(m,order,"arcane" if id=="lucky_prop" else "fire","imbue")
	var c := await cast_pair(m,BOOK[id],"imbue",f.torso.global_position,0.16)
	if not windy_paid(c,id,"imbue"):
		await Kit.close(self,m)
		return
	var marks: Dictionary = c.told
	var incoming := []
	var applied := []
	var parts := []
	var uid := f.get_instance_id()
	c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,p: VoxelPart,res: Dictionary) -> void:
		if not is_instance_valid(p) or p.fighter!=who or not h.point.is_finite() or h.momentum()<=0.0 or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("cocoon",false) or res.get("clot",false) or res.get("deflected",false):
			return
		if who==me and h.caster_id==f.slot and h.get_meta(&"pair","")=="water+alchemy" and incoming.is_empty():
			t.check(applied.is_empty() and parts.is_empty(),"deferred reply, no re-entry from the incoming strike")
			incoming.append(p.part_name)
		elif who==f and h.caster_id==me.slot and h.get_meta(&"pair","")==order:
			parts.append(p.part_name))
	_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.86)
	await Kit.steps(self,9)
	t.check(c.coat>0.0 and not marks.has("shed") and applied.is_empty() and parts.is_empty(),"armed only after the original payment")
	var first: int = m.casters[1].events.size()
	await rival_casts(m,BOOK["clay"])
	var paid: Array = m.casters[1].events.slice(first).filter(func(e: CastEvent):return e.mana_before>e.mana_after)
	t.check(paid.size()==1 and paid[0].caster==m.wizard(1) and paid[0].stroke!=null and paid[0].spec.subject=="water" and paid[0].spec.payload=="alchemy" and paid[0].spec.form=="bolt" and paid[0].has_meta(&"unique_pair"),"one paid attack from the other seat")
	t.check(await until(HZ,func():return not incoming.is_empty() and not parts.is_empty() and marks.has("returned")),"accepted attacking and returning body contacts")
	await Kit.steps(self,10)
	t.check(marks.has("shed") and (not is_instance_valid(c) or c.coat<=0.0) and applied==[uid] and marks.get("paid_off")==f and marks.get("returned")==uid and marks.get("pressure")==uid,"the right wizard once, original sleeve spent")
	print("PROP_RIVAL ",id," incoming=",incoming," return=",parts," applied=",applied," target=",uid," notes=",marks.keys())
	await Kit.close(self,m)
