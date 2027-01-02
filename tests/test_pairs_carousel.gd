extends "res://tests/root_floor_kit.gd"
const Stuff := preload("res://tests/room_stuff.gd")
const ID := "carousel"
const ORDER := "levitation+gravity"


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


func _swing(mode: String) -> void:
	var m := await duel()
	await lane(m,5.81,5.0)
	var f := m.wizard(1).f
	t.check(_bare_loadout(f),"ordinary wizard with no protective equipment")
	if mode=="ally":
		for actor: Fighter in [f,m.wizard(0).f]:
			actor.set_meta(&"duel_side",0)
			actor.set_meta(&"duel_players",4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(not c.gates.is_empty(),"one actual orb"):
			var q: Dictionary = c.gates.front()
			var art := []
			c.paint(art)
			t.check(art.size()>24 and not c.sky and c in m.court.solid.blade_walls,"visible core and active sweep")
			if mode=="gravity":
				c.felt(mode,q.at,0.64,1.0,c.ev.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has("dropped") and hits.is_empty(),"falling cores are spent")
			elif mode=="ally":
				await Kit.steps(self,HZ*2)
				t.check(hits.is_empty() and not notes.has("orbit"),"no friendly ride")
			elif t.check(await until(HZ*2,func():return notes.has("orbit")),"real thump followed by an orbit"):
				var ride: Dictionary = c.riders.get(f.get_instance_id(),{})
				t.check(not ride.is_empty() and hits.size()==1 and notes.has("parked"),"confirmed contact once")
				var start := f.torso.global_position
				if mode=="escape":
					f.teleport(foot_of(f)+Vector3.FORWARD*3.9,true)
				elif mode=="lift":
					c.felt("levitation",q.at,0.9,1.0,c.ev.tip)
				await until(HZ*2,func():return notes.has("fling") or notes.has("escaped") or notes.has("freed"))
				await Kit.steps(self,4)
				if mode=="open":
					t.check(notes.has("fling") and absf((f.torso.global_position-start).dot(c.flat_aim().cross(UP)))>0.035,"the exit really moves the rival sideways")
					t.check(float(ride.given)<=float(c.cfg.total_mps)+0.001 and hits.size()==1,"the arc cannot repeat the hit")
				else:
					t.check(notes.has("escaped" if mode=="escape" else "freed") and not notes.has("fling"),"a real way out without a parting throw")
	await Kit.close(self,m)


func test_a_sideways_exit_on_confirmed_tissue() -> void:
	await _swing("open")


func test_levitation_can_release_a_rider_early() -> void:
	await _swing("lift")


func test_gravity_stops_the_orb_before_contact() -> void:
	await _swing("gravity")


func test_a_departure_is_never_rewound() -> void:
	await _swing("escape")


func test_an_ally_is_not_an_orbit_anchor() -> void:
	await _swing("ally")


func test_a_screen_costs_one_existing_physical_fragment() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(not c.gates.is_empty(),"a real hand shield"):
		var solid := m.court.solid
		var a: Vector3 = c.gates.front().at+UP*0.38
		var axis: Vector3 = c.flat_aim()
		var dart := solid.spawn({"school":"earth","form":"bolt","caster":f,"pos":a+axis,"vel":-axis*12.0})
		t.check(c.cross_piece(dart,-axis*2.0).is_empty(),"no imaginary shield")
		var p := solid.spawn({"mat":"stone_pebble","pos":a,"size_m":0.13,"vel":Vector3.ZERO})
		p.state = SolidPieces.REST
		c._collect()
		c._spin(p,c.gates.front(),0.025)
		t.check(p.state==SolidPieces.LOOSE and p.vel.length()>0.0,"same stone goes into motion")
		var cut: Dictionary = c.cross_piece(dart,-axis*2.0)
		if t.check(not cut.is_empty() and cut.chip==p,"swept the real rock"):
			t.check(c.intercept(dart,cut) and not c.chips.has(p.id) and dart.state!=SolidPieces.FLY,"one projectile, one spent stone")
		c.retire()
		t.check(c not in solid.blade_walls and not p.has_meta(&"ord_carousel"),"no stale curtain")
	await Kit.close(self,m)


func test_the_same_screen_cannot_reuse_a_spent_stone_or_steal_one_from_another_cast() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.17,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(not c.gates.is_empty(),"paid orbit"):
		var solid := m.court.solid
		var gate: Dictionary = c.gates.front()
		var a: Vector3 = gate.at+UP*0.38
		var axis: Vector3 = c.flat_aim()
		var dart := solid.spawn({"school":"earth","form":"bolt","caster":f,"pos":a+axis,"vel":-axis*12.0})
		var p := solid.spawn({"mat":"stone_pebble","pos":a,"size_m":0.13,"vel":Vector3.ZERO})
		var held := solid.spawn({"mat":"stone_pebble","pos":a+UP*0.47,"size_m":0.13,"vel":Vector3.ZERO})
		p.state = SolidPieces.REST
		held.state = SolidPieces.REST
		held.set_meta(&"trawl_load",c.cast_id+1)
		c._collect()
		t.check(not c.chips.has(held.id) and not held.has_meta(&"ord_carousel"),"the trawl owns its fragment")
		var cut: Dictionary = c.cross_piece(dart,-axis*2.0)
		if t.check(not cut.is_empty() and cut.chip==p and c.intercept(dart,cut),"the free rock screens a real flying shot"):
			c._collect()
			t.check(not c.chips.has(p.id) and not p.has_meta(&"ord_carousel") and p.vel.length()>0.0,"the ejected rock leaves with its real speed")
			held.remove_meta(&"trawl_load")
			c._collect()
			t.check(c.chips.has(held.id),"a freshly released stone is still eligible")
			held.set_meta(&"wash_stock",c.cast_id+7)
			c._spin(held,gate,0.025)
			t.check(not c.chips.has(held.id) and not held.has_meta(&"ord_carousel") and held.get_meta(&"wash_stock")==c.cast_id+7,"a new owner has priority before the next impulse")
			held.remove_meta(&"wash_stock")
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


## Once round, slowly enough to watch, and a chair goes round outside him.
func test_he_rides_one_whole_turn_with_a_chair_outside_him() -> void:
	var m := await duel({"arena":"bell_market"})       # (open paving: room beside him)
	await lane(m,5.81,0.0)
	var f := m.wizard(1).f
	var chair := Stuff.thing(m,foot_of(f)+Vector3(-0.9,0,1.6))
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("orbit")),"he is taken up"):
			var q: Dictionary = c.gates.front()
			var last := (f.torso.global_position-(q.at as Vector3)).slide(UP)
			var swept := 0.0
			var top := f.torso.global_position.y
			var stood := top
			var ticks := 0
			var ringed := 0.0
			for i in HZ*3:
				await get_tree().physics_frame
				ticks += 1
				if notes.has("fling") or c.riders.is_empty():
					break
				var arm := (f.torso.global_position-(q.at as Vector3)).slide(UP)
				swept += last.signed_angle_to(arm,UP)
				last = arm
				top = maxf(top,f.torso.global_position.y)
				if is_instance_valid(chair) and not chair.broken:
					ringed = maxf(ringed,chair.global_position.y)
			var v := Knockback.com_velocity(f)
			print("   CAROUSEL: %.0f degrees in %.2f s, up %.2f m, chair up %.2f m, leaves at %.1f m/s, notes %s" % [rad_to_deg(absf(swept)),ticks/float(HZ),top-stood,ringed,v.length(),notes.keys()])
			t.check(absf(swept)>TAU*0.8,"one whole turn (%.0f degrees)" % rad_to_deg(absf(swept)))
			t.check(ticks>HZ and ticks<HZ*1.75,"at a stately pace (%.2f s)" % (ticks/float(HZ)))
			t.check(notes.has("moon") and ringed>0.25,"the chair rides outside him")
			t.check(notes.has("fling") and v.length()>3.5,"and off he goes")
	await Kit.close(self,m)


## Ride, flight, floor and getting up are one helplessness, and it is no longer than any other throw's.
func test_from_the_grip_to_his_feet_in_time() -> void:
	for form: String in ["bolt","nova","raise","burst","wall"]:
		var m: DuelMatch = await lab_match(BOOK[ID]) if form=="raise" else await duel({"arena":"bell_market"})
		await lane(m,1.6 if form in ["nova","raise"] else 5.0,5.0 if form=="raise" else 0.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
		if windy_paid(c,ID,form):
			var notes: Dictionary = c.told
			if form=="wall" and not await until(HZ,func():return notes.has("orbit")) and not c.gates.is_empty():
				f.teleport(Vector3(c.gates[0].at.x,foot_of(f).y,c.gates[0].at.z),true)
			if t.check(await until(HZ*3,func():return notes.has("orbit")),form+": he is taken up"):
				var off := 0
				for i in HZ*6:
					await get_tree().physics_frame
					if f.state=="stand" and not c.riders.has(f.get_instance_id()):
						break
					off += 1
				print("   CAROUSEL %s: helpless %.2f s, injury %.2f, notes %s" % [form,off/float(HZ),f.injury,notes.keys()])
				t.check(off<HZ*3.55 and f.alive,"%s: on his feet after %.2f s" % [form,off/float(HZ)])
		await Kit.close(self,m)
