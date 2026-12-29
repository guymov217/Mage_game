extends "res://tests/shine_kit.gd"
const ID := "penlight"
const ORDER := "size+light"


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
	var home := pairs_of(m)
	var flashes := []
	home.said.connect(func(actor: Node, tag: String) -> void:
		if actor.get_instance_id() == actor_id and tag == "flash":
			flashes.append(home.blinded(f)))
	c.body_affected.connect(func(who: Fighter): replies.append(who.get_instance_id()))
	Knockback.current.pushed.connect(func(who: Fighter, info: Dictionary) -> void:
		if who == f and info.get("school","") == "light":
			impulses.append(info.v))
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, info: Dictionary) -> void:
		if p != piece or p.cast != serial or info.get("fighter") != f or not info.get("first",false):
			return
		for row: Dictionary in m.court.hits._q:
			if row.get("cast",-1) != serial or row.f != f or row.part != info.part:
				continue
			var h: HitEvent = row.ev
			if h.caster_id != slot or h.get_meta(&"pair","") != ORDER or h.get_meta(&"living_scale",0) != actor_id:
				continue
			contact["event"] = h
			contact["part"] = row.part
			contact["clean"] = (not f.untouchable and replies.is_empty() and impulses.is_empty()
					and not notes.has("pressure") and not notes.has("paid_off") and not notes.has("lit_radius"))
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
		var marks: Dictionary = f.get_meta(&"paired_light_reveal",{})
		t.check(not notes.has("lit_radius") and not notes.has("exposure_s") and not notes.has("exposed")
				and not notes.has("flash") and flashes.is_empty() and not home.blinded(f) and not marks.has(actor_id),
				label+" no light, blind or reveal from a refused Bolt")
	else:
		t.check(replies == [key] and notes.get("paid_off") == f and notes.get("pressure",0) == key
				and impulses.size()==1 and impulses[0].length()>0.0,label+" one physical reply on the struck wizard")
		var visible := await until(HZ/4,func(): return notes.get("exposed",0)==key)
		var marks: Dictionary = f.get_meta(&"paired_light_reveal",{})
		if t.check(visible and is_instance_valid(c) and c.lanterns.size()==1 and c.shown.get(key)==f
				and marks.has(actor_id) and marks[actor_id].get_ref()==c,label+" real reveal owned by the paid lantern"):
			t.check(flashes==[true] and notes.get("flash")==f,label+" one facing flash with a live blind")
			var lamp: Dictionary = c.lanterns[0]
			var ticks := ceili(float(c.cfg.read_light_s)*HZ)+3
			f.untouchable = true
			await Kit.steps(self,ticks)
			marks = f.get_meta(&"paired_light_reveal",{})
			t.check(is_instance_valid(c) and c.lanterns.has(lamp) and not c.shown.has(key) and not marks.has(actor_id),
					label+" immunity hides the marker while the original light remains")
			f.untouchable = false
			await Kit.steps(self,ticks)
			marks = f.get_meta(&"paired_light_reveal",{})
			t.check(is_instance_valid(c) and c.lanterns.has(lamp) and c.shown.get(key)==f
					and marks.has(actor_id) and marks[actor_id].get_ref()==c and flashes==[true]
					and replies==[key] and impulses.size()==1,label+" same lamp reveals again without another flash or push")
	t.eq(contact.hits,1,label+" one receipt")
	await Kit.close(self,m)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await shine_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_long_shot_reverses_area_and_exposure_without_a_second_spend() -> void:
	var profiles := []
	for back: bool in [false,true]:
		var m := await lab_match(BOOK[ID])
		await lane(m,8.7,5.0)
		var f := m.wizard(1).f
		var aim := f.torso.global_position
		var hits := gravity_hits(m,f,ORDER)
		var c := await small_cast(m,ID,aim) if back else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("exposed")),"direct victim outlined"):
				profiles.append([notes.lit_radius,notes.exposure_s])
				t.check(c.shown.has(f.get_instance_id()),"actual marker is attached")
				var at: Vector3 = c.lanterns.front().at
				c.felt("shadow",at,0.34,1.0,aim)
				t.check(notes.has("darkened") and c.shown.is_empty() and c.lanterns.is_empty(),"a shadow at the core ends the reveal")
				await Kit.steps(self,14)
				t.eq(hits.size(),1,"one body budget")
		await Kit.close(self,m)
	if t.check(profiles.size()==2,"two paid polarities"):
		t.check(profiles[0][0]>profiles[1][0]*2.05 and profiles[0][1]<profiles[1][1]*0.45,"far glows find more but dazzle less")


func test_a_wall_gets_light_on_the_incoming_face() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.6, 5.0)
	var start := m.wizard(0).f.torso.global_position
	var foe := m.wizard(1).f.torso.global_position
	var block := StaticBody3D.new()
	block.collision_layer = VoxelPart.LAYER_WORLD
	block.collision_mask = 0
	var size_ := BoxShape3D.new()
	size_.size = Vector3(0.42, 2.82, 3.38)
	var collider := CollisionShape3D.new()
	collider.shape = size_
	block.add_child(collider)
	m.court.add_child(block)
	block.global_position = start.lerp(foe, 0.5)
	await Kit.steps(self, 4)
	var contacts := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
		if hit.get("collider") == block and hit.first and p.caster == m.wizard(0).f:
			contacts.append(hit))
	var c := await cast_pair(m, BOOK[ID], "bolt", block.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("lit_radius") and not contacts.is_empty()), "the paid lens contacts the wall"):
			var hit: Dictionary = contacts.front()
			var light_pos: Vector3 = c.lanterns.front().at
			var outward: Vector3 = hit.normal
			t.check(outward.dot(Vector3.LEFT)>0.96 and (light_pos - (hit.at as Vector3)).dot(outward)>0.05, "the contact normal places the lantern in open air")
			t.check(c.struck.is_empty() and not c.shown.has(m.wizard(1).f.get_instance_id()), "the wall protects the wizard behind it")
	await Kit.close(self,m)
