extends "res://tests/aperture_kit.gd"
const ID := "blind_ribbon"
const ORDER := "arcane+shadow"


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
		t.eq(offer.call(), "wall", "cover his path")
		foe.pos = me.pos + Vector3.LEFT * 2.21
		t.eq(offer.call(), "burst", "punish the rush")
	await Kit.close(self, m)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func _knock(m: DuelMatch,p: VoxelPart,momentum: float) -> void:
	var h := HitEvent.new()
	h.caster_id = m.wizard(0).slot
	h.school = "earth"
	h.kind = "blunt"
	h.velocity = Vector3.RIGHT*momentum
	h.mass_kg = 1.0
	h.set_meta(&"bone_safe",true)
	HitQueue.current.push(h,m.wizard(1).f,p,momentum,p.global_position,966,Vector3.RIGHT)
	m.court.hits.drain()


func test_receipt_air_cannot_strip_a_blindfold_but_a_head_blow_can() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("band")),"a band on the victim"):
			t.check(c.home.blinded(f) and not c.home.blinded(c.source),"personal blind")
			t.check(m.court.can_read_trace(m.wizard(0),m.wizard(1)),"their glyph is still visible")
			pairs_of(m).touch("air","bolt",f.head.global_position)
			var j := Tuning.f("combo.arcane_shadow.knock_off_impulse")
			_knock(m,f.torso,j*2.65)
			t.check(c.home.blinded(f),"wind and body blow leave the knot")
			_knock(m,f.head,j*2.65)
			t.check(notes.has("knocked") and not c.home.blinded(f) and not f.has_meta(&"blind_ribbon"),"one actual head impact clears it")
	await Kit.close(self,m)


func test_space_swallows_a_flying_arcane_sphere() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.25,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"true flight"):
		var notes: Dictionary = c.told
		var shot: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("space","bolt",shot.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("swallowed") and not notes.has("pressure") and not notes.has("band"),"the body and its blind are gone")
	await Kit.close(self,m)


func test_a_band_needs_this_spells_actual_beast_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d),d.caster,a,ID,"bolt")
	var c := await cast_at(d,a,BOOK[ID])
	if t.check(not w.is_empty(),ID+" joined the paid sweep") and _paid_sweep(w,d.caster,c,ID+" bolt"):
		var notes: Dictionary = c.told
		var uid := a.get_instance_id()
		var ready := await until(2*HZ,func():return notes.get("night_skin",0)==uid)
		t.check(ready and _sweep_loss(w,a) and w.affected and notes.get("band",0)==uid,
			"the paid contact, lost cells and visible band belong to this creature")
	await shut(d)
