extends "res://tests/aperture_kit.gd"
const ID := "heartwood"
const ORDER := "size+nature"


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
	var leaves: Dictionary = c.leaves
	var wand := m.wizard(1).held_wand()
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
					and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("leaf"))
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
		t.check(leaves.is_empty() and not notes.has("leaf") and not notes.has("barbed")
				and not notes.has("grew") and not notes.has("snap") and not wand.has_meta(&"heartwood_twigs")
				and f.slow_timer<=0.0,label+" no sprout, drag, growth or flare from a rejected body")
	else:
		t.check(replies == [key] and notes.get("paid_off") == f and notes.get("pressure",0) == key
				and impulses.size()==1 and impulses[0].length()>0.0,label+" one physical reply on the struck wizard")
		if t.check(leaves.has(key) and leaves[key].rod==wand and leaves[key].f==f
				and wand.get_meta(&"heartwood_twigs",0)==actor_id,label+" real twigs on the struck wizard's wand"):
			var ci: CasterInput = m.inputs[1]
			ci.press(ci.wand_hand())
			await Kit.steps(self,3)
			var line := ci.trace
			t.check(ci.drawing and is_instance_valid(line)
					and is_equal_approx(float(line.get_meta(&"ord_nib_speed",1.0)),Tuning.f("combo.regrow.wand_drag")),
					label+" the next physical hand actually slows")
			f.untouchable = true
			await Kit.steps(self,3)
			t.check(leaves.is_empty() and not wand.has_meta(&"heartwood_twigs")
					and ci.drawing and ci.trace==line,label+" immunity clears future drag without cancelling the stroke")
			f.untouchable = false
			ci.cancel("test")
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


func test_only_the_wand_grows_and_fire_clears_its_twigs() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var wand := m.wizard(1).held_wand()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("leaf")),"the living wand reacts to contact"):
			t.check(wand==m.wizard(1).held_wand() and wand.has_meta(&"heartwood_twigs"),"the existing wooden rod")
			var ci: CasterInput=m.inputs[1]
			ci.press(ci.wand_hand())
			await Kit.steps(self,3)
			var line := ci.trace
			t.check(ci.drawing and is_instance_valid(line) and is_equal_approx(float(line.get_meta(&"ord_nib_speed",1.0)),Tuning.f("combo.regrow.wand_drag")),"slower physical hand")
			pairs_of(m).touch("fire","bolt",wand.tip_world())
			t.check(notes.has("stripped") and not wand.has_meta(&"heartwood_twigs") and ci.drawing and ci.trace==line,"same unbroken stroke")
			ci.cancel("test")
	await Kit.close(self,m)


func test_large_seed_swells_real_crates_and_releases_them() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.45,5.0)
	var f := m.wizard(1).f
	var boxes := []
	for side: float in [-1.0,1.0]:
		var base: Vector3=foot_of(f)+Vector3.BACK*side*1.39
		var shape := BoxShape3D.new()
		shape.size=Vector3(0.46,0.62,0.47)
		var body := Breakable.make(m.court,"crate","wood",base,0.0,shape,UP*0.31,[],{},false,1.8)
		boxes.append(body)
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary=c.told
		if t.check(await until(HZ,func():return notes.has("grew")),"growth reaches loose wood"):
			for b: Breakable in boxes:
				t.check(b.whole_shape.scale.x>1.0,"the actual collider swells")
				const Available := preload("res://scripts/duel/pairs/prop_stock.gd")
				t.check(not Available._accept(b,false) and not Available.take({"body":b}) and not b.broken,"a borrowed shape cannot become a simultaneous animated prop")
				pairs_of(m).touch("fire","bolt",b.global_position)
				t.check(is_equal_approx(b.whole_shape.scale.x,1.0),"fire gives the original shape back")
				t.check(Available._accept(b,false), "only a released crate can walk again")
	await Kit.close(self,m)


func test_imbue_spends_one_live_leaf_on_an_incoming_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.3,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var h := HitEvent.new()
		h.caster_id=1
		h.school="earth"
		h.kind="blunt"
		h.mass_kg=1.0
		h.velocity=Vector3.LEFT*8.4
		h.point=f.torso.global_position
		HitQueue.current.push(h,f,f.torso,h.momentum(),h.point,7113,Vector3.LEFT)
		m.court.hits.drain()
		t.check(c.told.has("caught") and not f.has_meta(&"heartwood_guard") and not m.wizard(0).held_wand().has_meta(&"heartwood_twigs"),"one paid ward leaf")
	await Kit.close(self,m)
