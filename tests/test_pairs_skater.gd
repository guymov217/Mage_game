extends "res://tests/dark_floor_kit.gd"
const ID := "skater"
const ORDER := "beasts+ice"
var _ground_wall := false


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	_ground_wall = form=="wall" and symbols==BOOK[ID]
	if _ground_wall:
		# Let the toad finish the hop before the ground stroke.
		await Kit.steps(self,44)
	var c := await super(d,a,symbols,form)
	_ground_wall = false
	if is_instance_valid(c) and form=="wall" and symbols==BOOK[ID]:
		t.check(c.stops.size()==2 and c.pets.size()==1,"a real runner starts on a clear row")
		print("SKATER_ROW toad ",c.stops," body=",a.pos()," airborne=",a.in_air())
	return c


func look(d: CreatureDirector,at: Vector3) -> void:
	if _ground_wall:
		# The toad crosses toward the wizard during the arm delay.
		# Aim at exposed ground on that approach, ahead of its skin.
		var to_me := (d.player()-at).slide(UP).normalized()
		var a: Creature = d.active[0]
		var v := a.torso.linear_velocity.slide(UP)
		var arm := float((Tuning.value("lab.skater") as Dictionary).arm_s)
		var lead := clampf(v.dot(to_me)*arm,1.05,1.95)
		at = at.slide(UP)+to_me*lead
		print("SKATER_AIM toad=",a.pos()," v=",v," mark=",at)
	super(d,at)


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


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has('bite') and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","crossing lane")
		foe.airborne = true
		t.eq(offer.call(),"","no trap under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_ankle_lock_and_lane_thaw_independently() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ankle") and not hits.is_empty()),"a real ankle wound"):
			var p: VoxelPart = notes.ankle
			t.check(p in RuneTrap.shins_of(f) and hits[0].part==p and hits[0].h.kind=="stab" and p.frozen_until>VoxelPart.clock(),"the struck shin alone is locked")
			t.check(c.rimes.size()==1 and c.rimes[0].parts==[p] and c.pets.is_empty(),"one control and a free summon slot")
			var start: Vector3 = c.ice.first
			pairs_of(m).touch("fire","burn",p.global_position)
			t.check(c.rimes.is_empty() and p.frozen_until<=VoxelPart.clock() and c.ice.has(start),"fire frees the leg without erasing distant ice")
			pairs_of(m).touch("earth","blunt",start+UP*0.082,14.4)
			t.check(notes.has("split") and not c.ice.has(start),"a blunt hit breaks a particular section")
	await Kit.close(self,m)


func test_a_step_out_of_lane_does_not_steer_the_runners() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.44,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("swept")),"runners underway"):
			var body: Node3D = c.pets[0]
			var axis: Vector3 = notes.axis
			var a := body.global_position
			f.teleport(foot_of(f)+Vector3.FORWARD*2.28,true)
			await Kit.steps(self,HZ/5)
			t.check(body.face.dot(axis)>0.999 and (body.global_position-a).cross(axis).length()<0.094,"no mid-run steering")
			if t.check(await until(HZ,func():return notes.has("braked")),"first run reached its actual stop"):
				t.check(not notes.has("bite") and c.ice.cells.size()>5,"a real slick remains after the miss")
	await Kit.close(self,m)


func test_a_wall_stops_both_the_body_and_its_trailing_ice() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.8,5.0)
	var f := m.wizard(1).f
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(0.31,1.74,3.3)
	shape.shape = solid
	wall.add_child(shape)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = Vector3(0.0,0.87,5.0)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("blocked")),"real cover intercepts the hound"):
			await Kit.steps(self,HZ/4)
			var beyond := 0
			for key: Vector2i in c.ice.cells:
				if c.ice.place(key).x>0.16:
					beyond += 1
			t.check(not notes.has("pressure") and not notes.has("ankle") and c.pets.is_empty(),"the protected opponent is untouched")
			t.check(c.ice.cells.size()>3 and beyond==0,"the existing trail stays entirely on this side")
	await Kit.close(self,m)


func test_psychic_releases_the_guard_but_not_the_existing_slick() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.78,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.get("starts",0)>=2),"a guard turned only after a stop"):
			var body: Node3D = c.pets[0]
			var at := body.global_position+UP*0.31
			t.check(body.has_meta(&"raised_by") and c.ice.cells.size()>4,"a real patrol")
			pairs_of(m).touch("psychic","bolt",at)
			t.check(c.pets.is_empty() and notes.has("scared") and not body.has_meta(&"raised_by") and c.ice.cells.size()>4,"banishment returns only the summon slot")
	await Kit.close(self,m)
