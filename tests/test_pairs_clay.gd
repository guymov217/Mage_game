extends "res://tests/kiln_kit.gd"
const ID := "clay"
const ORDER := "water+alchemy"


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
	await kiln_bot(ORDER)
	await friendly_flue(ID, ORDER)




func test_a_wet_plate_dents_then_fires() -> void:
	await kiln_greave(ID, false, true)
	await kiln_reverse(ID)
	await payload_deflected(ID, "ice")


func test_a_slumped_course_takes_extra_local_damage() -> void:
	var m := await duel()
	await lane(m, 9.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one jet"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var b := kiln_wood(m, p.pos + p.vel.normalized() * 3.4, Vector3(0.44, 2.43, 3.5))
		if t.check(await until(HZ * 2, func(): return notes.has("slumped")), "wet vertical course sags under its own load"):
			var at: Vector3 = notes.softened
			var start := b.hp
			b.struck(at + Vector3.BACK * 1.31, 8.0, Vector3.RIGHT)
			var ordinary := start - b.hp
			var half := b.hp
			b.struck(at, 8.0, Vector3.RIGHT)
			t.check(half - b.hp > ordinary * 3.0 and notes.has("wall_dent"), "only the actual patch yields")
			c.unmake(at, 0.92)
			t.check(not b.has_meta(&"soft_course") and not b.broken and b.kind == "wood", "no whole-wall replacement")
	await Kit.close(self, m)


func test_footprint_and_release() -> void:
	var m := await duel()
	await lane(m, 5.34, 5.0)
	var f := m.wizard(1).f
	var start := float(f.mods.speed)
	var c := await cast_pair(m, BOOK[ID], "rune", foot_of(f))
	if windy_paid(c, ID, "rune"):
		var notes: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return notes.has("footprint")), "real step in the trap"):
			t.check(f.has_meta(&"clay_step") and f.mods.speed < start, "one dragging footprint")
			await Kit.steps(self, HZ)
			t.check(not f.has_meta(&"clay_step") and is_equal_approx(float(f.mods.speed), start), "walking restored")
	await Kit.close(self, m)


func _clay_story_shot(d: CreatureDirector, target: Vector3, symbols: Array, reversed_s: bool) -> CastEvent:
	look(d, target)
	var ci := d.yard.caster
	var before := d.caster.last_event
	var hand := func(first: int) -> Stroke:
		var pen := Guide.GuidePen.new(12 + first)
		pen.direction = Picker.flick(symbols[-1])
		var how := {"symbols": symbols, "ending": "bolt", "noise": 0.0, "speed": 1.2, "size": 0.23,
			"polarity": "mirrored" if reversed_s else "normal", "comma_s": 0.55,
			"events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
		return practised(d.caster, symbols, "bolt", how, pen, first)
	await draw_until(d.yard, d.caster, symbols, "bolt", hand)
	if ci.charged():
		await Kit.steps(self, 4)
		look(d, target)
		await tap(d.yard, ci.wand_hand())
	await Kit.steps(self, 2)
	return d.caster.last_event if d.caster.last_event != before else null


func test_story_reversed_s_lifts_the_piece_only_where_its_real_shot_lands() -> void:
	var d := await room("alchemy_toad")
	var home := pairs_in(d)
	var player := d.player()
	var way := ((d.active[0] as Creature).pos() - player).slide(UP).normalized()
	var aim := player + (way + way.cross(UP) * 0.73).normalized() * 3.8 - UP * 1.21
	d.caster.pool.mana = Tuning.f("mana.max")
	var laid := await _clay_story_shot(d, aim, BOOK.clay, false)
	var c: Node = home.last if is_instance_valid(home.last) else null
	if t.check(is_instance_valid(c) and laid != null and c.ev == laid and home.room.paid(laid)
			and c.spec.subject == "water" and c.spec.payload == "alchemy" and c.spec.form == "bolt", "a paid clay shot in a creature room"):
		if t.check(await until(HZ, func(): return is_instance_valid(c) and not c.fields.is_empty()), "a real mark reached the floor"):
			var q: Dictionary = c.fields.front()
			var marks: Dictionary = c.told
			var undo := await _clay_story_shot(d, q.at, ["S"], true)
			if t.check(undo != null and home.room.paid(undo) and preload("res://scripts/duel/pairs/alchemy_bead.gd").reverse(undo), "a paid inverted S through the room's own hand"):
				t.check(await until(HZ, func(): return marks.has("restored")), "the story projectile peeled a live clay patch")
				t.check(not is_instance_valid(c) or not c.fields.has(q), "the contacted patch was removed")
	await shut(d)
