extends "res://tests/root_floor_kit.gd"
const ID := "plumb_well"
const ORDER := "alchemy+gravity"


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



func _guard(case_: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	t.check(_bare_loadout(me),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"imbue",foe.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		var id := me.get_instance_id()
		if t.check(notes.has("guard") and c.lead.worn.has(id),"the volunteering caster wears the anchor"):
			var q: Dictionary = c.lead.worn[id]
			var at: Vector3 = c.lead.centre(q)
			if t.check(q.cell.is_empty() and q.own and q.whole and q.f==me and q.p==me.torso and notes.get("lead_bead")==me.torso and not notes.has("lead_plate"),"one voluntary anchor on the unarmored torso"):
				var loaded := me.torso.mass
				var kg: float = q.mass
				t.check(kg>0.0 and is_equal_approx(kg,minf(float(c.cfg.cap_kg),(loaded-kg)*0.16)) and c._centres().size()==1 and at.is_equal_approx(me.torso.global_position),"bounded real ballast and a single centre")
				t.check(_bare_loadout(me) and _bare_loadout(foe) and me.plumb_response(true)==1.0 and foe.plumb_response()==1.0,"neither player wears armor or loses jump height")
				if case_=="expiry":
					var wait_frames := ceili(float(c.cfg.wear_s)*HZ)+6
					t.check(await until(wait_frames,func():return notes.get("shed_lead",0)==id),"the volunteer anchor expires")
					t.check(not me.has_meta(&"ord_plumb_seat") and not foe.has_meta(&"ord_plumb_seat") and is_equal_approx(loaded-me.torso.mass,kg),"release exactly this mass without transferring the field")
					t.check(not is_instance_valid(c) or c._centres().is_empty(),"no stale pull centre")
				elif case_=="lift":
					c.felt("levitation",at,0.29,1.0,c.ev.tip)
					t.check(c._centres().is_empty() and notes.has("quiet") and c.lead.live(c,q) and is_equal_approx(me.torso.mass,loaded),"levitation silences the field and leaves the bead")
					c.unmake(at,0.26)
					t.check(notes.get("shed_lead",0)==id and not me.has_meta(&"ord_plumb_seat") and is_equal_approx(loaded-me.torso.mass,kg),"reversal lifts the original bead")
				else:
					var shot_caster: Fighter = foe if case_!="own" else me
					var d := Vector3.RIGHT
					var start := at-d*1.11+UP*0.67
					var piece: SolidPieces.Piece = m.court.solid.spawn({"cls":"stone","school":"earth","form":"bolt","pos":start,
						"vel":d*11.0,"caster":shot_caster,"cast":7283,"size_m":0.085,"mass_kg":0.25})
					piece.state = SolidPieces.FLY
					var centres: Array[Vector3] = c._centres()
					if case_=="negative":
						piece.vel = -d*11.0
						t.check(not c._bend(piece,centres,0.05),"a receding bolt is not recalled")
						piece.vel = d*11.0
						piece.set_meta(&"catcher_hold",true)
						t.check(not c._bend(piece,centres,0.05),"held stock stays with the catcher")
						piece.remove_meta(&"catcher_hold")
						piece.ward_hit = true
						t.check(not c._bend(piece,centres,0.05) and not piece.has_meta(c.CURVE),"a warded shot incurs no bend")
					else:
						for i in 16:
							c._bend(piece,centres,0.05)
						t.check(piece.vel.y<0.0 and d.angle_to(piece.vel)<=float(c.cfg.total_rad)+0.001,"one shared bend budget")
						t.check(is_equal_approx(piece.vel.length(),11.0) and piece.caster==shot_caster and piece.cast==7283,"preserve attribution and speed")
					piece.state = SolidPieces.GONE
	await Kit.close(self,m)


func test_rival_bolt_curves_toward_our_buckle() -> void:
	await _guard("foe")


func test_our_own_bolt_carries_the_same_risk() -> void:
	await _guard("own")


func test_receding_warded_and_held_stock_are_excluded() -> void:
	await _guard("negative")


func test_levitation_quiets_the_well_and_reversal_lifts_the_bead() -> void:
	await _guard("lift")


func test_volunteer_bead_expires_without_moving_the_well_to_a_rival() -> void:
	await _guard("expiry")


func test_real_paid_bolt_places_a_moving_single_well() -> void:
	var m := await duel()
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("leaden",0)==f.get_instance_id()),"a real bead at the advancing target"):
			var q: Dictionary = c.lead.worn[f.get_instance_id()]
			var before: Vector3 = c.lead.centre(q)
			f.teleport(foot_of(f)+Vector3.RIGHT*0.94,true)
			await Kit.steps(self,3)
			var after: Vector3 = c.lead.centre(q)
			t.check(after.distance_to(before)>0.41 and c._centres().size()==1,"anchor follows the injured part")
			t.check(hits.size()==1 and notes.has("lead_bead"),"no invented armour or second blow")
	await Kit.close(self,m)


func test_the_well_rolls_free_scrap_without_stealing_a_walker_fragment() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var me := m.wizard(0).f
	t.check(_bare_loadout(me),"ordinary wizard with no protective equipment")
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c._centres().size()==1,"a real paid anchor"):
		var at: Vector3 = c._centres()[0]
		var anchor: Dictionary = c.lead.worn.get(me.get_instance_id(),{})
		t.check(anchor.get("f")==me and anchor.p==me.torso and anchor.own and anchor.cell.is_empty() and anchor.mass>0.0 and at.is_equal_approx(me.torso.global_position),"the caster's physical bead attracts the loose piece")
		var chips := []
		for i in 2:
			var chip := Breakable.Piece.new()
			chip.collision_layer = Breakable.LAYER_RUBBLE
			chip.collision_mask = VoxelPart.LAYER_WORLD
			chip.mass = 0.2
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.09,0.09,0.09)
			col.shape = box
			chip.add_child(col)
			m.court.add_child(chip)
			if not chip.is_in_group(&"ammo"):
				chip.add_to_group(&"ammo")
			chip.global_position = at + (Vector3.RIGHT if i==0 else Vector3.LEFT)*1.13
			if i==1:
				chip.set_meta(&"ord_woken_prop",m.wizard(1).f)
			chips.append(chip)
		c._roll(c._centres())
		await Kit.steps(self,3)
		t.check(chips[0].linear_velocity.x< -0.12 and absf(chips[1].linear_velocity.x)<0.025,"the free piece alone rolls to the buckle")
		t.check(chips[1].get_meta(&"ord_woken_prop")==m.wizard(1).f,"the owner keeps its returning piece")
	await Kit.close(self,m)


func _bare_loadout(f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_zero_approx(f.armor_weight()):
		return false
	var cells := f.armor_cells(f.by_name.keys())
	if cells.all!=0 or cells.on!=0:
		return false
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			for ad: Dictionary in p.get_meta(&"armor",[]):
				if not Fighter._cosmetic(String(ad.id)):
					return false
	return true
