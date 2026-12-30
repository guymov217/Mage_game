extends "res://tests/conductor_kit.gd"
const ID := "spark_skip"
const ORDER := "animation+lightning"


func test_real_iron_can_link_to_a_wet_enemy_but_never_a_wet_ally() -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var me := m.wizard(0).f
	var first := m.wizard(2).f
	var other := m.wizard(3).f
	var ally := m.wizard(1).f
	ally.teleport(foot_of(first)+Vector3.BACK*1.37,true)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26,0.31,0.28)
	var b := Breakable.make(m.court,"ac_low_wall","iron",me.torso.global_position+Vector3.BACK*0.66,0.0,shape,Vector3.ZERO,[],{},false,0.31)
	b.has_chunk_model = false
	var serial := b.get_instance_id()
	await Kit.steps(self,4)
	var one := gravity_hits(m,first,ORDER)
	var two := gravity_hits(m,other,ORDER)
	var safe := gravity_hits(m,ally,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",first.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.prop.kind=="iron" and c.prop.id==serial,"real iron was the nearest stock")
		Matter.current.wet_part(ally.torso,0.96)
		Matter.current.wet_part(other.torso,0.96)
		if t.check(await until(HZ*2,func():return not two.is_empty()),"a wet rival carries current"):
			t.check(one.size()==1 and two.size()==1 and safe.is_empty(),"one primary and one hostile link only")
			t.check(notes.has("conducted") and two.front().h.get_meta(&"current_link",false) and two.front().h.momentum()<one.front().h.momentum(),"a reduced link on a real surface")
	await Kit.close(self,m)
