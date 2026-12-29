extends "res://tests/aperture_kit.gd"
const ID := "springstep"
const ORDER := "size+alchemy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await _material_receipt(false)
	await _material_receipt(true)


# Change immunity between the exact physical collision and HitQueue's
# reply. The acceptance control uses the same lane, hand and ending.
func _material_receipt(refuse: bool) -> void:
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
	var cuffs: Array = c.cuffs
	var pads: Array = c.pads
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
					and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("rubber_on"))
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
	t.check(contact.clean,label+" no premature push, cuff or twig at collision")
	if refuse:
		# A delayed response must not slip through once the fighter is vulnerable.
		await Kit.steps(self,HZ/3)
		t.check(replies.is_empty() and impulses.is_empty() and not notes.has("paid_off")
				and not notes.has("pressure") and not notes.has("scale_hit"),label+" no physical follow-through")
		t.check(cuffs.is_empty() and pads.is_empty() and not notes.has("rubber_on") and not notes.has("pad")
				and not notes.has("snap") and not contact.part.has_meta(&"ord_rubber_carom"),
				label+" no rubber, flare or ground pad from a rejected body")
	else:
		t.check(replies == [key] and notes.get("paid_off") == f and notes.get("pressure",0) == key
				and impulses.size()==1 and impulses[0].length()>0.0,label+" one physical reply on the struck wizard")
		var limb: VoxelPart = contact.part
		var cuff: Dictionary = limb.get_meta(&"ord_rubber_carom",{})
		if t.check(not cuff.is_empty() and cuff.owner==actor_id and cuff.p==limb and cuff.f==f and not cuff.turned
				and cuffs.has(cuff) and pads.size()==1 and not notes.has("spring"),label+" real cuff and an unspent landing pad"):
			f.untouchable = true
			await Kit.steps(self,3)
			t.check(cuffs.is_empty() and cuff.finished and not limb.has_meta(&"ord_rubber_carom")
					and pads.size()==1,label+" immunity frees the limb but leaves the ground mat")
			f.untouchable = false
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


func test_rubber_absorbs_a_real_compression_and_can_be_unmade() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.43,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("rubber_on")),"elastic material on a real limb"):
			var p: VoxelPart=notes.rubber_on
			t.check(not notes.has("spring"),"the forming strike did not spend its rebound")
			var h := HitEvent.new()
			h.caster_id=0
			h.school="earth"
			h.kind="blunt"
			h.mass_kg=1.0
			h.velocity=Vector3.RIGHT*9.4
			h.point=p.global_position
			h.can_sever=false
			HitQueue.current.push(h,f,p,h.momentum(),h.point,7844,Vector3.RIGHT)
			m.court.hits.drain()
			t.check(notes.has("spring") and p.has_meta(&"ord_rubber_carom"),"the second actual blow compresses a real cuff")
			pairs_of(m).alchemy_contact(p.global_position)
			t.check(notes.has("restored_plate") and not p.has_meta(&"ord_rubber_carom"),"alchemy releases the cell")
	await Kit.close(self,m)


func test_a_real_jump_returns_from_the_floor_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.4,5.0)
	var me := m.wizard(0)
	var c := await cast_pair(m,BOOK[ID],"burst",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("pad")),"the rubber floor exists"):
			t.check(me.jump(),"jump off a real mat")
			if t.check(await until(2*HZ,func():return notes.has("bounce")),"a landing becomes a bounce"):
				t.check(c.rebounded.size()==1 and c.rebounded.has(me.f.get_instance_id()),"a single landing is won")
				pairs_of(m).touch("fire","bolt",foot_of(me.f))
				t.check(notes.has("melted") and c.pads[0].hot,"rubber stops springing after fire")
	await Kit.close(self,m)


func test_the_raised_wall_sends_one_real_projectile_back() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.82,5.0)
	var target := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"wall",foot_of(target).lerp(foot_of(m.wizard(0).f),0.5))
	if windy_paid(c,ID,"wall"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("pad")),"wall armed"):
			var a: Vector3=c.pads[c.pads.size()/2].at+UP
			var p := SpellPhysics.bolt({"school":"earth","caster":target,"cast":6617,"size":1,"from":a+Vector3.RIGHT*1.68,"to":a,"speed":14.0})
			if t.check(await until(HZ/3,func():return notes.get("returned_piece",-1)==p.id),"incoming stone meets the wall"):
				t.check(p.vel.x>0.0 and p.vel.length()<14.0 and p.in_flight(),"real momentum reversed once with loss")
	await Kit.close(self,m)


func test_melted_pad_reaches_the_boot_only_after_cover_moves() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.52,5.0)
	var f := m.wizard(1).f
	var aim := foot_of(f)+Vector3.LEFT*1.25
	var c := await cast_pair(m,BOOK[ID],"bolt",aim)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pad")), "the paid lens leaves rubber in front of the foot"):
			var q: Dictionary = c.pads.front()
			var at: Vector3 = q.at
			# The original cast intentionally lands clear of the target.
			# Place the same fighter on the far side of the slab but within
			# this particular pad's radius. Keep the boot here for all three checks.
			var before: float = c.flat_gap(f,at)
			f.teleport(at + Vector3.RIGHT * float(q.r) * 0.68,true)
			print("SPRING_REACH before=",before," radius=",q.r," after=",c.flat_gap(f,at))
			var block := StaticBody3D.new()
			block.collision_layer = VoxelPart.LAYER_WORLD
			block.collision_mask = 0
			var wall := BoxShape3D.new()
			wall.size = Vector3(0.08,2.35,2.5)
			var cs := CollisionShape3D.new()
			cs.shape = wall
			block.add_child(cs)
			m.court.add_child(block)
			block.global_position = at.lerp(foot_of(f),0.5)+UP*1.14
			await Kit.steps(self,3)
			t.check(c.flat_gap(f,at)<float(q.r) and not c._grounded_pad(f,q), "the boot is in the radius beyond a thin slab")
			pairs_of(m).touch("fire","bolt",at)
			await Kit.steps(self,6)
			t.check(q.hot and not c.used.has(f.get_instance_id()), "a melted pad cannot claim control through solid cover")
			# Keep the same boot and pad. Only the team and the cover change.
			f.set_meta(&"duel_side",0)
			f.set_meta(&"duel_players",4)
			block.queue_free()
			await Kit.steps(self,5)
			t.check(c.friend(f) and c._grounded_pad(f,q) and not c.used.has(f.get_instance_id())
					and not notes.has("sticky") and f.slow_timer<=0.0, "open glue cannot spend a teammate's control")
			f.remove_meta(&"duel_side")
			f.remove_meta(&"duel_players")
			var pad_uses: Dictionary = c.used
			var boot_id: int = f.get_instance_id()
			if t.check(await until(HZ/3,func():return pad_uses.has(boot_id)), "the same pad can reach a hostile boot once clear"):
				t.check(notes.get("sticky")==f.get_instance_id() and f.slow_timer>0.0
						and is_equal_approx(f.slow_factor,0.63), "the exposed rubber slows this opponent's actual stride")
	await Kit.close(self,m)
