extends "res://tests/glass_rule_kit.gd"


func travel_bot(pair: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			foe.facing = atan2(-axis.x,-axis.z)
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			t.eq(offer.call(), "bolt", "do not offer short cones at distance")
			foe.vel = axis * 4.1
			t.eq(offer.call(),"","a travelling body is easy to sidestep in an open lane")
			foe.vel = Vector3.ZERO
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair == "size+animation" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
	await Kit.close(self,m)


# All interventions occur after a real hand, stock pickup and release.
# Change only the physical carrier or team. Never call the hit handler.
func _bench_stock(yard: Courtyard, wizard_body: Fighter, aim: Vector3) -> void:
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	var at := wizard_body.torso.global_position
	if Shelf.nearest(yard,at,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var foot := foot_of(wizard_body) + at.direction_to(aim).cross(UP).normalized()*1.87
		Breakable.make(yard,"env_bench","wood",foot,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	t.check(not Shelf.nearest(yard,wizard_body.torso.global_position,false).is_empty(),"real reachable bench")


func _bench_checks(id: String, order: String) -> void:
	for mode: String in ["original","weak","spent","caster","serial","ally"]:
		await _bench_shot(id,order,mode)
	await _bench_allied_summon(id)


func _bench_shot(id: String, order: String, mode: String) -> void:
	var label := id+" "+mode
	var m := await lab_match(BOOK[id],{"foe":"still"})
	await lane(m,7.21,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	await _bench_stock(m.court,me,f.torso.global_position)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if not windy_paid(c,id,"bolt") or not t.check(c.source==me and not c.ev.auto_fired and c.told.has("lifted"),label+" manual paid lift"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var bench_id := c.get_instance_id()
	var issued := await until(HZ,func():
		var live := instance_from_id(bench_id) as Node
		return is_instance_valid(live) and live.thrown.size()==1 and live.thrown[0].age>=0.12)
	if not t.check(issued and notes.get("charges",0)==1,label+" one launch beyond the caster grace window"):
		await Kit.close(self,m)
		return
	var piece: SolidPieces.Piece = c.thrown[0]
	var serial := int(c.cast_id)
	if not t.check(piece.in_flight() and piece.caster==me and piece.cast==serial and piece.contacts==0
			and piece.get_meta(&"unique_pair")==c and piece.mass_kg>0.0,label+" original carrier still travelling"):
		await Kit.close(self,m)
		return
	var marching := id=="marching_prop"
	var stool: Dictionary = piece.get_meta(&"ord_stool",{})
	var initial_k := float(stool.get("k",0.0))
	var stock := float(c.prop.k)
	var budget := float(c.budget)
	var strike := budget*(float(c.cfg.body_k)+float(c.cfg.launch_k))
	var native := budget*float(c.cfg.launch_k)*stock
	var touched: Dictionary = c.struck
	var bodies := []
	var shoves := []
	var events := []
	var contact := {}
	c.body_affected.connect(func(who: Fighter): bodies.append(who.get_instance_id()))
	Knockback.current.pushed.connect(func(who: Fighter,info: Dictionary) -> void:
		if who==f and info.get("school","") in ["size","animation"]:
			shoves.append(info.v))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece,hit: Dictionary) -> void:
		if p!=piece or not hit.get("first",false):
			return
		contact["who"] = hit.get("fighter")
		contact["part"] = hit.get("part")
		contact["caster"] = p.caster
		contact["serial"] = p.cast
		contact["momentum"] = p.mass_kg*float(hit.speed)
		contact["native"] = float(stool.get("J",native))
		for row: Dictionary in m.court.hits._q:
			if row.f==f and row.part==contact.part and row.cast==serial and row.ev.caster_id==me.slot and row.ev.get_meta(&"pair","")==order:
				contact["wound"] = row.ev
				contact["J"] = row.J)
	m.court.hits.landed.connect(func(h: HitEvent,who: Fighter,part: VoxelPart,result: Dictionary) -> void:
		if who==f and (h.school in ["size","animation"] or h.get_meta(&"pair","")==order):
			events.append([h,part,not result.is_empty() and not result.get("blocked",false)]))
	match mode:
		"caster": piece.caster = f
		"serial": piece.cast += 31013
		"weak": piece.mass_kg *= 0.06
		"spent": piece.mass_kg *= 0.005
		"ally":
			f.set_meta(&"duel_side",0)
			f.set_meta(&"duel_players",4)
			t.check(SpellHits.teammate(me.slot,f),label+" genuine allied classification")
	var arrived := await until(2*HZ,func():return not contact.is_empty())
	if not t.check(arrived and contact.who==f and is_instance_valid(contact.part) and contact.part.fighter==f
			and contact.caster==(f if mode=="caster" else me) and int(contact.serial)==serial+(31013 if mode=="serial" else 0),
			label+" the same physical shot reached the intended limb with the expected owner"):
		await Kit.close(self,m)
		return
	await Kit.steps(self,5)
	var remaining := float(contact.momentum)/maxf(0.01,float(contact.native))
	if mode=="spent":
		t.check(remaining>0.0 and remaining<=0.02,label+" still moving below the spent threshold")
	if marching and mode in ["caster","serial"]:
		t.check(is_equal_approx(initial_k,float(stool.k)),label+" no rescaling a transferred stool")
	if mode in ["original","weak"]:
		t.check(events.size()==1 and events[0][0]==contact.get("wound") and events[0][1]==contact.part and events[0][2]
				and bodies==[f.get_instance_id()] and shoves.size()==1 and shoves[0].length()>0.0,label+" one matching wound and physical recoil")
		if mode=="weak":
			# Both spells have a reach multiplier. Neither may round the
			# depleted force up to the former 0.22 lower bound.
			var peak := 1.18 if marching else Tuning.f("size.payload_step_up")
			var upper := strike*stock*remaining*maxf(peak,1.0)
			t.check(remaining>0.02 and remaining<0.1 and float(contact.get("J",0.0))>0.05
					and float(contact.J)<=upper+0.001 and upper<strike*0.22,label+" wound bounded by the remaining force")
			t.check(not notes.has("pinned") and not notes.has("barricade") and not notes.has("grown"),
					label+" a weak blow cannot buy a full frame or grip")
		elif marching:
			t.check(notes.has("arrival_pace") and float(notes.get("arrival_scale",0.0))>initial_k
					and not f.has_meta(&"measure_owner"),label+" original stool gains size on the way")
		else:
			t.check(notes.get("pinned",0)==f.get_instance_id() and is_instance_valid(c) and not c.holds.is_empty()
					and c.holds.front().f==f,label+" the intact carrier still pins this wizard")
	else:
		t.check(events.is_empty() and bodies.is_empty() and shoves.is_empty() and not contact.has("wound")
				and not touched.has(f.get_instance_id()) and not notes.has("paid_off") and not notes.has("pressure")
				and not notes.has("arrival_scale") and not notes.has("pinned") and not notes.has("grown")
				and not notes.has("barricade") and not f.has_meta(&"measure_owner"),label+" no inherited hit, push, pin, growth or cover")
	await Kit.close(self,m)


func _bench_allied_summon(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	await _bench_stock(d.yard,me,a.pos())
	var c := await cast_at(d,a,BOOK[id])
	if not windy_paid(c,id,"bolt") or not t.check(not c.ev.auto_fired and c.told.has("lifted"),id+" paid creature lane"):
		await shut(d)
		return
	me.set_meta(&"duel_side",0)
	me.set_meta(&"duel_players",4)
	var teammate := 1 if me.slot==0 else 0
	a.memory["summoner"] = teammate
	t.check(SpellHits.teammate(teammate,me) and teammate!=me.slot,id+" summoned by a different friendly wizard")
	var cells: int = a.visual.cell_count()
	var notes: Dictionary = c.told
	var struck: Dictionary = c.struck
	var bodies := []
	var contact := {}
	var serial := int(c.cast_id)
	c.body_affected.connect(func(who: Fighter): bodies.append(who.get_instance_id()))
	d.yard.solid.contacted.connect(func(p: SolidPieces.Piece,hit: Dictionary) -> void:
		if p.cast==serial and p.caster==me and hit.get("first",false) and hit.get("fighter")==a:
			contact["limb"] = hit.part)
	var met := await until(2*HZ,func():return contact.has("limb"))
	await Kit.steps(self,HZ/4)
	t.check(met and is_instance_valid(contact.limb) and contact.limb.fighter==a and a.visual.cell_count()==cells
			and bodies.is_empty() and not struck.has(a.get_instance_id()) and not notes.has("pinned")
			and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("arrival_scale"),
			id+" real allied creature collision leaves its cells and control intact")
	await shut(d)
