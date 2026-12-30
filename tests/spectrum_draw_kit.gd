extends "res://tests/dark_floor_kit.gd"
const SpectrumCards := preload("res://scripts/duel/pairs/spectrum_lots.gd")


func spectrum_seed(m: DuelMatch,key: String,id: String,form := "bolt",seat := 0) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var probe := SpellSpec.new()
	probe.subject = key.split("+")[0]
	probe.payload = key.split("+")[1]
	probe.form = form
	var point := m.wizard(1-seat).f.torso.global_position
	var offered := SpectrumCards.deal(home,probe,m.wizard(seat).f,point,home.serial+1)
	if not t.check(not offered.is_empty() and id in offered.deck,"a real room can roll "+id):
		return
	for seed_value in range(1,55001):
		var card := SpectrumCards.draw(offered.deck,cfg,home.serial+1,seed_value,first)
		if card.id==id:
			m.opts["seed"] = seed_value
			return
	t.check(false,"a native seed selects the intended launch")


func spectrum_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := SpectrumCards.pool(Pairs.table(),form,first,true)
		if not first:
			for blocked: String in ["animation","beasts","space","illusion"]:
				t.check(blocked not in options,"exclude noninstant "+blocked)
		var small := SpectrumCards.pool(Pairs.table(),form,first,false,false,false,false)
		t.check(options.size()==(26 if first else 22) and not options.has("chaos") and not options.has("light"),"all distinct authored addresses")
		t.check("animation" not in small and "beasts" not in small and (not first or "blood" not in small),"unavailable reserve, slot or blood withheld")
		for id: String in options:
			var row: Dictionary = Pairs.table()[SpectrumCards.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"real native "+form+" for "+id)
	var seen := {}
	var correct := 0
	var options := SpectrumCards.pool(Pairs.table(),"bolt",first,true)
	for i in range(1,2401):
		var card := SpectrumCards.draw(options,cfg,57,i,first)
		if not t.check(card==SpectrumCards.draw(options,cfg,57,i,first),"stable hand"):
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==options.size() and correct==(0 if first else 2400),"white reveals nothing and spectrum always shows its school")


func spectrum_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(SpectrumCards.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	SpectrumCards.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"the same preview is free")
	for child: Variant in c.plays:
		if not is_instance_valid(child):
			continue
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(float(child.budget)<=float(c.budget)+0.001 and child.spec.power<=2.25,"one finite child")
	t.check(c.budget<=float(c.home.room.limits().max_J)+0.001,"within the room limit")


func spectrum_ward(id: String,key: String) -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	spectrum_seed(m,key,"alchemy","bolt",1)
	var ci := m.court.caster
	var hits := gravity_hits(m,m.wizard(0).f,key)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[id])
	if windy_paid(c,id,"bolt"):
		t.check(c.ticket.payer==m.wizard(1).f.get_instance_id() and c.ticket.tickets.front().id=="alchemy","the opposing hand drew the expected card")
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("ward") and hits.is_empty() and not notes.has("pressure"),"a real facing Ward stops this ordered child")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)
