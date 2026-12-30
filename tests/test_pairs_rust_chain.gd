extends "res://tests/root_floor_kit.gd"
const ID := "rust_chain"
const ORDER := "alchemy+time"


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
	await moving_aperture(ID,ORDER)


func _greave(task: String) -> void:
	var m := await duel()
	await lane(m,1.71,5.0)
	var f := m.wizard(1).f
	# Armory's plain greaves are bronze. Only iron or steel can rust.
	f.set_armor_pieces(["steelGreaves"])
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rust_plate")),"paid Nova leases a greave"):
			var q: Dictionary = c.wear.claims[f.get_instance_id()].lease
			var p: VoxelPart = q.p
			var left := int(q.ad.alive)
			t.check(c.wear.claims.size()==1 and q.ad.rust_owner==c.get_instance_id() and q.ad.id=="steelGreaves" and q.ad.mat=="steel","one exposed steel greave")
			if task=="undo":
				c.unmake(p.to_global(q.lp),0.38)
			else:
				c.retire()
			t.check(not q.ad.has("rust_owner") and not q.ad.has("forge_owner") and int(q.ad.alive)==left,"restoration never replaces missing voxels")
	await Kit.close(self,m)


func _post(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.57,1.41,0.57)
	var post := Breakable.make(m.court,"ac_low_wall","iron",at,0.0,shape,UP*0.71,[],{},false,0.8)
	post.has_chunk_model = false
	return post


func _frame(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.38,5.0)
	var tree := Structure.attach(m.court,false)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*2.1+Vector3.BACK*2.17
	var post := _post(m,at)
	var lintel := _post(m,at+UP*1.42)
	var spare := _post(m,at+Vector3.BACK*0.78)
	tree.register(post,PackedInt32Array(),0,-1,true)
	tree.register(lintel,PackedInt32Array([0]),1)
	tree.register(spare,PackedInt32Array(),0,-1,true)
	tree.finalize()
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",at+UP*0.87)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rusted")),"the original arcing bead struck real iron"):
			t.check(post.has_meta(&"joint_rust") and not lintel.has_meta(&"joint_rust"),"only the first joint while ticking")
			var q: Dictionary = c.fixtures[post.get_instance_id()]
			var hit := post.to_global(q.lp)
			match task:
				"chaos":
					c.felt("chaos",hit,0.31,1.0,c.ev.tip)
				"reverse":
					c.unmake(hit,0.34)
				"screen":
					var shield := BoxShape3D.new()
					shield.size = Vector3(0.15,0.62,0.72)
					var panel := Breakable.make(m.court,"ac_low_wall","stone",hit+Vector3.LEFT*0.51,0.0,shield,Vector3.ZERO,[],{},false)
					panel.has_chunk_model = false
					await Kit.steps(self,3)
					var beyond := hit+Vector3.LEFT*0.96
					c.unmake(beyond,1.0)
					c.felt("chaos",beyond,1.0,1.0,c.ev.tip)
					t.check(post.has_meta(&"joint_rust") and not notes.has("restored") and not notes.has("scrambled"),"the stone panel protects the marked joint")
				"hard":
					await Kit.steps(self,ceili(HZ*0.11))
					post.struck(hit,Breakable.J_MIN,Vector3.RIGHT)
					t.check(tree.graph.alive[0]==0 and not notes.has("spread"),"a qualifying impact crumbles the support before the beat")
			if task in ["spread","screen"]:
				t.check(await until(2*HZ,func():return notes.has("gave_way")),"the real solver lost its support")
				t.check(notes.get("spread",0)==1 and tree.graph.alive[0]==0 and not tree.events.is_empty(),"one connected joint")
			elif task!="hard":
				await Kit.steps(self,ceili(HZ*1.12))
				t.check(tree.graph.alive[0]==1 and not notes.has("spread"),"reaction interrupted")
				t.eq(post.has_meta(&"joint_rust"),task=="chaos","only reversed transmutation restores the original")
			t.check(not spare.has_meta(&"joint_rust") and not spare.broken,"unconnected iron is safe")
	await Kit.close(self,m)


func test_actual_greave_can_be_restored() -> void:
	await _greave("undo")


func test_releasing_owned_material() -> void:
	await _greave("retire")


func test_one_structural_hop() -> void:
	await _frame("spread")


func test_chaos_only_stops_spread() -> void:
	await _frame("chaos")


func test_reversed_alchemy_restores_joint() -> void:
	await _frame("reverse")


func test_real_hit_beats_the_clock() -> void:
	await _frame("hard")


func test_only_exposed_joints_can_be_restored_or_scrambled() -> void:
	await _frame("screen")
