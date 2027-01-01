extends "res://tests/root_floor_kit.gd"


func stool(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.54,0.95,0.52)
	var b := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.49,[],{},false,0.31)
	b.has_chunk_model = false
	return b


## A real longsword on the open floor at his other side, further from him than the stool behind him and not under it: laid
## through the stool it was pressed into the floor, and the stool hid it from the hand that called it.
func fresh_edge(m: DuelMatch) -> Weapon:
	var w := Weapon.new()
	w.setup(Data.preset("longsword").duplicate(true))
	m.court.add_child(w)
	w.global_position = foot_of(m.wizard(0).f)+Vector3.FORWARD*1.62+UP*0.22
	w.global_basis = Basis(Vector3.RIGHT,-PI*0.5)
	Combat.current.loose_weapons.append(w)
	return w


func split_wood(id: String,task: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,8.2,5.0)
	var owner := m.wizard(0).f
	var start := foot_of(owner)
	var foe := m.wizard(1).f
	var at := start.lerp(foot_of(foe),0.48)
	var b := stool(m,at)
	await Kit.steps(self,2)
	var hits := gravity_hits(m,foe,"blades+animation")
	var c := await cast_pair(m,BOOK[id],"bolt",at+UP*0.63)
	if windy_paid(c,id,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.get("woke",0)==2),"two real halves wake"):
			t.check(not is_instance_valid(b) or b.broken,"the original chair is gone")
			var a: Node = c.brood[0]
			var z: Node = c.brood[1]
			t.check(is_equal_approx(a.kg+z.kg,float(marks.split)),"the split conserves the wood")
			t.check(a.collision_layer==Breakable.LAYER_RUBBLE and a.get_child(0) is CollisionShape3D,"the moving half is solid")
			t.eq(preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(c.home,owner),0,"both summon slots occupied")
			if task=="bite":
				t.check(await until(2*HZ,func():return not hits.is_empty()),"an advancing half reaches the shin")
				if not hits.is_empty():
					t.eq(hits[0].h.kind,"blunt","wood cannot sever")
					t.check(not hits[0].h.can_sever,"no severing by a summoned chair")
			elif task=="turn":
				c.felt("necromancy",a.global_position,0.02,1.0,foe.torso.global_position)
				t.check(a.keeper==foe and z.keeper==owner,"only the touched half changes master")
				t.eq(preload("res://scripts/duel/pairs/menagerie_lots.gd").free_slots(c.home,owner),1,"the former owner recovers one place")
			elif task=="stop":
				c.retire()
				await Kit.steps(self,2)
				t.check(not is_instance_valid(a) and not is_instance_valid(z),"retirement clears the physical children")
	await Kit.close(self,m)


func moving_strip(id: String,order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"crescent held"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(UP).length()>0.28,"moving at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var marks: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"crossing the edge")
			await Kit.steps(self,HZ/2)
			t.check(marks.has("pressure") and hits.filter(func(a): return a.h.kind=="cut").size()==1,"one cut only")
			t.check(hits.size()==1+int(marks.has("snapped")),"only a paid strip may add a contact")
	await Kit.close(self,m)
