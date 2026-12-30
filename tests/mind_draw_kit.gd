extends "res://tests/dark_floor_kit.gd"
const MindCards := preload("res://scripts/duel/pairs/mind_lots.gd")


func mind_seed(m: DuelMatch,key: String,id: String,form := "bolt",wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var probe := SpellSpec.new()
	probe.subject = key.split("+")[0]
	probe.payload = key.split("+")[1]
	probe.form = form
	var point := m.wizard(1).f.torso.global_position
	var offered := MindCards.deal(home,probe,m.wizard(0).f,point,home.serial+1)
	if not t.check(not offered.is_empty() and id in offered.deck,"a real room can roll "+id):
		return
	for seed_value in range(1,55001):
		var card := MindCards.draw(offered.deck,cfg,home.serial+1,seed_value,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = seed_value
			return
	t.check(false,"a native seed selects the intended launch")


func mind_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := MindCards.pool(Pairs.table(),form,first,true)
		var small := MindCards.pool(Pairs.table(),form,first,false,false,false)
		t.check(options.size()==27 and not options.has("chaos"),"all distinct authored addresses")
		t.check("animation" not in small and "beasts" not in small and "necromancy" not in small and (not first or "blood" not in small),"unavailable reserve, slot or blood withheld")
		for id: String in options:
			var row: Dictionary = MindCards.row(Pairs.table(),MindCards.order(id,first))
			t.check(form in row.forms and ResourceLoader.exists(row.script),"real native "+form+" for "+id)
	var seen := {}
	var correct := 0
	var options := MindCards.pool(Pairs.table(),"bolt",first,true)
	for i in range(1,2401):
		var card := MindCards.draw(options,cfg,57,i,first)
		if not t.check(card==MindCards.draw(options,cfg,57,i,first),"stable hand"):
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==options.size() and (correct>1260 and correct<1620 if first else correct==2400),"private hints are exact and public hints are partial")


func mind_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(MindCards.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	MindCards.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"the same preview is free")
	for child: Variant in c.plays:
		if not is_instance_valid(child):
			continue
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(float(child.budget)<=float(c.budget)+0.001 and child.spec.power<=2.25,"one finite child")
	t.check(c.budget<=float(c.home.room.limits().max_J)+0.001,"within the room limit")


func mind_ward(id: String,key: String) -> void:
	var m := await duel()
	await lane(m,5.8,5.0)
	mind_seed(m,key,"psychic" if key.begins_with("chaos+") else "light")
	var ci := m.court.caster
	var hits := gravity_hits(m,m.wizard(0).f,key)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	# A facing Ward can end the cast in start(). Read the real actor
	# at interception rather than looking up a freed node after pen-up.
	var struck := []
	var pen: Caster = m.casters[1]
	var first := pen.events.size()
	pairs_of(m).said.connect(func(actor: Node,event: String) -> void:
		if event=="ward" and actor.source==m.wizard(1).f and windy_paid(actor,id,"bolt"):
			struck.append({"event":actor.ev,"notes":actor.told,"held":DuelWard.held(m.wizard(0))}))
	await rival_casts(m,BOOK[id])
	await Kit.steps(self,HZ)
	var paid := pen.events.slice(first).filter(func(e: CastEvent):return e.blood_debt>0.0 or e.mana_before>e.mana_after)
	t.check(struck.size()==1 and paid.size()==1 and paid[0]==struck[0].event and struck[0].held and struck[0].notes.has("ward")
		and hits.is_empty() and not struck[0].notes.has("pressure") and not struck[0].notes.has("paid_off"),"a real facing Ward stops this ordered child")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)
