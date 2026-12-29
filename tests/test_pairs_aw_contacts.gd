extends "res://tests/thread_kit.gd"
## The ordinary and rejected cohorts use the same room, pen, range
## and witness. Only the queue's acceptance of the wound can change.
const AWQueue := preload("res://tests/test_pairs_at_provenance.gd")
const AWMark := preload("res://scripts/duel/pairs/payoff.gd")


func test_smoke_lid_refused_wound() -> void:
	await _queue_trial("smoke_lid",true)


func test_smoke_lid_accepted_wound() -> void:
	await _queue_trial("smoke_lid",false)


func test_whisper_back_refused_wound() -> void:
	await _queue_trial("whisper_back",true)


func test_whisper_back_accepted_wound() -> void:
	await _queue_trial("whisper_back",false)


func test_cloud_spark_refused_wound() -> void:
	await _queue_trial("cloud_spark",true)


func test_cloud_spark_accepted_wound() -> void:
	await _queue_trial("cloud_spark",false)


func test_ion_thread_refused_wound() -> void:
	await _queue_trial("ion_thread",true)


func test_ion_thread_accepted_wound() -> void:
	await _queue_trial("ion_thread",false)


func test_iron_soot_refused_wound() -> void:
	await _queue_trial("iron_soot",true)


func test_iron_soot_accepted_wound() -> void:
	await _queue_trial("iron_soot",false)


func test_iron_mark_refused_wound() -> void:
	await _queue_trial("iron_mark",true)


func test_iron_mark_accepted_wound() -> void:
	await _queue_trial("iron_mark",false)


func test_ion_thread_refused_school_wire() -> void:
	await _queue_trial("ion_thread",true,true)


func test_ion_thread_accepted_school_wire() -> void:
	await _queue_trial("ion_thread",false,true)


func test_cloud_spark_refused_school_wire() -> void:
	await _queue_trial("cloud_spark",true,true)


func test_cloud_spark_accepted_school_wire() -> void:
	await _queue_trial("cloud_spark",false,true)


func _queue_trial(id: String, refuse: bool, school_wire := false) -> void:
	var m: DuelMatch
	if school_wire:
		# School exercises depend on PartyMagic, the exact pair book
		# and the Lab observer. A regular wide duel has none of these.
		m = await lab_match(BOOK[id], {"foe":"still"})
	else:
		m = await duel({"foe":"still"})
	await lane(m,5.72,5.0)
	var target := m.wizard(1).f
	var me := m.wizard(0).f
	var target_id := target.get_instance_id()
	var mass := Knockback.body_mass(target)
	var probe := AWQueue.ATRefusal.new()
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
		var stain := child as AWMark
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
			trace["early"]=f.slow_timer>0.0
			trace["premature"]=f.has_meta(&"measure_owner") or not marks.is_empty())
	var witness := _watch_sweep(home,m.casters[0],target,id,"bolt")
	var c := await cast_pair(m,BOOK[id],"bolt",target.torso.global_position)
	if not windy_paid(c,id,"bolt") or not _paid_sweep(witness,m.casters[0],c,id):
		target.untouchable=false
		await Kit.close(self,m)
		return
	var serial: int = c.cast_id
	var notes: Dictionary = c.told
	var wire: Node
	if school_wire:
		wire = c.get("spool" if id=="ion_thread" else "wire")
		var party := m.court.get_node_or_null("PartyMagic") as Node
		t.check(is_instance_valid(party) and is_instance_valid(party.lab) and is_instance_valid(wire)
			and party.lab.wire == wire and wire.last.is_empty(),id+" actual paid school wire with no early jolt")
	var arrived := await until(3*HZ,func():return not trace.is_empty())
	target.untouchable=false
	if t.check(arrived and probe.serial==serial and probe.blocked==refuse and probe.landed==1
			and witness.struck.has(target_id) and not trace.premature,id+" actual queue trial before a push or lease"):
		if refuse:
			await Kit.steps(self,HZ)
			t.check(not witness.affected and marks.is_empty() and is_equal_approx(Knockback.body_mass(target),mass)
				and not target.has_meta(&"pair_blind"),id+" refusal leaves no mark, push or lodged mass")
			for flag: String in ["pressure","paid_off","limp","hop","whisper","link","magnetised","shroud","soot_blind","weight","tripped"]:
				t.check(not notes.has(flag),id+" refusal cannot grant "+flag)
			if school_wire and is_instance_valid(wire):
				t.check(not trace.early and wire.last.is_empty() and wire.line.is_empty(),id+" refusal cannot power a wire")
		else:
			await until(HZ,func():return witness.affected and notes.has("paid_off"))
			t.check(witness.affected and witness.landed and notes.get("pressure")==target_id and notes.has("paid_off"),
				id+" accepted contact earns one material response")
			if school_wire and is_instance_valid(wire):
				var effect := "direct" if id=="ion_thread" else "limp"
				t.check(not trace.early and wire.last.get("via")==effect and wire.last.at.distance_to(trace.point)<0.001,
					id+" the accepted school wire acts at the point struck")
			if not school_wire or id!="ion_thread":
				t.check(marks.size()==1 and marks[0].part==trace.part and marks[0].point.is_finite()
					and marks[0].point.distance_to(trace.point)<0.001,id+" mark belongs to the actual receiver and point")
			else:
				t.check(marks.is_empty(),id+" the school arc never adds a second discharge")
		t.eq(probe.landed,1,id+" one receipt for one physical cast")
	await Kit.close(self,m)
