extends "res://tests/travel_kit.gd"
## The ordinary and rejected cohorts use the same room, pen, range
## and witness. Only the queue's acceptance of the wound can change.
const AVQueue := preload("res://tests/test_pairs_at_provenance.gd")
const AVMark := preload("res://scripts/duel/pairs/payoff.gd")


func test_hare_snare_refused_wound() -> void:
	await _queue_trial("hare_snare",true)


func test_hare_snare_accepted_wound() -> void:
	await _queue_trial("hare_snare",false)


func test_giant_prop_refused_wound() -> void:
	await _queue_trial("giant_prop",true)


func test_giant_prop_accepted_wound() -> void:
	await _queue_trial("giant_prop",false)


func test_marching_prop_refused_wound() -> void:
	await _queue_trial("marching_prop",true)


func test_marching_prop_accepted_wound() -> void:
	await _queue_trial("marching_prop",false)


func _queue_trial(id: String, refuse: bool) -> void:
	var m := await lab_match(BOOK[id],{"foe":"still"})
	var prop := id!="hare_snare"
	await lane(m,7.21 if prop else 5.72,5.0)
	var target := m.wizard(1).f
	var me := m.wizard(0).f
	if prop:
		await _bench_stock(m.court,me,target.torso.global_position)
	var target_id := target.get_instance_id()
	var mass := Knockback.body_mass(target)
	var probe := AVQueue.ATRefusal.new()
	probe.hits = m.court.hits
	probe.target = target
	probe.caster_slot = me.slot
	probe.order = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	probe.refuse = refuse
	probe.process_physics_priority = probe.hits.process_physics_priority-1
	m.court.add_child(probe)
	var trace := {}
	var marks := []
	var home := pairs_of(m)
	home.child_entered_tree.connect(func(child: Node):
		var stain := child as AVMark
		if stain!=null and is_instance_valid(stain.f) and stain.f.get_instance_id()==target_id:
			marks.append({"part":stain.origin_part.get_instance_id() if is_instance_valid(stain.origin_part) else 0,
				"point":stain.impact_at()}))
	probe.hits.landed.connect(probe.read)
	var slot := me.slot
	var key: String = probe.order
	probe.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary):
		if f.get_instance_id()==target_id and h.caster_id==slot and h.get_meta(&"pair","")==key:
			trace["part"]=p.get_instance_id()
			trace["point"]=result.get("contact_point",h.point)
			trace["crush"]=float(h.get_meta(&"crush",-1.0))
			trace["premature"]=f.has_meta(&"measure_owner") or not marks.is_empty())
	var witness := _watch_sweep(home,m.casters[0],target,id,"bolt")
	var c := await cast_pair(m,BOOK[id],"bolt",target.torso.global_position)
	if not windy_paid(c,id,"bolt") or not _paid_sweep(witness,m.casters[0],c,id):
		target.untouchable=false
		await Kit.close(self,m)
		return
	var serial: int = c.cast_id
	var notes: Dictionary = c.told
	var depth := 0.0 if prop else float(c.cfg.pit_m)*1.19
	if prop:
		t.check(notes.has("lifted"),id+" borrowed real matter")
	var arrived := await until(3*HZ,func():return not trace.is_empty())
	target.untouchable=false
	if t.check(arrived and probe.serial==serial and probe.blocked==refuse and probe.landed==1
			and witness.struck.has(target_id) and not trace.premature,id+" actual queue trial before a push or lease"):
		if not prop:
			t.check(is_equal_approx(trace.crush,depth),"the heavy wound carried its depth into the queue")
		if refuse:
			await Kit.steps(self,HZ)
			t.check(not witness.affected and marks.is_empty() and is_equal_approx(Knockback.body_mass(target),mass)
				and not target.has_meta(&"measure_owner"),id+" refusal leaves no mark, push or delayed lease")
			for flag: String in ["pressure","paid_off","measured","snapped","snared","arrival_scale","arrival_pace","grown","pebble","pinned"]:
				t.check(not notes.has(flag),id+" refusal cannot grant "+flag)
		else:
			t.check(witness.affected and witness.landed and notes.get("pressure")==target_id and notes.has("paid_off"),
				id+" accepted contact earns one material response")
			t.check(marks.size()==1 and marks[0].part==trace.part and marks[0].point.is_finite()
				and marks[0].point.distance_to(trace.point)<0.001,id+" mark belongs to the actual receiver and point")
			if id=="hare_snare":
				t.check(notes.get("measured",0.0)>1.0 and notes.has("snapped"),"the heavy ankle snaps the root after the hit")
			elif id=="giant_prop":
				t.check(notes.has("grown") or notes.has("pebble"),"the real prop changed the struck body")
			else:
				t.check(notes.has("arrival_scale") and notes.get("arrival_pace",0.0)>0.0,"the surviving carrier delivered its measured pace")
		t.eq(probe.landed,1,id+" one receipt for one physical cast")
	await Kit.close(self,m)
