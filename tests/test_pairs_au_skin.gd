extends "res://tests/aperture_kit.gd"
## Standalone AU rehearsal. One matching queue wound owns every observed
## effect. Compare the material's live local point, not a guessed body centre.
const QueueAudit := preload("res://tests/test_pairs_at_provenance.gd")
const SkinMark := preload("res://scripts/duel/pairs/payoff.gd")


func test_copy_accepted() -> void:
	await _surface_trial("looming",0,7.61,false)


func test_copy_denied() -> void:
	await _surface_trial("looming",0,7.61,true)


func test_rolled_shrink_accepted() -> void:
	await _surface_trial("wild_draft",152,7.61,false)


func test_rolled_shrink_denied() -> void:
	await _surface_trial("wild_draft",152,7.61,true)


func test_far_water_accepted() -> void:
	await _surface_trial("prismatic_wager",4,8.58,false)


func test_far_water_denied() -> void:
	await _surface_trial("prismatic_wager",4,8.58,true)


func test_near_metal_accepted() -> void:
	await _surface_trial("prismatic_wager",4,3.87,false)


func test_near_metal_denied() -> void:
	await _surface_trial("prismatic_wager",4,3.87,true)


func test_asymmetric_load_accepted() -> void:
	await _surface_trial("lopsided",0,7.61,false)


func test_asymmetric_load_denied() -> void:
	await _surface_trial("lopsided",0,7.61,true)


func test_reveal_accepted() -> void:
	await _surface_trial("penlight",0,7.61,false)


func test_reveal_denied() -> void:
	await _surface_trial("penlight",0,7.61,true)


func test_rubber_accepted() -> void:
	await _surface_trial("rubber_carom",0,7.61,false)


func test_rubber_denied() -> void:
	await _surface_trial("rubber_carom",0,7.61,true)


func _surface_trial(id: String, room_seed: int, metres: float, denied: bool) -> void:
	var m := await duel({"foe":"still","seed":room_seed})
	await lane(m,metres,5.0)
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	var who := foe.get_instance_id()
	var caster_id := me.get_instance_id()
	var caster_slot := me.slot
	var home := pairs_of(m)
	var trial := QueueAudit.ATRefusal.new()
	trial.hits = m.court.hits
	trial.target = foe
	trial.caster_slot = caster_slot
	trial.refuse = denied
	var key := GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	trial.order = key
	trial.process_physics_priority = trial.hits.process_physics_priority-1
	m.court.add_child(trial)
	var marks := []
	var trace := {}
	var caster_marks := []
	home.child_entered_tree.connect(func(child: Node):
		var mark := child as SkinMark
		if mark==null or not is_instance_valid(mark.f):
			return
		if mark.f.get_instance_id()==caster_id:
			caster_marks.append(mark.get_instance_id())
		if mark.f.get_instance_id()==who:
			marks.append({"part":mark.origin_part.get_instance_id() if is_instance_valid(mark.origin_part) else 0,
				"local":mark.origin_local}))
	trial.hits.landed.connect(trial.read)
	trial.hits.landed.connect(func(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary):
		if h.caster_id!=caster_slot or f.get_instance_id()!=who or h.get_meta(&"pair","")!=key:
			return
		trace["count"]=int(trace.get("count",0))+1
		trace["part"]=p.get_instance_id()
		trace["local"]=p.to_local(result.get("contact_point",h.point))
		trace["early"]=not marks.is_empty())
	var witness := _watch_sweep(home,m.casters[0],foe,id,"bolt")
	var before := me.torso.mass
	var cast := await cast_pair(m,BOOK[id],"bolt",foe.torso.global_position)
	if not windy_paid(cast,id,"bolt") or not _paid_sweep(witness,m.casters[0],cast,id):
		foe.untouchable=false
		await Kit.close(self,m)
		return
	var notes: Dictionary = cast.told
	var serial: int = cast.cast_id
	var arrived := await until(3*HZ,func():return trial.landed>0)
	foe.untouchable=false
	if not t.check(arrived and trial.serial==serial and trial.blocked==denied and trace.get("count",0)==1
			and not trace.get("early",true) and witness.struck.has(who),id+" exact paid queue event before any mark"):
		await Kit.close(self,m)
		return
	if id=="wild_draft":
		t.check(notes.get("rolled")=="sound+size",id+" established shrink ticket")
	if id=="prismatic_wager":
		t.check(notes.has("settled_m") and notes.get("far")== (metres>5.0) and
			notes.get("rolled")==("size+water" if metres>5.0 else "size+metal"),id+" same ticket resolved by contact distance")
	if denied:
		await Kit.steps(self,HZ)
		t.check(not witness.affected and marks.is_empty(),id+" denied wound pays nothing")
		for tag: String in ["paid_off","pressure","giant","measured","soaked","drive","lit_half","contact","rubber_on"]:
			t.check(not notes.has(tag),id+" no rejected "+tag)
	else:
		await until(HZ,func():return witness.affected and not marks.is_empty())
		t.check(witness.landed and witness.affected and notes.get("pressure")==who and notes.get("paid_off")==foe,
			id+" actual rival owns the effect")
		t.check(marks.size()==1 and marks[0].part==trace.part and marks[0].local.distance_to(trace.local)<0.001,
			id+" physical mark remains on the delivered limb and its local contact")
		if id=="rubber_carom":
			t.check(await until(HZ,func():return notes.has("rubber_on")),id+" rubber applied")
			t.check(is_instance_valid(notes.get("rubber_on")) and notes.rubber_on.get_instance_id()==trace.part,
				id+" pad belongs to the actual struck limb")
		if id=="prismatic_wager" and metres>5.0:
			t.check(is_instance_valid(notes.get("soaked")) and notes.soaked.get_instance_id()==trace.part,
				id+" water affects the actual receiver")
	t.check(trial.landed==1 and trace.count==1 and caster_marks.is_empty() and is_equal_approx(before,me.torso.mass),
		id+" one wound, no reflected mass or mark on the payer")
	await Kit.close(self,m)
