extends "res://tests/root_floor_kit.gd"
const ID := "bark_boots"
const ORDER := "nature+alchemy"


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



func _wood(case_: String) -> void:
	var m := await duel()
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	if case_=="cloth":
		t.check(is_zero_approx(f.armor_weight()) and f.armor_cells(f.by_name.keys()).all==0,"ordinary unarmored wizard")
	else:
		f.set_armor_pieces(["lorica","manica","greaves"])
	await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="cloth":
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("wooden") and notes.has("boards"),"the root can hit cloth but only the ground turns")
			if hits.size()==1:
				var impact: HitEvent = hits[0].h
				var shin: VoxelPart = hits[0].part
				t.check(shin.fighter==f and notes.get("thorn")==shin and impact.part==String(shin.part_name) and impact.momentum()>0.0,"the landed root belongs to this shin")
				t.check(c.boots.is_empty() and not shin.has_meta(&"ord_timber_lace") and is_zero_approx(f.armor_weight()),"skin and cloth never become greaves")
			if t.check(not c.stand.blocks.is_empty(),"a physical timber step"):
				var b: Breakable = c.stand.blocks.front().b
				t.check(b.kind=="wood" and not b.broken and b.whole_shape!=null,"real wood collider")
				var mid := b.to_global(b.local_box.get_center())
				var probe := PhysicsRayQueryParameters3D.create(mid+UP*0.14,mid-UP*0.14,b.collision_layer)
				var surface := b.get_world_3d().direct_space_state.intersect_ray(probe)
				t.check(surface.get("collider")==b,"a downward crossing meets the wooden step before the floor")
				c.unmake(b.global_position+UP*0.12,0.42)
				t.check(b.broken and c.stand.blocks.is_empty(),"reversal removes the plank")
		elif t.check(await until(HZ,func():return notes.has("wooden")),"the shin has living greaves"):
			if t.check(c.boots.size()==1,"one real patch"):
				var q: Dictionary = c.boots.front()
				var p: VoxelPart = q.cell.p
				var ad: Dictionary = q.cell.ad
				var a: Vector3 = p.to_global(q.cell.lp)
				var old := int(ad.alive)
				var kg := f.armor_weight()
				t.check(hits.size()==1 and hits.front().part==p and ad.mat!="wood" and q.cells.size()<=int(c.cfg.cell_n),"the hit, cap and untouched backing agree")
				match case_:
					"burn":
						c.flame(a,0.16)
						t.check(notes.has("kindled") and ad.alive==old,"a legible burn delay")
						t.check(await until(HZ,func():return notes.has("charred")),"real metal loss after fire")
						t.eq(old-int(ad.alive),q.cells.size(),"only the timber burnt off")
					"blade":
						t.check(c.caught(p,a) and not c.caught(p,a+UP*1.2) and not c.caught(f.torso,a),"an edge must meet those exact cells")
						c.retire()
					"replace":
						f.set_armor_pieces([])
						f.set_armor_pieces(["greaves"])
						await Kit.steps(self,3)
						t.check(not c.caught(p,a),"replacement fittings have no old lease")
					"reverse":
						c.unmake(a,0.29)
						t.check(notes.has("restored") and old==int(ad.alive) and f.armor_weight()>kg,"sound wood returns to heavier iron")
					_:
						c.retire()
				t.check(not p.has_meta(&"ord_timber_lace") and not ad.has("forge_owner") and not ad.has("timber_cells"),"no stale patch")
	await Kit.close(self,m)


func test_bare_skin_stays_flesh_and_board_is_physical() -> void:
	await _wood("cloth")


func test_patch_restores_real_mass() -> void:
	await _wood("reverse")


func test_fire_only_burns_the_marked_cells() -> void:
	await _wood("burn")


func test_only_the_living_cells_can_host_a_blade() -> void:
	await _wood("blade")


func test_change_greaves_to_shed() -> void:
	await _wood("replace")


func test_retire_releases_lease() -> void:
	await _wood("retire")


func test_reversal_at_the_top_of_a_paid_board_does_not_cross_a_second_wall() -> void:
	var m := await duel()
	await lane(m,7.2,5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.56)
	var c := await cast_pair(m,BOOK[ID],"wall",mid)
	if windy_paid(c,ID,"wall") and t.check(not c.stand.blocks.is_empty(),"a tall outer board was raised"):
		var block: Dictionary = c.stand.blocks.front()
		var panel: Breakable = block.b
		var front := panel.global_basis.z
		var high := panel.to_global(Vector3(0.0,0.84,panel.local_box.end.z))
		var cover := BoxShape3D.new()
		cover.size = Vector3(0.81,0.99,0.087)
		var slab := Breakable.make(m.court,"ac_low_wall","stone",high+front*0.39,panel.rotation.y,cover,Vector3.ZERO,[],{},false,1.0)
		await Kit.steps(self,3)
		c.unmake(high+front*0.67,0.74)
		t.check(not panel.broken and not slab.broken,"a different solid surface screens the timber")
		c.unmake(high+front*0.09,0.17)
		t.check(panel.broken and block not in c.stand.blocks and not slab.broken,"an exposed upper corner is reversible without erasing a neighbour")
	await Kit.close(self,m)
