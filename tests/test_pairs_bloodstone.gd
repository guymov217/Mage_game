extends "res://tests/root_floor_kit.gd"
const ID := "bloodstone"
const ORDER := "alchemy+blood"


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


const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")


func _grit(mode: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	# A turned bead still flies and a new floor contact may seal its own bed.
	# Face across the court by its stone side wall for the interception control.
	await lane(m,6.48,-6.35 if mode=="turn" else 5.0)
	var f := m.wizard(1).f
	var foot := foot_of(f)
	var bank: Node = Ledger.ensure(pairs_of(m))
	var here := foot+Vector3.BACK*0.58
	var far_ := foot+Vector3.LEFT*4.18
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var donor := f.get_instance_id()
		if mode!="dry":
			bank._pool({"at":here+UP*0.41,"v":0.43,"donor":donor})
			bank._pool({"at":far_+UP*0.41,"v":0.39,"donor":donor})
		if mode=="turn" and t.check(c.thrown.size()==1,"a real gold bead"):
			var p: SolidPieces.Piece = c.thrown[0]
			var course := p.vel
			var origin := p.pos
			c.unmake(origin,0.67)
			t.check(p.in_flight() and p.get_meta(&"bead_turned",false) and notes.get("deflected",-1)==p.id and course.angle_to(p.vel)>1.0,"reverse turns this live bead before contact")
			var wall: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,origin+p.vel.normalized()*3.35,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE))
			t.check(not wall.is_empty() and absf((wall.normal as Vector3).y)<0.2,"the new course intercepts the courtyard wall")
			await Kit.steps(self,HZ)
			t.check(bank.pool_marks.any(func(q):return q.donor==donor and q.at.distance_to(here)<0.4) and bank.pool_marks.any(func(q):return q.donor==donor and q.at.distance_to(far_)<0.4),"both original deposits survive the deflection")
			t.check(not notes.has("pressure") and not notes.has("bed") and not bank.sealed_spill(here),"a turned bead cannot consume supply")
		elif t.check(await until(HZ,func():return notes.has("bed")),"the native paid touch settles a real footprint"):
			if mode=="dry":
				t.check(c.grains.is_empty() and not notes.has("grit"),"no fake reserve from a clean lane")
			else:
				t.check(bank.sealed_spill(here) and not bank.sealed_spill(far_),"local denial only")
				t.check(not bank.pool_marks.any(func(q):return q.at.distance_to(here)<0.4) and bank.pool_marks.any(func(q):return q.at.distance_to(far_)<0.4),"only the near donor deposit was removed")
				if t.check(not c.grains.is_empty(),"spent liquid left physical debris"):
					var shard: Breakable.Piece = c.grains[0].p
					t.check(shard.get_meta(&"kind")=="ruby" and shard.get_child(0) is CollisionShape3D,"ruby has actual collision")
					if mode=="unmake":
						c.unmake(shard.global_position,0.84)
						await Kit.steps(self,2)
						t.check(not is_instance_valid(shard),"reversing an active cluster clears its physical pieces")
					else:
						await Kit.steps(self,HZ*4)
						t.check(not is_instance_valid(shard) and not notes.has("prick"),"walking does not pay a fall cut")
					bank._pool({"at":here+UP*0.41,"v":0.29,"donor":donor})
					t.check(not bank.pool_marks.any(func(q):return q.at.distance_to(here)<0.4),"cannot refill spent ground after the grains leave")
	await Kit.close(self,m)


func test_ledger_spend_distance_and_denial_outlive_the_grit() -> void:
	await _grit("pools")


func test_reverse_clears_debris_without_returning_the_spill() -> void:
	await _grit("unmake")


func test_reverse_before_contact_protects_supply() -> void:
	await _grit("turn")


func test_a_clean_floor_cannot_create_grit() -> void:
	await _grit("dry")


func _flow(own: bool) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.22,5.0)
	var f := m.wizard(0 if own else 1).f
	var part: VoxelPart = f.by_name.shinL
	part.bleed = 1.23
	var form := "imbue" if own else "bolt"
	var c := await cast_pair(m,BOOK[ID],form,m.wizard(1).f.torso.global_position,0.23,1)
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("crust" if own else "flush")),"a pre-existing wound was reached"):
			var actual := part.bleed
			var effective := part.bleed_step(0.0,0.016,0.7,0.0,0.0)
			t.check(effective<actual if own else effective>actual,"a crust stops old flow while the enemy's cut runs harder")
			part.bleed = 0.0
			part.artery = 0.0
			await Kit.steps(self,2)
			t.check(not part.has_meta(&"ord_bloodstone"),"healing releases the original tissue")
	await Kit.close(self,m)


func test_existing_wound_flushes_until_closed() -> void:
	await _flow(false)


func test_imbue_crust_releases_on_healing() -> void:
	await _flow(true)
