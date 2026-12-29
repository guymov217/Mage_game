extends "res://tests/twin_kit.gd"


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,z)
	for i in 2:
		stool(m,foot_of(m.wizard(i).f)+Vector3.BACK*1.36)
	await Kit.steps(self,2)


func room(key: String) -> CreatureDirector:
	var d := await super(key)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.41,0.6,0.49)
	var at: Vector3 = d.active[0].pos()
	var to: Vector3 = (d.player()-at).slide(UP).normalized()
	for gap: float in [1.45,2.95,4.8]:
		var spot := at+to*gap+to.cross(UP)*1.2
		var b := Breakable.make(d.yard,"ac_low_wall","wood",spot,0.0,shape,UP*0.34,[],{},false,0.31)
		b.has_chunk_model = false
	await Kit.steps(self,2)
	return d


func use_edge(id: String,task: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,8.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,"animation+blades")
	var w := fresh_edge(m)
	await Kit.steps(self,HZ/2)
	var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position)
	if windy_paid(c,id,"bolt") and t.check(c.borrowed==w and c.keen,"a real sword outranks the nearer stool"):
		var marks: Dictionary = c.told
		t.check(w.collision_layer==0 and w.freeze and w not in Combat.current.loose_weapons,"the sweep alone owns collision")
		if task=="seize":
			c.felt("necromancy",c.wake.from,0.25,2.0,f.torso.global_position)
		elif task=="blunt":
			c.felt("earth",c.wake.from,0.25,2.0,f.torso.global_position)
			t.check(c.dull and not c._can_end(),"earth removes the finishing edge")
		else:
			t.check(c._can_end() and not c._opened(f,f.head,f.head.global_position),"a whole head never qualifies")
		await Kit.steps(self,HZ*2)
		if task=="seize":
			t.check(hits.is_empty() and marks.has("seized"),"the charge dies before release")
		else:
			t.check(hits.size()==1 and not marks.has("finished"),"one pass across intact flesh")
			if not hits.is_empty():
				t.eq(hits[0].h.kind,"blunt" if task=="blunt" else "cut","counter changes the real blow")
		t.check(is_instance_valid(w) and w in Combat.current.loose_weapons and not w.freeze and not w.has_meta(&"ord_scavenged"),"return the same physical sword")
	await Kit.close(self,m)
