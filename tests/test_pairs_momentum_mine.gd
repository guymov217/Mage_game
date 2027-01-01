extends "res://tests/root_floor_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "momentum_mine"
const ORDER := "levitation+arcane"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _mine_trial(case_: String) -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	if case_=="friend":
		for actor: Fighter in [f,m.wizard(0).f]:
			actor.set_meta(&"duel_side",0)
			actor.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(not c.gates.is_empty() and c not in m.court.solid.blade_walls,"one physical mine ignores passing missiles"):
			var gate: Dictionary = c.gates[0]
			if case_ in ["space","gravity"]:
				c.felt(case_,gate.at,0.54,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and notes.has("swallowed" if case_=="space" else "dropped"),"the mine cannot hit after the right counter")
			elif case_=="still":
				t.check(await until(2*HZ,func():return not hits.is_empty()),"the light thump still lands")
				t.check(notes.has("quiet_step") and not notes.has("boosted") and hits.size()==1,"no dash invented at rest")
			elif t.check(await until(2*HZ,func():return gate.at.distance_to(f.torso.global_position)<1.61),"orb approaching the moving lane"):
				for p: VoxelPart in f.parts:
					if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
						p.apply_central_impulse(Vector3.FORWARD*2.63*p.mass)
				if t.check(await until(HZ/2,func():return notes.has("boosted")),"real lateral motion supplies the boost"):
					var v: Vector3 = notes.borrowed
					var dv: Vector3 = notes.impulse
					t.check(v.z< -0.45 and dv.dot(v)>0.0 and absf(dv.z)>absf(dv.x),"momentum follows the strafe instead of the cast")
					t.check(dv.length()<=Tuning.f("combo.true_push.max_mps")+0.01,"the extra speed remains inside the cap")
					await Kit.steps(self,12)
					if case_=="friend":
						t.check(notes.has("assisted") and hits.is_empty() and not notes.has("pressure"),"a teammate gets movement without a wound")
					else:
						t.eq(hits.size(),1,"one paid injury on the moving enemy")
	await Kit.close(self,m)


func test_turn_the_rivals_strafe_into_forward_momentum() -> void:
	await _mine_trial("runner")


func test_a_teammate_can_run_the_lane() -> void:
	await _mine_trial("friend")


func test_stop_before_the_mine_to_reduce_the_hit() -> void:
	await _mine_trial("still")


func test_space_swallows_an_unspent_mine() -> void:
	await _mine_trial("space")


func test_gravity_drops_the_orb() -> void:
	await _mine_trial("gravity")


func test_the_coat_boosts_one_paid_dash_without_extending_protection() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.33,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",me.torso.global_position,0.16)
	var d := DuelDodge.of_fighter(me)
	if windy_paid(c,ID,"imbue") and t.check(is_instance_valid(d),"the owner has a real dodge"):
		var notes: Dictionary = c.told
		var stock := d.charges
		# Dodge along the open lane. The old lateral dash points at a column.
		if t.check(d.dodge(Vector3.RIGHT),"a paid movement input"):
			var safe := d.pass_until
			t.check(await until(HZ,func():return float(notes.get("coast",0.0))>0.0 and not DuelDodge.passing(me)),"a short physical coast after the original dash")
			t.check(d.charges==stock-1 and d.pass_until==safe and not DuelDodge.passing(me),"no second charge or invulnerability")
			t.check(not notes.has("returned"),"the same payment cannot also answer a hit")
	await Kit.close(self,m)


func test_a_protected_partner_does_not_spend_the_mine_without_moving() -> void:
	var m := await duel()
	await lane(m,5.72,5.0)
	var f := m.wizard(1).f
	for actor: Fighter in [f,m.wizard(0).f]:
		actor.set_meta(&"duel_side",0)
		actor.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"one real mine"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		var k := Knockback.current
		if t.check(is_instance_valid(k) and await until(2*HZ,func():return q.at.distance_to(f.torso.global_position)<2.15),"incoming gate and active movement service"):
			var old: Variant = k.guard.get(id)
			k.guard[id] = k.clock+1.0
			# Sustain a real walking approach through the protected contact.
			var ci: CasterInput = m.inputs[1]
			ci.move_axis = Vector2(0.0,1.0)
			if t.check(await until(HZ/3,func():return q.at.distance_to(f.torso.global_position)<0.86),"protected partner in the lane"):
				t.check(Knockback.guarded(f) and Knockback.com_velocity(f).slide(Vector3.UP).length()>float(c.cfg.walk_mps),"a moving ally is still protected")
				t.check(not c.helped.has(id) and not notes.has("assisted") and not notes.has("boosted") and q in c.gates,"declined movement leaves the mine intact")
			if old==null:
				k.guard.erase(id)
			else:
				k.guard[id] = old
			t.check(await until(HZ/3,func():return notes.has("boosted")),"the same mine can still help after protection ends")
			ci.move_axis = Vector2.ZERO
			t.check(notes.get("assisted",-1)==id and hits.is_empty() and c.gates.all(func(g):return g.mode=="spent"),"one real boost and no false wound")
	await Kit.close(self,m)


## A man already thrown goes through the ring and leaves it twice as fast: that is what the bookcase behind it is for.
func test_a_thrown_man_and_a_thrown_chair_leave_the_ring_twice_as_fast() -> void:
	var m := await duel()
	await lane(m,7.4,5.0)
	var f := m.wizard(1).f
	var mid := foot_of(f)+Vector3(-1.9,1.05,0)
	var c := await cast_pair(m,BOOK[ID],"beam",mid)
	await Kit.steps(self,24)
	m.court.caster.unpress(m.court.caster.wand_hand())
	if windy_paid(c,ID,"beam") and t.check(await until(HZ*2,func():return not c.gates.is_empty() and c.gates[0].mode=="park"),"a ring laid where the ray ended"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.gates[0]
		f.teleport(Vector3(f.torso.global_position.x,0.0,f.torso.global_position.z-3.4),true)     # (out of the chair's way)
		await Kit.steps(self,2)
		var chair := Stuff.thing(m,(q.at as Vector3)+(q.n as Vector3)*1.6)
		chair.global_position = (q.at as Vector3)+(q.n as Vector3)*1.6-UP*0.45
		var load: RefCounted = c.Room.take(c,chair)
		load.fly(-(q.n as Vector3)*3.5+UP*1.6,Vector3.ZERO)
		var best := 0.0
		for i in HZ:
			await get_tree().physics_frame
			if load.done:
				break
			load.step(1.0/HZ)
			best = maxf(best,load.vel.length())
		t.check(notes.has("thing") and best>6.0,"the chair is whipped through (%.1f m/s, %s)" % [best,notes.keys()])
		t.check(q in c.gates and int(q.left)==int(c.cfg.things_n)-1,"one thing spent of three, its splinters nothing (%s left)" % q.left)
		f.teleport((q.at as Vector3)*Vector3(1,0,1)+(q.n as Vector3)*1.5,true)
		await Kit.steps(self,4)
		c.Push.launch(c,f,-(q.n as Vector3)*4.0+UP*1.2)
		var speed := 0.0
		for i in HZ:
			await get_tree().physics_frame
			speed = maxf(speed,Knockback.com_velocity(f).length())
			if notes.has("boosted"):
				break
		await Kit.steps(self,2)
		speed = maxf(speed,Knockback.com_velocity(f).length())
		t.check(notes.has("boosted") and speed>6.3,"and so is the man (%.1f m/s, %s %s)" % [speed,f.state,notes.keys()])
	await Kit.close(self,m)
