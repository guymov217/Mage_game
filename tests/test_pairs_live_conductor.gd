extends "res://tests/clutter_kit.gd"
const ID := "live_conductor"
const ORDER := "lightning+animation"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await _moving(ID,ORDER)


const Sink := preload("res://scripts/duel/pairs/ground_arc.gd")
const Metal := preload("res://scripts/duel/pairs/live_metal.gd")


func _dish(court: Courtyard,a: Vector3,d: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.18,0.21,0.21)
	var spot := a+d*1.34+d.cross(UP)*0.19
	var b := Breakable.make(court,"ac_low_wall","iron",spot,0.0,box,Vector3.ZERO,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,z)
	for i in 2:
		var a := m.wizard(i).f.torso.global_position
		var d := (m.wizard(1-i).f.torso.global_position-a).slide(UP).normalized()
		_dish(m.court,a,d)
		if i==1 and d.dot(Vector3.LEFT)<0.94:
			_dish(m.court,a,Vector3.LEFT)
	await Kit.steps(self,3)


func room(key: String) -> CreatureDirector:
	var d := await super(key)
	var a := d.wizard.f.torso.global_position
	var axis: Vector3 = (d.active[0].pos()-a).slide(UP).normalized()
	_dish(d.yard,a,axis)
	await Kit.steps(self,3)
	return d


func _collector(mode: String) -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var a := me.torso.global_position
	var axis := a.direction_to(f.torso.global_position)
	var stock := Metal.row(m.court,a,axis)
	if mode=="full":
		for i: int in Tuning.i("duel.max_summons"):
			var busy := Node.new()
			busy.set_meta(&"raised_by",me.get_instance_id())
			m.court.add_child(busy)
	elif mode=="empty":
		for q: Dictionary in stock:
			q.body.away()
		await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var trace: Array = c.walkers
		if mode in ["full","empty"]:
			await Kit.steps(self,HZ)
			t.check(notes.has("full" if mode=="full" else "no_metal") and not notes.has("charged_prop") and hits.is_empty(),"no substitute arc or evicted summon")
			t.eq(_slots(m,0),Tuning.i("duel.max_summons") if mode=="full" else 0,"occupancy unchanged")
		elif t.check(await until(HZ,func():return notes.has("charged_prop")),"a real dish was struck"):
			var body: Node3D = trace.front()
			var tip := body.global_position
			var partner: int = body.get_meta(&"woken_id")
			t.check(partner==stock.front().id and partner==notes.charged_prop and _slots(m,0)==1,"the exact metal was seated")
			var cap: float = c.budget
			if mode=="earth":
				c.felt("earth",tip,0.43,1.0,c.ev.tip)
				await Kit.steps(self,3)
				t.check(notes.has("grounded") and _slots(m,0)==0 and not notes.has("discharge"),"earth ends the stored attack")
			elif mode=="seize":
				c.walkers.front().seize(f)
				t.check(_slots(m,1)==1 and _slots(m,0)==0,"one transferred seat")
				t.check(not c.walkers.front()._enemy(f) and c.walkers.front()._enemy(me),"old pilot can be hit, new pilot cannot")
			elif mode=="cover":
				var slab := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.31,0.12,2.31)
				shape.shape = box
				slab.add_child(shape)
				slab.collision_layer = VoxelPart.LAYER_WORLD
				m.court.add_child(slab)
				slab.global_position = tip+UP*0.71
				await Kit.steps(self,2)
				t.check(not Sink.stop(m.court,tip+UP*1.2,tip+UP*1.27+Vector3.RIGHT).is_finite() and not notes.has("bank"),"sight to the receiver is required")
			else:
				var cut := Sink.stop(m.court,tip+UP*0.83,tip+UP*0.83+Vector3.RIGHT)
				t.check(cut.is_finite() and notes.absorbed==partner,"a real clipped arc ends here")
				var stored: float = notes.bank
				Sink.stop(m.court,tip+UP*0.83,tip+UP*0.83+Vector3.RIGHT)
				t.check(is_equal_approx(stored,float(notes.bank)) and stored<=Tuning.f("combo.lt_anim.store_max"),"one charge for the same instant")
				if t.check(await until(HZ*3,func():return notes.has("discharge")),"the collector spends its store on a real collision"):
					await Kit.steps(self,4)
					var total := 0.0
					for event: Dictionary in hits:
						total += event.h.momentum()
					t.check(float(notes.discharge)>=stored and total<=cap+0.001 and hits.size()>=2,"the arc and contact share their allowance")
	await Kit.close(self,m)


func test_feed_then_discharge_on_the_actual_foe() -> void:
	await _collector("feed")


func test_cover_separates_lightning_from_the_receiver() -> void:
	await _collector("cover")


func test_earth_ends_a_charged_follower() -> void:
	await _collector("earth")


func test_the_old_pilot_loses_the_guard_after_a_seizure() -> void:
	await _collector("seize")


func test_a_full_quota_does_not_evict_a_companion() -> void:
	await _collector("full")


func test_wood_is_not_a_conductor() -> void:
	await _collector("empty")


func test_late_cover_cancels_a_pending_funnel_without_spending_the_projectile() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("charged_prop")),"one live receiver"):
			var tip: Vector3 = c.walkers.front().global_position
			var a := tip+UP*1.24
			var b := a+Vector3.RIGHT
			var cut: Dictionary = c.funnel.grounding(a,b)
			if t.check(not cut.is_empty() and cut.e.body==c.walkers.front(),"the open line offers the actual receiver"):
				var slab := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.31,0.12,2.31)
				shape.shape = box
				slab.add_child(shape)
				slab.collision_layer = VoxelPart.LAYER_WORLD
				slab.position = tip+UP*0.71
				m.court.add_child(slab)
				await Kit.steps(self,2)
				var p := SpellPhysics.bolt({"cast":7974,"school":"lightning","from":a,"to":b,"size":1,"charge":1.0,"caster":f,"draw":false,"speed":14.0,"J":12.0})
				if t.check(p!=null and p.in_flight(),"physical lightning is still live"):
					t.check(not c.funnel.intercept(p,cut) and p.in_flight() and p.pos.is_equal_approx(a) and not notes.has("bank"),"no consumption or credit through the new ceiling")
	await Kit.close(self,m)
