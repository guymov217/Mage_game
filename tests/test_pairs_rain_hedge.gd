extends "res://tests/root_floor_kit.gd"
const ID := "rain_hedge"
const ORDER := "water+nature"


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


func _hedge(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.15,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("wood") and not hits.is_empty()),"the jet hits before its trees close the lane"):
			await Kit.steps(self,HZ)
			var trees: Array = c.stand.trees
			if t.check(trees.size()>=3,"a line of independent trunks"):
				var index := trees.size()>>1
				var tree: Dictionary = trees[index]
				var at: Vector3 = tree.at+UP*0.66
				var along: Vector3 = (trees.back().at-trees.front().at).normalized()
				var cross := along.cross(UP)
				var body: Breakable = tree.body
				t.check(is_instance_valid(body) and body.collision_layer!=0 and not body.broken,"solid trunk")
				if task=="lane":
					var origin: Vector3 = c.ev.tip
					for item: Dictionary in trees:
						var rel: Vector3 = item.at-origin
						t.check(absf(rel.dot(cross))<0.35 and rel.slide(UP).length()<=Tuning.f("combo.grove.line_m")+0.25,"only on the jet line")
					t.check(c.stand.cover!=null and not c.stand.cover.done,"one wall slot for the line")
					t.check(not c.sees(at-cross,at+cross),"projectiles see a real obstruction")
				elif task=="cut":
					var count := trees.size()
					c.blade(at-cross,at+cross,0.057)
					t.eq(trees.size(),count-1,"only the intercepted tree is felled")
					t.check(marks.has("felled") and c.sees(at-cross,at+cross),"the gap really opens")
				elif task=="fire":
					c.flame(at,0.14)
					t.check(marks.has("steamed") and tree.burn<=0.0,"wet branches resist heat")
					t.check(await until(5*HZ,func():return float(tree.wet)<=0.0),"dry on the matter clock")
					c.flame(at,0.14)
					t.check(marks.has("kindled") and tree.burn>0.0,"dry wood catches")
				elif task=="ice":
					c.cold(at,0.14)
					t.check(tree.frost>0.0,"frozen sap")
					c.shatter(at,0.14)
					t.check(marks.has("shattered") and tree not in trees,"remove one brittle trunk")
				elif task=="retire":
					c.retire()
					t.check(trees.is_empty() and c.queue.is_empty() and c.stand.cover.done,"clear trees, jobs and slot")
				t.eq(hits.size(),1,"trees never replay the jet")
	await Kit.close(self,m)


func test_tree_line_blocks_a_crossing() -> void:
	await _hedge("lane")


func test_a_cut_opens_one_gap() -> void:
	await _hedge("cut")


func test_wet_resistance_and_dry_ignition() -> void:
	await _hedge("fire")


func test_frozen_trunks_shatter() -> void:
	await _hedge("ice")


func test_retire_the_whole_stand() -> void:
	await _hedge("retire")


func test_ice_bends_the_live_jet_away() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"jet in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel.normalized()
		c.cold(p.pos,0.47)
		t.check(c.told.has("deflected") and p.vel.normalized().dot(old)<0.9,"actual deflection")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"the old line misses")
	await Kit.close(self,m)
