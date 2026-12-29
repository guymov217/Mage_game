extends "res://tests/root_floor_kit.gd"
const ID := "seed_ice"
const ORDER := "ice+nature"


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


func _bed(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("dormant") and not hits.is_empty()),"a real stab laid the seeds"):
			var at: Vector3 = notes.dormant
			t.check(not c.ice.cells.is_empty() and c.stand.trees.is_empty() and not notes.has("bloom"),"asleep until heat reaches them")
			if task=="heat":
				c.flame(at,0.31)
				t.check(notes.has("bloom") and c.ice==null,"heat consumes the ice")
				t.check(notes.has("thorn"),"the original victim under the seed gets scratched")
				var count: int = c.stand.planted
				c.flame(at,0.31)
				t.eq(c.stand.planted,count,"not a second thicket")
				await Kit.steps(self,HZ)
				t.check(notes.has("wood") and not c.stand.trees.is_empty(),"solid thorn cover")
				t.check(hits.size()==2 and hits[1].h.school=="nature","one paid nature follow-up")
			elif task=="distant":
				c.flame(at+UP*3.4,0.27)
				t.check(not notes.has("bloom") and c.ice!=null,"heat above the site misses")
			elif task=="retire":
				c.retire()
				t.check(c.ice==null and c.bindings.is_empty() and c.stand.trees.is_empty(),"clean all surfaces and grips")
			else:
				if task=="cold":
					c.cold(at,0.25)
				else:
					c.shatter(at,0.25)
				c.flame(at,0.32)
				t.check(c.ice==null and notes.has("shattered") and not notes.has("bloom"),"broken seeds cannot be lit later")
	await Kit.close(self,m)


func test_heating_a_just_laid_patch_scratches_the_victim_once() -> void:
	await _bed("heat")


func test_another_level_does_not_trigger_the_seeds() -> void:
	await _bed("distant")


func test_blunt_shatter_removes_the_patch() -> void:
	await _bed("blunt")


func test_cold_destroys_the_seeds_safely() -> void:
	await _bed("cold")


func test_retirement_removes_ice_and_grips() -> void:
	await _bed("retire")


func test_fire_in_flight_leaves_no_seed() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.5,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"live shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(is_equal_approx(p.mass_kg,0.4) and p.heat<0.0 and p.kind=="stab","cold triangular shard")
		c.flame(p.pos,0.47)
		await Kit.steps(self,HZ)
		t.check(notes.has("melted") and not notes.has("dormant") and hits.is_empty(),"melt before planting")
	await Kit.close(self,m)
