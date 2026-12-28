extends "res://tests/bound_ice_kit.gd"
const ID := "force_ice"


func test_eight_sheaths_and_moving_bodies() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "arcane then ice")
	await forms_on_a_man([ID])
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_rival_and_pane() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await winter_burn(ID)
	await bound_wall(ID)


func test_the_bot_reads_the_runner() -> void:
	await bound_bot(false)


func test_no_blunt_shatter_until_force_is_gone() -> void:
	var m := await duel()
	await lane(m, 6.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("sealed")), "a real hit seals a joint"):
			var p: VoxelPart = events.sealed
			var deadline := p.frozen_until
			var cap: float = c.cfg.freeze_s * clampf(float(c.share.ice), 0.0, 1.0)
			t.check(p != f.torso and p != f.head and deadline > VoxelPart.clock() and deadline - VoxelPart.clock() <= cap + 0.03, "one payload share on a real limb")
			t.check(c.marks.size() == 1 and not RuneTrap.claim_control(f, 0.12), "a single control claim")
			winter_hit(f, p, 6.0)
			t.check(events.has("ring") and is_equal_approx(p.frozen_until, deadline) and not events.has("shattered"), "the hit rings but neither cracks nor renews the lock")
			pairs_of(m).touch("space", "blunt", p.global_position)
			t.check(events.has("unbound") and p.frozen_until > VoxelPart.clock(), "Space leaves ordinary frost")
			winter_hit(f, p, 6.0)
			t.check(events.has("shattered") and c.marks.is_empty() and p.frozen_until <= VoxelPart.clock(), "one more real blow breaks that frost")
			t.check(f.alive and not p.severed and not RuneTrap.claim_control(f, 0.12), "no free sever or reset")
	await Kit.close(self, m)


func test_fire_and_expiry_only_remove_our_own_lock() -> void:
	for answer in ["fire", "wait", "other_ice"]:
		var m := await duel()
		await lane(m, 7.0, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("sealed")), "a single paid cuff"):
				var p: VoxelPart = events.sealed
				if answer == "wait":
					await Kit.steps(self, HZ * 2)
					t.check(events.has("released") and p.frozen_until <= VoxelPart.clock(), "ordinary expiry")
				elif answer == "other_ice":
					var deadline := VoxelPart.clock() + 3.4
					p.frozen_until = deadline
					c.retire()
					t.check(is_equal_approx(p.frozen_until, deadline), "retiring the older shell never clears somebody else's frost")
				else:
					pairs_of(m).touch("fire", "burn", p.global_position)
					t.check(events.has("melted") and p.frozen_until <= VoxelPart.clock() and not events.has("shattered"), "a flame melts instead of shattering")
		await Kit.close(self, m)


func _armour_checks(m: DuelMatch, c: Node, f: Fighter, p: VoxelPart) -> void:
	t.check(c.marks.size() == 1 and p.has_meta(&"force_cuff") and p.frozen_until <= VoxelPart.clock(), "one free arm in clear ice")
	var before := HitQueue.current.landed_n
	var whole := _voxels(f)
	winter_hit(f, p, 12.0, "cut")
	winter_hit(f, p, 11.0, "stab")
	t.check(HitQueue.current.landed_n == before and _voxels(f) == whole and c.told.has("turned"), "no cut, puncture or robe operation under a turned edge")
	var melee := f.apply_hit(p, {"impulse": 1.63, "type": "edge", "point": p.global_position, "dir": Vector3.RIGHT,
		"axis": UP, "hardness": 0.84, "sharpness": 0.82, "crush": 0.0, "nosever": true})
	t.check(melee.get("blocked", false), "direct melee meets the same cuff")
	winter_hit(f, p, 3.1)
	t.check(HitQueue.current.landed_n == before + 1 and p.has_meta(&"force_cuff"), "blunt force lands but the clear sheath holds")
	winter_hit(f, f.torso, 2.2, "cut")
	t.check(HitQueue.current.landed_n == before + 2, "other limbs are still vulnerable")
	pairs_of(m).touch("fire", "burn", p.global_position)
	t.check(not p.has_meta(&"force_cuff") and c.told.has("melted"), "fire restores the arm")
	winter_hit(f, p, 2.2, "stab")
	t.check(HitQueue.current.landed_n == before + 3, "a stab now reaches that same limb")


func test_a_friendly_bolt_never_queues_a_hit() -> void:
	var m := await duel()
	await lane(m, 6.7, 5.0)
	var f := m.wizard(1).f
	winter_friend(f)
	var whole := _voxels(f)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("armour")), "the travelling orb reached a friend"):
			t.check(not events.has("paid_off") and not events.has("sealed") and c.struck.is_empty() and whole == _voxels(f), "ally has no blow, recoil or freeze")
			_armour_checks(m, c, f, events.armour)
	await Kit.close(self, m)


func test_the_wand_arm_is_protected_without_a_counterattack() -> void:
	var m := await lab_match(BOOK[ID], {"foe": "still"})
	await lane(m, 5.2, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue") and t.check(c.told.has("armour"), "a paid gauntlet"):
		var p: VoxelPart = f.arm[CastBody.side_of(c.ev.hand)].fore
		t.check(c.told.armour == p and c.coat > 0.0 and c.lasting, "the casting hand wears the armour")
		_armour_checks(m, c, f, p)
		t.check(c.coat <= 0.0 and c.struck.is_empty() and not c.told.has("paid_off"), "all protection, no retaliation")
	await Kit.close(self, m)


func test_a_director_blow_cannot_provoke_an_armour_strike() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[ID])
	if winter_paid(c, ID, "imbue") and t.check(c.coat > 0.0 and c.told.has("armour"), "real coat in the director's room"):
		me.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		await Kit.steps(self, 5)
		t.check(c.told.has("shed") and c.told.armour.has_meta(&"force_cuff") and c.struck.is_empty(), "the caster kept their gauntlet and no beast was hit")
		var p: VoxelPart = c.told.armour
		c.retire()
		t.check(not p.has_meta(&"force_cuff"), "no protection outlives its actor")
	await shut(d)


func test_a_contained_fire_spot_melts_only_the_marked_joint() -> void:
	var m := await duel()
	await lane(m, 6.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var state: Dictionary = c.told
		if t.check(await until(HZ, func(): return state.has("sealed")), "a paid pressure lock on a real joint"):
			var limb: VoxelPart = state.sealed
			var deadline := limb.frozen_until
			var elsewhere := Fire.add_spot(f.torso, "sealed_fire", 0.51, f.torso.global_position)
			await Kit.steps(self, 2)
			t.check(not elsewhere.is_empty() and is_equal_approx(limb.frozen_until, deadline), "a separate spot cannot melt the joint")
			var local := Fire.add_spot(limb, "sealed_fire", 0.51, limb.global_position)
			t.check(not local.is_empty() and await until(HZ / 6, func(): return state.has("melted")), "actual local heat releases the joint")
			t.check(limb.frozen_until <= VoxelPart.clock() and not state.has("shattered"), "heat is a melt, not a second control")
	await Kit.close(self, m)
