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
