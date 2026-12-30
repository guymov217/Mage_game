extends "res://tests/conductor_kit.gd"
const ID := "dry_arc"
const ORDER := "arcane+lightning"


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


func _dry(case_: String) -> float:
	# Courtyard stone already grounds both controls. Use the intact lake
	# for the dry baseline and the identical carrier touched by Earth.
	var compare := case_!="space"
	var m := await duel({"arena":"lake"} if compare else {})
	await lane(m,6.21,0.25 if compare else 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	if compare:
		var at := f.torso.global_position
		var floor_hit := f.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,at-UP*1.79,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE))
		var plate := floor_hit.get("collider") as StaticBody3D
		t.check(f.on_ground and is_instance_valid(plate) and plate.has_meta(&"lake_ice_cell"),"the target stands on real ice, away from both parapets")
		t.check(is_instance_valid(Matter.current) and is_zero_approx(float(Matter.current.read(f.torso).wet)),"dry cloth before the paid stroke")
	var hits := gravity_hits(m,f,ORDER)
	var form := "beam" if case_=="beam" else "bolt"
	var c := await cast_pair(m,BOOK[ID],form,f.torso.global_position)
	var span := 0.0
	if windy_paid(c,ID,form):
		var notes: Dictionary = c.told
		if compare:
			const ArcCheck := preload("res://scripts/duel/pairs/arc_path.gd")
			const MetalCheck := preload("res://scripts/duel/pairs/pulse_arc.gd")
			t.check(not ArcCheck.wet(c,f) and not MetalCheck.conductive(c,f),"neither the cloth, its footing nor the target conducts")
		if case_ in ["earth","space"] and t.check(not c.thrown.is_empty(),"a physical white charge"):
			c.felt(case_,c.thrown[0].pos,0.41,1.0,c.ev.tip)
		await Kit.steps(self,HZ)
		if case_=="space":
			t.check(hits.is_empty() and notes.has("swallowed") and not notes.has("shock"),"space swallows the carrier before contact")
		else:
			span = float(notes.get("shock",0.0))
			print("DRY_ARC ",case_," span=",span," grounded=",notes.has("grounded")," hits=",hits.size())
			t.check(span>0.0 and hits.size()==1 and hits[0].h.school=="arcane","one paid dry contact")
			t.check(notes.has("grounded")== (case_=="earth"),"the half shock needs a real earth counter")
		if form=="beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)
	return span


func test_dry_cloth_needs_no_conductor() -> void:
	await _dry("dry")


func test_earth_halves_the_limp() -> void:
	var normal := await _dry("dry")
	var reduced := await _dry("earth")
	t.check(reduced>0.0 and is_equal_approx(reduced*2.0,normal),"earth halves the same effect")


func test_space_removes_the_force_bolt() -> void:
	await _dry("space")


func test_beam_adds_no_second_injury() -> void:
	await _dry("beam")


func test_nova_picks_the_nearest_and_cannot_fork() -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var first := m.wizard(2).f
	var other := m.wizard(3).f
	var one := gravity_hits(m,first,ORDER)
	var two := gravity_hits(m,other,ORDER)
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(other.torso,1.0),CONNECT_ONE_SHOT)
	var c := await cast_pair(m,BOOK[ID],"nova",first.torso.global_position)
	if windy_paid(c,ID,"nova"):
		await Kit.steps(self,10)
		t.check(one.size()==1 and two.is_empty(),"the wet second enemy is closer than the range, but cannot conduct the isolated arc")
	await Kit.close(self,m)


func test_reply_belongs_to_the_contacting_aggressor() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _rune_allies(tag: String) -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[tag],"rune",foot)
	if windy_paid(c,tag,"rune") and t.check(not c.trap.is_empty(),tag+" planted a real rune"):
		var notes: Dictionary = c.told
		for body: Fighter in [f,me]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),tag+" waits with no friendly receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),tag+" teammate actually inside")
			for body: Fighter in [f,me]:
				body.remove_meta(&"duel_side")
				body.remove_meta(&"duel_players")
			t.check(await until(HZ,func():return notes.get("sprung")==f),tag+" same paid rune elects a hostile entrant")
			t.check(await until(HZ,func():return notes.has("pressure")),tag+" actual hostile contact")
	await Kit.close(self,m)


func _familiar_allies(tag: String,gate: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[tag],"bolt")
	if windy_paid(c,tag,"bolt"):
		var me: Fighter = c.source
		var slots := a.memory.duplicate()
		var can_target := func() -> bool: return bool(c.call(gate,a))
		me.set_meta(&"duel_side",0)
		me.set_meta(&"duel_players",4)
		var ally := 1 if me.slot==0 else 0
		t.check(SpellHits.teammate(ally,me),tag+" team referee")
		a.memory["summoner"] = ally
		t.check(not can_target.call(),tag+" allied summon")
		a.memory["summoner"] = me.slot
		t.check(not can_target.call(),tag+" own summon")
		a.memory["summoner"] = 3
		t.check(can_target.call(),tag+" hostile summon")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if slots.has("summoner"):
			a.memory["summoner"] = slots.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)


func test_dry_arc_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("dry_arc")
	await _familiar_allies("dry_arc","_allowed")


func test_even_current_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("even_current")
	await _familiar_allies("even_current","eligible")


func test_repelling_palm_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("repelling_palm")
	await _familiar_allies("repelling_palm","_allowed")


func test_plate_borer_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("plate_borer")
	await _familiar_allies("plate_borer","eligible")


func test_helm_knock_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("helm_knock")
	await _familiar_allies("helm_knock","_allowed")


func test_tuned_wave_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("tuned_wave")
	await _familiar_allies("tuned_wave","eligible")
