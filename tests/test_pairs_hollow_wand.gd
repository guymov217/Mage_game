extends "res://tests/dark_floor_kit.gd"
const ID := "hollow_wand"
const ORDER := "illusion+metal"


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


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _ready_iron(m: DuelMatch) -> void:
	var f := m.wizard(1).f
	var side := m.wizard(1).wand_side()
	var w := m.wizard(1).held_wand()
	t.check(is_instance_valid(w) and w.holder==f and not w.freeze and not f.fixed_hand[side]
			and m.casters[1].ctx.wand_code==2,"a free hand holds the actual iron-pinned wand")
	# Present a broad, uncovered back. Leave the live wand in the working hand.
	f.set_armor_pieces([])
	aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
	await Kit.steps(self,60)
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
		if body==f and h.get_meta(&"pair","")==ORDER:
			print("HOLLOW_CONTACT part=",p.part_name," damage=",res.get("dmg",0.0)," clot=",res.get("clot",false),
				" blocked=",res.get("blocked",false)," guarded=",Knockback.guarded(body)," hand=",w.holder==body))


func test_the_same_wand_lands_and_only_one_empty_stroke_is_spent() -> void:
	var m := await duel({"wands":[0,2]})
	await lane(m,6.61,5.0)
	await _ready_iron(m)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var layer := w.collision_layer
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("bluff")),"an actual iron wand pulled loose" + str(marks.keys())):
			var q: Dictionary = c.hands[f.get_instance_id()]
			var image: MultiMeshInstance3D = q.image
			t.check(marks.get("magnet")==f.get_instance_id() and q.w==w and q.paid and not w.welded,
				"the first paid magnet took exactly the held wand off its grip")
			t.check(marks.lost==w and w.holder==null and image.multimesh==w.mm,"same iron lost, a drawing in its place")
			t.check(not RuneTrap.claim_control(f,0.1),"one control immunity")
			var h := ci.wand_hand()
			t.check(ci.can_begin(h),"a clean hand is available")
			ci.press(h)
			ci.unpress(h)
			t.check(not ci.drawing and marks.has("empty_stroke") and not f.has_meta(&"ord_false_wand"),"the first press exposed the lie")
			ci.press(h)
			t.check(ci.drawing,"the next press can cast again")
			ci.cancel("dodge")
			ci.unpress(h)
			if t.check(await until(HZ,func():return marks.has("clatter")),"the real wand landed audibly"):
				t.check(not w.freeze and w.collision_layer==layer and marks.clatter.distance_to(q.origin)<=Tuning.f("combo.disarm_max_m")+0.002,"one capped physical movement")
			t.check(await until(ceili(HZ*(Tuning.f("combo.pickpocket.recall_s")+0.7)),func():return w.holder==f),"the owner recovered the actual wand")
	await Kit.close(self,m)


func test_wood_has_pressure_without_a_fake_disarm() -> void:
	var m := await duel({"wands":[0,0]})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.fakes.size()==3,"one live lane"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(marks.has("pressure") and marks.has("wood") and hits.size()==1 and w.holder==f,"a wooden pin resists the magnet only")
		t.check(not marks.has("lost") and not f.has_meta(&"ord_false_wand"),"the hand is real")
	await Kit.close(self,m)


func test_a_reveal_spares_the_first_cast_but_does_not_rearm_the_rival() -> void:
	var m := await duel({"wands":[0,2]})
	await lane(m,6.53,5.0)
	await _ready_iron(m)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("bluff")),"a live decoy" + str(marks.keys())):
			var q: Dictionary = c.hands[f.get_instance_id()]
			var image: Node3D = q.image
			pairs_of(m).touch("light","bolt",q.arm.global_position)
			t.check(image.is_queued_for_deletion() and not f.has_meta(&"ord_false_wand") and q.w.holder==null,"the revealed weapon is still gone")
			var h := ci.wand_hand()
			ci.press(h)
			t.check(ci.drawing and not marks.has("empty_stroke"),"the free hand draws immediately")
			ci.cancel("dodge")
			ci.unpress(h)
	await Kit.close(self,m)


func test_lightning_overloads_one_real_lane_and_leaves_three_harmless_ones() -> void:
	var m := await duel({"wands":[0,2]})
	await lane(m,8.39,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.fakes.size()==3,"a real and three false magnets"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("lightning","bolt",p.pos)
		t.check(before.angle_to(p.vel)>0.83 and c.fakes.size()==3,"only the true magnet changed course")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure") and not marks.has("lost") and w.holder==f,"no control from an empty lane")
	await Kit.close(self,m)


func test_a_same_frame_reveal_cancels_only_the_pending_wand_image() -> void:
	var m := await duel({"wands":[0,2]})
	await lane(m,6.51,5.0)
	await _ready_iron(m)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var id := f.get_instance_id()
		var reveal := func(_h: HitEvent,who: Fighter,_p: VoxelPart,_res: Dictionary):
			if who==f and is_instance_valid(c) and c.hands.has(id):
				var q: Dictionary = c.hands[id]
				c.lit_segment(q.arm.global_position,q.arm.global_position+UP*0.13,0.09,f)
		m.court.hits.landed.connect(reveal)
		t.check(await until(2*HZ,func():return marks.has("lost")),"the real wand left the hand")
		t.check(marks.has("reveal") and not marks.has("bluff") and not f.has_meta(&"ord_false_wand"),"the revealed wrist cannot repaint the lie")
		t.check(await until(HZ,func():return marks.has("clatter")) and not w.freeze,"the uncloaked weapon landed")
		m.court.hits.landed.disconnect(reveal)
	await Kit.close(self,m)


func test_a_paid_bluff_uses_the_owner_workshop_finish_on_a_separate_node() -> void:
	const Parts := preload("res://scripts/duel/wand_parts.gd")
	var m := await duel({"wands":[0,2]})
	await lane(m,6.51,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var w := wiz.held_wand()
	var owner_mesh := wiz._wand_draw
	var build := wiz._workshop_code
	var run := Wizard.wand_run(w)
	var pieces := Wizard.wand_meshes(run,w.vox.size()-1,w.vs,wiz.wand_wood)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("bluff")),"an iron workshop wand was drawn"):
			var image: MultiMeshInstance3D = c.hands[f.get_instance_id()].image
			t.check(image.layers==0 and image.get_child_count()==pieces.size() and pieces.size()>0,"only the round shell is visible")
			for i in 3:
				var which := Parts.part(build,i)
				var index := int([0,3,4][i])
				if index<pieces.size():
					var piece := image.get_child(index) as MeshInstance3D
					var tint: Color = Color(Parts.PAINT[i][which]) if which!=0 else pieces[index][2]
					t.check(piece.position==pieces[index][1] and (piece.material_override as StandardMaterial3D).albedo_color.is_equal_approx(tint),"same visible finish and position")
			t.check(wiz._wand_draw==owner_mesh and wiz._workshop_code==build and Wizard.wand_run(w)==run and image.find_children("*","CollisionObject3D",true,false).is_empty(),"no second weapon or changes to the equipped original")
	await Kit.close(self,m)
