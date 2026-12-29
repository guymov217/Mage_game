extends "res://tests/gravity_kit.gd"
const ID := "walking_well"
const ORDER := "necromancy+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_paid_to_adversary_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var beast: Creature = d.active[0]
	var id := beast.get_instance_id()
	var c := await cast_at(d,beast,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var victims: Dictionary = c.struck
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==id and victims.has(id) and notes.has("walking")),"the toad takes the bone point and a registered walker rises")
	await shut(d)


func _chip(m: DuelMatch,a: Vector3) -> SolidPieces.Piece:
	var p := m.court.solid.spawn({"cls":"bone","school":"necromancy","mat":"bone_chunk",
		"heat":0.0,"size_m":0.17,"mass_kg":0.58,"pos":a+UP*0.11,"vel":Vector3.ZERO})
	p.state = SolidPieces.REST
	p.hits = 1
	p.rest_t = -10.0
	return p


func test_paid_spear_wakes_a_mobile_chest_and_levitation_frees_its_pull() -> void:
	var m := await duel()
	await lane(m,7.2,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)-Vector3.RIGHT*2.63
	var c := await cast_pair(m,BOOK[ID],"bolt",at)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var stock := _chip(m,at+Vector3.FORWARD*0.67)
		if t.check(await until(HZ,func():return marks.has("walking")),"the point mobilises its field"):
			var g: CharacterBody3D = c.runner
			var begin := g.global_position
			var start := f.torso.global_position
			t.check(stock.state==SolidPieces.GONE and g.has_meta(&"raised_by"),"one cold bone and one live slot")
			if t.check(await until(HZ,func():return marks.has("drawn")),"the walking chest claims a real pull"):
				t.check(not RuneTrap.claim_control(f,0.09),"the claim shares the normal immunity")
				await Kit.steps(self,HZ/5)
				t.check(g.global_position.distance_to(begin)>0.13,"the skeleton walks")
				t.check(c._centre(c.heart).distance_to(g.global_position+UP*1.03)<0.05,"the gravity centre travels in its chest")
				t.check((f.torso.global_position-start).dot(start.direction_to(begin))>0.04,"the wizard is pulled before the hand reaches")
				pairs_of(m).touch("levitation","bolt",f.torso.global_position)
				t.check(c.tugs.is_empty() and marks.get("freed")==f.get_instance_id() and is_instance_valid(c.runner),"lifting the victim breaks only the pull")
				await Kit.steps(self,HZ/4)
				t.check(c.tugs.is_empty(),"a second pull cannot be claimed")
				pairs_of(m).touch("life","bolt",g.global_position+UP)
				t.check(marks.has("dust") and not is_instance_valid(c.runner) and c.heart.is_empty(),"life releases the actual slot and field")
	await Kit.close(self,m)


func test_chip_repairs_existing_frame_and_real_chest_shot_ends_it() -> void:
	var m := await duel()
	await lane(m,9.3,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"bolt",foot_of(me)+Vector3.RIGHT*3.4)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("walking")),"the spent spear supplies a frame"):
			var g: CharacterBody3D = c.runner
			await Kit.steps(self,HZ/3)
			var starting: float = c.runner_hp*0.63
			g.hp = starting
			var stock := _chip(m,g.global_position+Vector3.FORWARD*0.44+Vector3.RIGHT*0.34)
			if t.check(await until(HZ,func():return marks.has("mended")),"a loose physical bone is drawn into damaged ribs"):
				t.check(marks.mended==stock.id and stock.state==SolidPieces.GONE and g.hp>starting and g.hp<=c.runner_hp,"one spent chip heals without overfill")
				var shot := stone_at(m,g.global_position+UP*1.03)
				t.check(shot!=null and await until(HZ,func():return marks.has("cracked")),"a real blunt chest contact breaks the core below full health damage")
				t.check(not is_instance_valid(c.runner) and c.heart.is_empty() and c.tugs.is_empty(),"no disembodied pull")
	await Kit.close(self,m)


func test_no_second_summon_or_spending_when_the_roster_is_full() -> void:
	var m := await duel()
	await lane(m,6.5,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var node := Node.new()
		m.court.add_child(node)
		node.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var p := _chip(m,foot_of(f)+Vector3.FORWARD*0.79)
		if t.check(await until(HZ,func():return marks.has("full")),"respect the summon count"):
			t.check(not marks.has("risen") and p.state!=SolidPieces.GONE and marks.get("paid_off")==f,"spear still lands without spending another bone")
	await Kit.close(self,m)


func test_wall_bends_a_live_missile_before_intercepting_it() -> void:
	var m := await duel()
	await lane(m,8.3,5.0)
	var a := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",a)
	if windy_paid(c,ID,"wall"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("fenced")),"solid ribs across the crossing"):
			var p := stone_at(m,a+UP*0.93+Vector3.FORWARD*0.27)
			var initial := p.vel
			if t.check(await until(HZ,func():return marks.has("bent")),"the approaching bolt bends before it hits"):
				t.check(marks.bent==p.id and p.vel.normalized().distance_to(initial.normalized())>0.001,"the physical shot itself turned")
			c.retire()
			t.check(c.rails.is_empty(),"retiring the field releases cover")
	await Kit.close(self,m)
