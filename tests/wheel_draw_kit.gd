extends "res://tests/dark_floor_kit.gd"
const Wheel := preload("res://scripts/duel/pairs/wheel_lots.gd")


func wheel_seed(m: DuelMatch,key: String,id: String,form := "bolt",wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var deck := Wheel.pool(Pairs.table(),form,first)
	if not t.check(id in deck,"room supports "+id):
		return
	for seed_value in range(1,55001):
		if not first:
			var die := VfxSeed.rng(home.serial+1,"wheel.1",seed_value)
			if Wheel.Die.pick(deck,die)==id:
				m.opts["seed"] = seed_value
				return
		else:
			var card := Wheel.draw(deck,cfg,home.serial+1,seed_value,true)
			if card.id==id and (not wrong or card.hint!=id):
				m.opts["seed"] = seed_value
				return
	t.check(false,"a native seed selects the intended launch")


func wheel_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := Wheel.pool(Pairs.table(),form,first)
		t.check(options.size()==(10 if first else 2) and not options.has("chaos") and not options.has("levitation"),"only distinct registered endings")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Wheel.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"real registered ending for "+id)
		if not first:
			t.check("space" in options and "arcane" in options,"the two explicit mine entries")
	if not first:
		return
	var deck := Wheel.pool(Pairs.table(),"bolt",true)
	var seen := {}
	var correct := 0
	for i in range(1,2401):
		var card := Wheel.draw(deck,cfg,57,i,true)
		if not t.check(card==Wheel.draw(deck,cfg,57,i,true),"same seed and order"):
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==deck.size() and correct>1260 and correct<1620,"all body choices and a useful but fallible clue")


func wheel_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(Wheel.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	Wheel.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func wheel_ward(id: String,key: String) -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	wheel_seed(m,key,"telekinesis" if key.begins_with("chaos+") else "space")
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
