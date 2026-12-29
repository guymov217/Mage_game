extends "res://tests/shade_kit.gd"
const ID := "doppelganger"
const ORDER := "shadow+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await shade_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_live_intercept() -> void:
	await moving_lens(ID,ORDER)


func test_paid_peel_mirrors_the_actual_victim_and_splits_seeking_without_a_second_hit() -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var source := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("peeled")),"a real wisp contact"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var image: Node3D = q.image
			var twin := preload("res://scripts/duel/pairs/shadow_twin.gd")
			var origin := source.torso.global_position
			var real := f.torso.global_position
			t.check(image._caster==f and image.scale==Vector3.ONE and not is_instance_valid(image._light),"the struck person, not a generic caster")
			t.check(image.find_children("*","CollisionObject3D",true,false).is_empty() and image.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no collision or footsteps")
			t.check(twin.offer(source,f,origin,real,0)==q.at and twin.offer(source,f,origin,real,1)==real,"only one seeker of each pair is fooled")
			t.check(twin.offer(f,source,real,origin,0)==q.at,"even the marked rival can misdirect a summon")
			pairs_of(m).touch("light","flash",q.at)
			t.check(marks.get("dispelled")==f.get_instance_id() and c.echoes.is_empty() and not f.has_meta(&"ord_shadow_echo"),"Light clears the false target")
			t.check(twin.offer(source,f,origin,real,0)==real,"a dispelled image can no longer guide a seeker")
			await Kit.steps(self,6)
			t.eq(hits.size(),1,"no simulated body damage")
	await Kit.close(self,m)


func test_imbue_clones_the_wearer_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.12,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.echoes.has(f.get_instance_id()),"owner projection"):
		var q: Dictionary = c.echoes[f.get_instance_id()]
		t.check(q.image._caster==f and not q.still and c.struck.is_empty(),"a harmless copy of the robe wearer")
		var rival: Fighter = m.wizard(1).f
		var twin := preload("res://scripts/duel/pairs/shadow_twin.gd")
		t.check(twin.offer(f,rival,f.torso.global_position,rival.torso.global_position,0)==rival.torso.global_position,"a defensive copy never diverts its own seeker")
		t.check(twin.offer(rival,f,rival.torso.global_position,f.torso.global_position,0)==q.at,"a hostile seeker can chase this decoy")
		assert_silent_appearance(q.image,m.wizard(0),m.wizard(1))
		c.retire()
		t.check(not f.has_meta(&"ord_shadow_echo") and c.echoes.is_empty(),"all leases released")
	await Kit.close(self,m)


func test_paid_shadow_mirrors_a_live_stroke_without_modifying_the_wearer() -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var w := m.wizard(0)
	var enemy := m.wizard(1)
	var ci: CasterInput = m.inputs[0]
	var cap: GeometryInstance3D = w.hat.mi
	var previous := cap.cast_shadow
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var uid := w.f.get_instance_id()
		if t.check(await until(HZ,func():return notes.get("peeled",0)==uid),"this rival peeled the local player"):
			var q: Dictionary = c.echoes[uid]
			var image: Node3D = q.image
			assert_silent_appearance(image,w,enemy)
			t.eq(cap.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"the still-worn hat lent its shadow")
			cap.hide()
			image._pose()
			t.eq(cap.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED,"a detached part immediately regains its setting")
			cap.show()
			assert_silent_appearance(image,w,enemy)
			ci.press(ci.wand_hand())
			if t.check(ci.drawing and is_instance_valid(ci.trace),"can draw through the live effect"):
				ci.look(Vector2(96.0,-62.0))
				ci.look(Vector2(-22.0,118.0))
				var samples := ci.stroke.points.duplicate()
				var pen := ci.pen
				var trace := ci.trace
				var fake := []
				c._false_stroke(fake,q)
				if t.check(fake.size()==trace.pts.size() and fake.size()>=2,"only the decoy produces mirrored marks"):
					var pick := 0
					var max_side := 0.0
					for n: int in trace.pts.size():
						var offset := absf(trace.local_of(trace.pts[n]).x)
						if offset>max_side:
							max_side = offset
							pick = n
					var mark := trace.local_of(trace.pts[pick])
					var mirror := Vector3(-mark.x,mark.y,mark.z)
					var shifted: Vector3 = q.at+(trace.to_global(mirror)-w.f.torso.global_position)
					t.check(max_side>0.0001 and (fake[pick][0] as Vector3).is_equal_approx(shifted),"only the false mark is reflected")
				pairs_of(m).touch("light","flash",q.at)
				t.check(ci.drawing and ci.stroke.points==samples and ci.pen==pen and ci.trace==trace,"the original hand still has its own points")
				t.eq(cap.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED,"Light returns the exact initial shadow setting")
				ci.cancel()
				ci.unpress(ci.wand_hand())
	cap.cast_shadow = previous
	await Kit.close(self,m)
