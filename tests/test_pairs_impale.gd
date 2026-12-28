extends "res://tests/bound_ice_kit.gd"
const ID := "impale"


func test_the_eight_rigid_shapes() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice then arcane")
	await forms_on_a_man([ID])


func test_moving_target_and_paid_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, false, "shed", true)


func contact_effect(_id: String, events: Dictionary, _c: Node) -> void:
	t.check(events.has("caught") and events.caught.fighter == events.paid_off, "the biting beast caught its own limb")


func test_rival_ward_and_inflight_fire() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await winter_burn(ID)


func test_the_bot_checks_for_real_backing() -> void:
	await bound_bot(true)


func test_the_stake_opens_a_real_gap() -> void:
	await bound_wall(ID)


func test_one_paid_pin_then_one_real_widening() -> void:
	var m := await duel()
	await lane(m, 7.4, 5.0)
	var f := m.wizard(1).f
	var b := await backing(m, f)
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _r: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "ice+arcane":
			hits.append({"p": p, "h": h}))
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return events.has("pinned")), "a nail reaches through to the stone"):
			var row: Dictionary = c.marks[f.get_instance_id()]
			var nail: Dictionary = row.links[0]
			t.check(nail.base == b and row.links.size() == 1 and nail.at.distance_to(nail.anchor) <= Tuning.f("combo.impale.reach_m") + 0.08, "the actual wall holds this limb")
			t.check(hits.size() == 1 and hits[0].p == nail.p and hits[0].h.kind == "stab" and not hits[0].h.can_sever, "a non-severing deep stab")
			var art := []
			c.paint(art)
			t.check(art.size() > 28 and not RuneTrap.claim_control(f, 0.1), "the visible nail owns the control window")
			var ci: CasterInput = m.inputs[1]
			ci.human = false
			ci.move_axis = Vector2(0, 1)
			var tore := await until(HZ / 2, func(): return hits.size() > 1)
			ci.move_axis = Vector2.ZERO
			if t.check(tore and hits.size() == 2 and events.has("torn"), "walking away tears the wound once"):
				t.check(hits[1].p == hits[0].p and not hits[1].h.can_sever and hits[1].h.kind == "stab", "the same limb, no sever")
				t.check(hits[0].h.momentum() + hits[1].h.momentum() <= cap + 0.01, "a single Bolt budget including the tear")
				await Kit.steps(self, 15)
				t.check(f.alive and hits.size() == 2 and events.has("released") and not RuneTrap.claim_control(f, 0.1), "free, with immunity still intact")
	await Kit.close(self, m)


func test_open_ground_and_friendly_fire() -> void:
	for ally in [false, true]:
		var m := await duel()
		await lane(m, 6.7, 5.0)
		var f := m.wizard(1).f
		if ally:
			winter_friend(f)
			await backing(m, f)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			var struck_: Dictionary = c.struck
			await Kit.steps(self, HZ)
			t.check(not events.has("pinned") and not events.has("torn"), "no unsupported pin or team lock")
			if ally:
				t.check(struck_.is_empty() and not events.has("paid_off"), "no friendly injury")
			else:
				t.check(events.has("open_stab") and events.has("paid_off"), "backing absent but the stab still landed")
		await Kit.close(self, m)


func test_remove_the_force_or_melt_the_pin_without_a_wound() -> void:
	for school: String in ["space", "fire"]:
		var m := await duel()
		await lane(m, 6.8, 5.0)
		var f := m.wizard(1).f
		await backing(m, f)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("pinned")), "a force pin"):
				var link: Dictionary = c.marks[f.get_instance_id()].links[0]
				pairs_of(m).touch(school, "blunt", link.anchor)
				t.check(c.marks.is_empty() and events.has("melted" if school == "fire" else "unbound") and not events.has("torn"), "a free counter without another wound")
		await Kit.close(self, m)


func test_only_a_real_gripping_forearm_is_pinned_to_the_coat() -> void:
	var m := await lab_match(BOOK[ID], {"foe": "still"})
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		var events: Dictionary = c.told
		f.teleport(foot_of(me) + Vector3.RIGHT * 0.94, true)
		var social := Social.new(m.court)
		var joint := social.hand_joint(f, "R", me.torso)
		f.holding = {"target": {"f": me}, "side": "R", "part": me.torso, "limb": null, "joint": joint, "extra": null}
		me.grabbed_by = f
		if t.check(await until(HZ / 3, func(): return events.has("pinned")), "the grip really took"):
			var nail: Dictionary = c.marks[f.get_instance_id()].links[0]
			t.check(c.coat <= 0.0 and nail.p == f.arm.R.fore and nail.base == me.torso, "the holding hand caught in the moving coat")
		social.let_go(f)
	await Kit.close(self, m)


func test_a_caught_bolt_cannot_be_cancelled_by_the_old_cast() -> void:
	var m := await lab_match(BOOK.catcher, {"foe": "still", "pairs_both_seats": true})
	await lane(m, 8.0, 5.0)
	var me := m.wizard(0).f
	var other := m.wizard(1).f
	var spot := foot_of(me).lerp(foot_of(other), 0.23)
	var sentry := await cast_pair(m, BOOK.catcher, "raise", spot)
	if t.check(_story_receipt(sentry, "catcher", "raise") and not sentry.mitts.is_empty(), "a genuine paid shoulder sentry"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m, BOOK[ID], "bolt")
		if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "the other hand paid for a travelling body"):
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "the same body reached the sentry"):
				pairs_of(m).touch("fire", "blunt", p.pos)
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "the old payload no longer reacts")
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "the old owner cannot retire a held shot")
				t.check(await until(HZ, func(): return state.get("sent_back", -1) == first), "the original body travelled back")
				t.check(p.caster == me and not notes.has("paid_off"), "no stale pair wound")
	await Kit.close(self, m)
