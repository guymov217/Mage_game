extends "res://tests/root_floor_kit.gd"
const SkyLots := preload("res://scripts/duel/pairs/drop_lots.gd")


func windy_paid(c: Node,id: String,form: String) -> bool:
	if is_instance_valid(c) and c.spec!=null and c.spec.has_meta(SkyLots.TICKET) and c.ticket.get("blood",false):
		return t.check(c.ev.stroke!=null and c.spec.subject==GlyphBank.school_of(BOOK[id][0]) and c.spec.payload==GlyphBank.school_of(BOOK[id][1]) and c.spec.form==form and c.ev.blood_debt>0.0,"one genuine forearm payment")
	return super(c,id,form)


func drop_seed(key: String,id: String,form := "bolt",wrong := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	var dry := SkyLots.pool(Pairs.table(),form,first,false,true,true)
	var full := SkyLots.pool(Pairs.table(),form,first,true,true,true)
	for seed_value in range(1,55001):
		var a := SkyLots.draw(dry,cfg,serial,seed_value,first)
		var b := SkyLots.draw(full,cfg,serial,seed_value,first)
		if a.id==id and b.id==id and (not wrong or (a.hint!=id and b.hint!=id)):
			return seed_value
	t.check(false,"a deterministic gravity roll")
	return -1


func drop_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(SkyLots.TICKET) and c.ticket.origin==key,"one recorded quote")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"paid base and tier")
	var mana: float = c.spec.mana_cost
	var wound: float = c.spec.blood_debt
	SkyLots.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost) and is_equal_approx(wound,c.spec.blood_debt),"another preview cannot buy a second draw")
	var spent := 0.0
	for child: Node in c.plays:
		spent += float(child.budget)
		t.check(child.source==c.source and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.spec==child.ev.spec,"one physical hand and trial")
		t.check(child.get_meta(&"rolled_receipt")==key and child.spec.subject!="chaos" and child.spec.payload!="chaos","native non-recursive result")
		t.check(is_equal_approx(float(child.spec.power),minf(c.spec.power*c.boost,2.25)/c.plays.size()),"one amplification across all lines")
	t.check(spent<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one budget under the room cap")


func drop_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var options := SkyLots.pool(Pairs.table(),form,first,true)
		var poor := SkyLots.pool(Pairs.table(),form,first,false,false,false)
		t.check(options.size()>3 and not options.has("chaos"),"real nonrecursive choices")
		t.check(not poor.has("animation") and not poor.has("beasts") and not poor.has("blood"),"no unavailable chair, creature or cut")
		for id: String in options:
			var row: Dictionary = Pairs.table()[SkyLots.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"real native ending for "+id)
			if first:
				t.check(id in Tuning.value("combo.chaos.gravity_pool") and "bolt" in row.forms,"legal downward delivery")
		var copy := Pairs.table().duplicate()
		var lost := String(options[0])
		copy.erase(SkyLots.order(lost,first))
		t.check(lost not in SkyLots.pool(copy,form,first,true),"missing route immediately leaves the pool")
	var opts := SkyLots.pool(Pairs.table(),"bolt",first,true)
	var used := {}
	var truthful := 0
	for i in 1800:
		var row := SkyLots.draw(opts,cfg,i,251,first)
		used[row.id] = true
		if row.id==row.hint:
			truthful += 1
		if i<7:
			t.eq(row,SkyLots.draw(opts,cfg,i,251,first),"same quote on replay")
	t.check(used.size()==opts.size(),"each supported option appears")
	t.check((truthful>975 and truthful<1185) if first else truthful==0,"fallible trace for a body and sealed trace for a payload")


func drop_match(id: String,key: String,school: String,case_: String) -> void:
	var first := key.begins_with("chaos+")
	var m := await duel({"seed":drop_seed(key,school)})
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,key)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,id,"bolt"):
		var notes: Dictionary = c.told
		var shown: Array = c.warnings()
		if t.check(shown.size()==1,"one actual marker"):
			var at: Vector3 = shown.front().at
			var art := []
			c.paint(art)
			t.check(art.size()>52 and hits.is_empty() and not notes.has("true_colour"),"read the position before the school")
			t.eq(c.ticket.tickets[0].order,SkyLots.order(school,first),"agreed paid order")
			drop_paid(c,key)
			if case_=="time":
				c.felt("time",at+Vector3.UP*0.14,0.41,1.0,c.ev.tip)
				await Kit.steps(self,HZ*2)
				t.check(notes.has("rewound") and hits.is_empty(),"rewind the actual warning")
			elif case_=="step":
				f.teleport(at+Vector3.FORWARD*3.8,true)
				await Kit.steps(self,HZ*2)
				t.check(hits.is_empty(),"the landing never follows a departing wizard")
			elif case_=="lift":
				c.felt("levitation",at+Vector3.UP,0.42,1.0,c.ev.tip)
				await Kit.steps(self,HZ*2)
				t.check(hits.is_empty() and notes.has("held_up"),"the lifted warning has no replacement")
			else:
				if t.check(await until(HZ,func():return notes.has("true_colour")),"true reveal"):
					t.check(notes.true_colour==school and hits.is_empty() and notes.warning_left>0.02,"a real window to move before impact")
					if t.check(await until(HZ*3,func():return not hits.is_empty()),"the native body reaches the target"):
						drop_paid(c,key)
						t.check(hits[0].h.caster_id==m.wizard(0).f.slot,"the original hand owns the hit")
	await Kit.close(self,m)
