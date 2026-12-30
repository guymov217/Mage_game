extends "res://tests/clutter_kit.gd"
const Brass := preload("res://scripts/duel/pairs/brass_lots.gd")


func windy_paid(c: Node,id: String,form: String) -> bool:
	if is_instance_valid(c) and c.spec!=null and c.spec.has_meta(Brass.TICKET) and c.ticket.get("blood",false):
		return t.check(c.ev.stroke!=null and c.spec.subject==GlyphBank.school_of(BOOK[id][0]) and c.spec.payload==GlyphBank.school_of(BOOK[id][1]) and c.spec.form==form and c.ev.blood_debt>0.0,"one genuine forearm payment")
	return super(c,id,form)


func brass_seed(key: String,id: String,form := "bolt",ally := false,wrong := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var dry := Brass.pool(Pairs.table(),form,first,false,true,ally)
	var full := Brass.pool(Pairs.table(),form,first,true,true,ally)
	for seed_value in range(1,55001):
		var a := Brass.draw(dry,cfg,serial,seed_value,first)
		var b := Brass.draw(full,cfg,serial,seed_value,first)
		if a.id==id and b.id==id and (not wrong or (a.hint!=id and b.hint!=id)):
			return seed_value
	t.check(false,"a deterministic registered roll")
	return -1


func brass_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(Brass.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	Brass.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func brass_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := Brass.pool(Pairs.table(),form,first,true)
		var no_slot := Brass.pool(Pairs.table(),form,first,true,false,false,false)
		t.check(options.size()>=9 and not options.has("chaos") and not options.has("alchemy"),"distinct registered cells")
		t.check(not no_slot.has("beasts") and (not first or not no_slot.has("blood")) and (first or not no_slot.has("animation")),"real stock and payment locks")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Brass.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"registered native ending for "+id)
		t.check(not Brass.pool(Pairs.table(),form,first,false).has("animation"),"no unsupported animation")
	var deck := Brass.pool(Pairs.table(),"bolt",first,true)
	var seen := {}
	var correct := 0
	for i in range(1,2401):
		var card := Brass.draw(deck,cfg,57,i,first)
		if not t.check(card==Brass.draw(deck,cfg,57,i,first),"same seed and order"):
			return
		seen[card.id] = int(seen.get(card.id,0))+1
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==deck.size(),"every available body was drawn")
	if first:
		t.check(correct>1260 and correct<1620,"a useful but fallible colour clue")
	else:
		t.check(correct==0,"sealed trace")


func brass_ward(id: String,key: String) -> void:
	var m := await duel({"seed":brass_seed(key,"water" if key.begins_with("chaos+") else "water")})
	await lane(m,5.8,5.0)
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
