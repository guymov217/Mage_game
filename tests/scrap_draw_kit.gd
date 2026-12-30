extends "res://tests/root_floor_kit.gd"
const Scrap := preload("res://scripts/duel/pairs/iron_lottery.gd")


func scrap_seed(m: DuelMatch,key: String,id: String,form := "bolt",wrong := false) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var home := pairs_of(m)
	var probe := SpellSpec.new()
	probe.subject = key.split("+")[0]
	probe.payload = key.split("+")[1]
	probe.form = form
	var offered := Scrap.deal(home,probe,m.wizard(0).f,m.wizard(1).f.torso.global_position,home.serial+1)
	if not t.check(not offered.is_empty() and id in offered.deck,"room supports "+id):
		return
	for v in range(1,55001):
		var card := Scrap.draw(offered.deck,cfg,home.serial+1,v,first)
		if card.id==id and (not wrong or card.hint!=id):
			m.opts["seed"] = v
			return
	t.check(false,"no real seed could select the intended native order")


func moving_scrap(id: String,key: String,native: String) -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	scrap_seed(m,key,native)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,key)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func scrap_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	for form: String in Pairs.table()[key].forms:
		var options := Scrap.pool(Pairs.table(),form,first,true,true)
		var bare := Scrap.pool(Pairs.table(),form,first,false,false)
		t.check("animation" in options and "animation" not in bare and "beasts" not in bare,"conditional cards removed before pricing")
		t.check(options.size()==(8 if first else 9),"each supported direction exactly once")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Scrap.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"native form "+id)
	var seen := {}
	var correct := 0
	var options := Scrap.pool(Pairs.table(),"bolt",first,true,true)
	for i in range(1,2401):
		var card := Scrap.draw(options,cfg,57,i,first)
		if not t.check(card==Scrap.draw(options,cfg,57,i,first),"repeatable hand"):
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
		elif not first and not card.hint.is_empty():
			t.check(false,"a lodged-only roll leaked a flying tell")
			return
	t.check(seen.size()==options.size() and ((first and correct>1260 and correct<1620) or (not first and correct==0)),"all active rows and the proper reveal")


func scrap_paid(c: Node,key: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	t.check(c.spec.has_meta(Scrap.TICKET) and c.ticket.origin==key,"one recorded receipt")
	t.check(is_equal_approx(float(c.ticket.price.total),float(parts.base)*float(parts.tier)),"native base and tier")
	var mana: float = c.spec.mana_cost
	Scrap.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(is_equal_approx(mana,c.spec.mana_cost),"repeat preview leaves the price alone")
	t.eq(c.plays.size(),1,"one physical child")
	if is_instance_valid(c.actor):
		t.check(c.actor.source==c.source and c.actor.cast_id==c.cast_id and c.actor.trial_id==c.trial_id and c.actor.spec==c.actor.ev.spec,"native event on this hand")
		t.check(c.actor.get_meta(&"rolled_receipt")==key and c.actor.spec.subject!="chaos" and c.actor.spec.payload!="chaos","native non-recursive outcome")
		t.check(c.actor.budget<=c.budget+0.001 and c.actor.spec.power<=2.25,"within its cap")
	t.check(c.budget<=float(c.home.room.limits().max_J)+0.001,"within the room limit")
