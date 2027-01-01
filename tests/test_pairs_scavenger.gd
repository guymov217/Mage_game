extends "res://tests/dark_floor_kit.gd"
const ID := "scavenger"
const ORDER := "necromancy+metal"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("magnetised",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func _plate(m: DuelMatch,pt: Vector3) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.mass = 0.86
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16,0.17,0.08)
	shell.shape = box
	b.add_child(shell)
	b.set_meta(&"kind","iron")
	m.court.add_child(b)
	b.global_position = pt
	b.add_to_group(&"ammo")
	return b


func test_conduction_releases_the_very_same_plate() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.0,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.65
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		cold_arm(m,at+Vector3.FORWARD*0.91)
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("risen")),"one scavenger rose"):
			var body: Node3D = c.guards[0]
			var b := _plate(m,body.global_position+Vector3.BACK*0.93+UP*0.77)
			if t.check(await until(HZ,func():return marks.has("plated")),"an actual piece arrived"):
				t.check(b.get_meta(&"ord_scavenged",0)==c.get_instance_id() and not b.is_in_group(&"ammo") and b.freeze,"no duplicate free plate")
				var hp: float = body.hp
				pairs_of(m).touch("lightning","bolt",body.global_position+UP)
				t.check(hp-body.hp>0.65*Tuning.f("necromancy.skeleton_J") and marks.has("conducted"),"double conduction through iron")
				t.check(not b.freeze and b.is_in_group(&"ammo") and not b.has_meta(&"ord_scavenged") and b.collision_layer==Breakable.LAYER_RUBBLE,"the same object falls loose")
	await Kit.close(self,m)


func test_stepper_loses_only_an_iron_core_and_gets_the_same_wand_back() -> void:
	for code: int in [0,2]:
		var m := await duel({"wands":[0,code]})
		await lane(m,5.0,5.0)
		var wizard := m.wizard(1)
		var f := wizard.f
		var wand := wizard.held_wand()
		var at := foot_of(f)
		f.teleport(at+Vector3.FORWARD*4.5,true)
		var c := await cast_pair(m,BOOK[ID],"rune",at)
		if windy_paid(c,ID,"rune"):
			var marks: Dictionary = c.told
			await Kit.steps(self,HZ)
			f.teleport(at,true)
			if t.check(await until(HZ,func():return marks.has("magnetised")),"paid step"):
				if code==0:
					t.check(not marks.has("stripped") and wizard.held_wand()==wand,"plain oak stays in hand")
				elif t.check(marks.has("stripped") and wand.holder==null and wand.freeze,"the actual pin came out"):
					t.check(not RuneTrap.claim_control(f,0.1),"disarm spends the one control")
					t.check(await until(2*HZ,func():return wizard.held_wand()==wand and wand.holder==f and not wand.freeze),"same weapon returned")
		await Kit.close(self,m)


func test_a_late_grab_cannot_duplicate_a_loaded_weapon() -> void:
	# (A mantle has no power in an ordinary duel, duel.forms: it is drawn where a player may draw it, in the School Lab.)
	var m := await lab_match(BOOK[ID], {"foe":"still", "wands":[0,2]})
	await lane(m, 5.9, 5.0)
	var wizard := m.wizard(1)
	var f := wizard.f
	var w := wizard.held_wand()
	var hand := wizard.wand_side()
	var layer := w.collision_layer
	var mask := w.collision_mask
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position)
	if windy_paid(c, ID, "imbue") and t.check(f.release(hand) == w, "the iron wand left its own hand"):
		# (Down the lane, which is clear: to his side a court column stands between him and the wand.)
		var down: Vector3 = (f.torso.global_position - c.source.torso.global_position).slide(UP).normalized()
		w.global_position = c.source.torso.global_position + down * 1.12
		w.linear_velocity = Vector3.ZERO
		w.angular_velocity = Vector3.ZERO
		var loan := c.get_instance_id()
		if t.check(await until(HZ, func(): return w.get_meta(&"ord_scavenged", 0) == loan), "the mantle receives this original wand"):
			t.check(w.freeze and w.holder == null and w not in Combat.current.loose_weapons, "out of the loose pool")
			t.check(not f.pick_up(hand, w, true) and w.holder == null and w.freeze, "a stale grab still sees the reservation")
			c.retire()
			t.check(not w.has_meta(&"ord_scavenged") and not w.freeze and w.collision_layer == layer
				and w.collision_mask == mask and Combat.current.loose_weapons.count(w) == 1, "retirement returns the original just once")
			t.check(f.pick_up(hand, w, true) and wizard.held_wand() == w and w not in Combat.current.loose_weapons, "the same hand can now take it")
	await Kit.close(self, m)
