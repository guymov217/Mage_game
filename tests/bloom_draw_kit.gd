extends "res://tests/root_floor_kit.gd"
const Blossom := preload("res://scripts/duel/pairs/bloom_lots.gd")


func windy_paid(c: Node,id: String,form: String) -> bool:
	if is_instance_valid(c) and c.spec!=null and c.spec.has_meta(Blossom.TICKET) and c.ticket.get("blood",false):
		return t.check(c.ev.stroke!=null and c.spec.subject==GlyphBank.school_of(BOOK[id][0]) and c.spec.payload==GlyphBank.school_of(BOOK[id][1]) and c.spec.form==form and c.ev.blood_debt>0.0,"one genuine forearm payment")
	return super(c,id,form)


func bloom_seed(key: String,id: String,form := "bolt",ally := false,wrong := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var dry := Blossom.pool(Pairs.table(),form,first,false,true,ally)
	var full := Blossom.pool(Pairs.table(),form,first,true,true,ally)
	for seed_value in range(1,55001):
		var a := Blossom.draw(dry,cfg,serial,seed_value,first)
		var b := Blossom.draw(full,cfg,serial,seed_value,first)
		if a.id==id and b.id==id and (not wrong or (a.hint!=id and b.hint!=id)):
			return seed_value
	t.check(false,"a deterministic living roll")
	return -1


func bloom_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(Blossom.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	Blossom.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func bloom_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var options := Blossom.pool(Pairs.table(),form,first,true)
		var no_slot := Blossom.pool(Pairs.table(),form,first,true,false,false,false)
		t.check(options.size()==(6 if first else 26) and not options.has("chaos") and not options.has("life"),"only distinct registered orders")
		t.check(not no_slot.has("animation") and not no_slot.has("beasts") and (not first or not no_slot.has("blood")),"no unavailable actors or forearm debt")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Blossom.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"registered native ending for "+id)
		if not first:
			t.check(not Blossom.pool(Pairs.table(),form,false,false).has("animation"),"no unbacked wood")
			var safe := Blossom.pool(Pairs.table(),form,false,true,true,true)
			t.check(not safe.is_empty(),"support still has a choice")
			for forbidden: String in Tuning.value("combo.chaos.life_exclude"):
				t.check(not safe.has(forbidden),"patient cannot receive "+forbidden)
	var deck := Blossom.pool(Pairs.table(),"bolt",first,true)
	var seen := {}
	var correct := 0
	for i in range(1,2401):
		var card := Blossom.draw(deck,cfg,57,i,first)
		if not t.check(card==Blossom.draw(deck,cfg,57,i,first),"same seed and order"):
			return
		seen[card.id] = int(seen.get(card.id,0))+1
		if card.hint==card.id:
			correct += 1
	t.check(seen.size()==deck.size(),"every available body was drawn")
	if first:
		t.check(correct>1260 and correct<1620,"a useful but fallible colour clue")
	else:
		t.check(correct==0 and seen.blood>3*seen.water and seen.necromancy>3*seen.air,"sealed trace and weighted life-death contacts")


func bloom_stop(id: String,key: String) -> void:
	for kind: String in ["fire","time"]:
		var m := await duel({"seed":bloom_seed(key,"water" if key.begins_with("chaos+") else "arcane")})
		await lane(m,8.6,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,key)
		var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,id,"bolt") and t.check(c.thrown.size()==1,"one paid flight"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			pairs_of(m).touch(kind,"bolt",p.pos+Vector3.UP*3.2)
			t.check(p.in_flight(),"a distant answer misses")
			pairs_of(m).touch(kind,"bolt",p.pos)
			await Kit.steps(self,HZ)
			t.check(not p.in_flight() and notes.has("scorched" if kind=="fire" else "rewound") and hits.is_empty(),"an intersected body cannot deliver later")
		await Kit.close(self,m)


func bloom_ward(id: String,key: String) -> void:
	var m := await duel({"seed":bloom_seed(key,"water" if key.begins_with("chaos+") else "arcane")})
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
