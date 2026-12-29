extends "res://tests/aperture_kit.gd"
const ID := "looming"
const ORDER := "size+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await _optical_receipt(false)
	await _optical_receipt(true)


# Change immunity between the exact physical collision and HitQueue's
# reply. The acceptance control uses the same lane, hand and ending.
func _optical_receipt(refuse: bool) -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 7.31, 5.0)
	var f := m.wizard(1).f
	var key := f.get_instance_id()
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	var label := ID + (" refused" if refuse else " accepted")
	if not windy_paid(c,ID,"bolt") or not t.check(c.thrown.size()==1 and not c.ev.auto_fired and not f.untouchable,
			label+" one manual carrier, vulnerable receiver"):
		await Kit.close(self,m)
		return
	var piece: SolidPieces.Piece = c.thrown[0]
	var serial := int(c.cast_id)
	var actor_id := c.get_instance_id()
	var slot := int(c.source.slot)
	var notes: Dictionary = c.told
	var contact := {"hits":0}
	var replies := []
	var impulses := []
	var giants: Dictionary = c.giants
	c.body_affected.connect(func(who: Fighter): replies.append(who.get_instance_id()))
	Knockback.current.pushed.connect(func(who: Fighter, info: Dictionary) -> void:
		if who == f and info.get("school","") == "size":
			impulses.append(info.v))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
		if p != piece or p.cast != serial or info.get("fighter") != f or not info.get("first",false):
			return
		for row: Dictionary in m.court.hits._q:
			if row.get("cast",-1) != serial or row.f != f or row.part != info.part:
				continue
			var h: HitEvent = row.ev
			if h.caster_id != slot or h.get_meta(&"pair","") != ORDER or h.get_meta(&"measured_cast",0) != actor_id:
				continue
			contact["event"] = h
			contact["part"] = row.part
			contact["clean"] = (not f.untouchable and replies.is_empty() and impulses.is_empty()
					and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("giant"))
			if refuse:
				f.untouchable = true
			break)
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, part: VoxelPart, result: Dictionary) -> void:
		if h == contact.get("event") and who == f and part == contact.get("part"):
			contact.hits += 1
			contact["blocked"] = result.is_empty() or result.get("blocked",false)
			contact["immune"] = f.untouchable
			if refuse:
				f.untouchable = false)
	var landed := await until(2*HZ, func(): return contact.hits == 1)
	f.untouchable = false
	if not t.check(landed and contact.blocked == refuse and contact.immune == refuse,
			label+" same caster, cast, actor, projectile, body, part and delivery"):
		await Kit.close(self,m)
		return
	t.check(contact.clean,label+" no premature push, marker or image at collision")
	if refuse:
		# A delayed response must not slip through once the fighter is vulnerable.
		await Kit.steps(self,HZ/3)
		t.check(replies.is_empty() and impulses.is_empty() and not notes.has("paid_off")
				and not notes.has("pressure") and not notes.has("scale_hit"),label+" no physical follow-through")
		t.check(giants.is_empty() and not notes.has("giant") and not notes.has("snap"),
				label+" no silhouette, flare or impact cue")
	else:
		t.check(replies == [key] and notes.get("paid_off") == f and notes.get("pressure",0) == key
				and impulses.size()==1 and impulses[0].length()>0.0,label+" one physical reply on the struck wizard")
		await Kit.steps(self,HZ/4)
		if t.check(giants.has(key) and notes.get("giant",0)==key,label+" image belongs to the recipient"):
			var image: Node3D = giants[key].copy
			t.check(is_instance_valid(image) and image.is_visible_in_tree() and image._caster == f
					and image.scale.y > 1.05,label+" real enlarged copy follows the target")
			f.untouchable = true
			await Kit.steps(self,3)
			t.check(giants.is_empty() and (not is_instance_valid(image) or not image.is_visible_in_tree()),
					label+" the active hostile image clears on immunity")
			f.untouchable = false
			await Kit.steps(self,4)
			t.check(giants.is_empty(),label+" immunity cannot restart the same counterfeit")
	t.eq(contact.hits,1,label+" one receipt")
	await Kit.close(self,m)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await friendly_flue(ID, ORDER)
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == ORDER:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "distant attack")
		foe.ward = true
		t.eq(offer.call(), "", "respect a raised Ward")
		foe.ward = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "follow a planted rival")
		foe.vel = Vector3.RIGHT * 4.25
		t.eq(offer.call(), "rune", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "nova", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_the_image_is_this_wizards_own_passive_equipment() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	var before := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("giant")),"a real lens raises the image"):
			await Kit.steps(self,HZ/3)
			var copy: Node3D=c.giants[f.get_instance_id()].copy
			t.check(copy._caster==f and is_equal_approx(copy.scale.y,Tuning.f("size.max_scale")),"target's exact body under the image")
			t.check(is_equal_approx(f.torso.mass,before) and copy.find_children("*","CollisionObject3D",true,false).is_empty(),"no duplicate physics or body enlargement")
			t.check(copy.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no voice or footsteps")
			for id: int in copy._pieces.keys():
				var worn := instance_from_id(id)
				var fake: GeometryInstance3D=copy._pieces[id].image
				if fake.visible and is_instance_valid(worn):
					t.check(fake.material_override==worn.material_override,"matching dyes and skin")
					t.check(fake.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"the only shadow is the removable projection")
			pairs_of(m).touch("light","bolt",f.torso.global_position)
			t.check(c.giants.is_empty() and notes.has("revealed"),"light cuts the entire illusion")
	await Kit.close(self,m)


func test_reverse_places_a_tiny_image_and_keeps_the_real_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.7,5.0)
	var f := m.wizard(1).f
	var c := await small_cast(m,ID,f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("giant")),"reversed lens landed"):
			await Kit.steps(self,HZ/3)
			var q: Dictionary=c.giants[f.get_instance_id()]
			t.check(q.k<1.0 and q.f==f and q.copy.global_position.y<f.torso.global_position.y,"lower image above the same feet")
	await Kit.close(self,m)


func test_imbue_uses_the_summoner_not_the_rival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.1,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var owner := m.wizard(0).f
		t.check(c.giants.size()==1 and c.giants[owner.get_instance_id()].copy._caster==owner,"owner appears larger")
		var at: Vector3=c.giants[owner.get_instance_id()].copy.global_position
		c.lit_segment(at-Vector3.RIGHT*2.0,at+Vector3.RIGHT*2.0,0.11,null)
		t.check(c.giants.is_empty() and c.struck.is_empty(),"crossing ray exposes the bluff without triggering an attack")
	await Kit.close(self,m)
