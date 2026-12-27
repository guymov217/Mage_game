extends "res://tests/edge_blood_kit.gd"
const ID := "crimson"
const ORDER := "blood+blades"


func test_every_ending_in_the_yard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_every_ending_on_a_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)


func test_rival_and_ward() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_sleeve_sender_and_bystander() -> void:
	await edge_guard(ID)
	await edge_beast(ID, false)
	await edge_beast(ID, true)


func test_bot_opportunities() -> void:
	await edge_bot(ORDER)


func test_blood_crescent_has_true_flow_but_no_first_stage_or_bone_harm() -> void:
	var m := await duel()
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var hits := edge_report(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if boil_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("crimson")), "a paid crescent opens actual skin"):
			if t.check(hits.size() == 1, "no automatic second hit"):
				var report: Dictionary = hits.front()
				var h: HitEvent = report.h
				var p: VoxelPart = report.p
				var result: Dictionary = report.res
				t.check(h.caster_id == m.wizard(0).f.slot and h.school == "blood" and h.kind == "cut", "attributed blood edge")
				t.check(not h.can_sever and h.has_meta(&"bone_safe") and h.wet > 0.0, "a wet surface cut")
				t.check(float(h.get_meta(&"depth_k")) <= Tuning.f("combo.crimson.depth"), "bounded depth")
				t.check(Shares.tissue(result, p) and p.bleed > 0.0 and result.get("chip", {}).get("shape", "") == "slice", "real loss and blood at the lip")
				# result.stage_one describes the guard on a previously intact
				# limb. Test the outcome after the cut, including _stage_one below.
				t.check(not result.has("sever_held") and p.fracture == 0 and not p.fractured and not p.severed and not p.hanging,
					"no held sever, fracture or detached bone")
				var missing := []
				for group: Dictionary in result.get("removed", []):
					if group.part == p:
						for k in group.indices:
							t.check(p.bone[k] == 0, "no bone cell taken")
							missing.append(k)
				t.check(not missing.is_empty() and not f._stage_one(p, p.to_local(h.point)), "one fresh crescent never prepares a sever")
				var rate := float(Tuning.arr("blades.bleed")[2]) * Tuning.f("blood.power") * clampf(c.spec.power, 0.47, 1.0)
				t.check(is_equal_approx(float(marks.deep), minf(rate, Tuning.f("blades.wound_bleed_cap"))), "large flow paid within the cap")
				t.check(Stitch.close(p), "the ordinary Life suture sees the wound")
				await Kit.steps(self, 6)
				t.check(not p.has_meta(Shares.KEY) and p.bleed <= 0.0, "no delayed resurrection of a closed seam")
				for k in missing:
					t.check(not p.alive[k], "sealing the bleed leaves the actual damage available to healing")
				p.restore_voxels(missing)
				for k in missing:
					t.check(p.alive[k] != 0, "ordinary voxel healing still finds every missing cell")
	await Kit.close(self, m)


func test_life_mends_payment_and_ice_or_stone_break_a_real_dart() -> void:
	for school: String in ["ice", "earth"]:
		var m := await duel()
		await lane(m, 8.3, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if boil_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "a real dart is in flight"):
			var p: SolidPieces.Piece = c.thrown.front()
			var marks: Dictionary = c.told
			var hits: Dictionary = c.struck
			var debt: float = c.ev.blood_debt
			t.check(p.mass_kg > 0.0 and is_equal_approx(p.mass_kg, float(c.cfg.capacity)), "blood has light but real mass")
			t.check(c.ev.open_cut > 0.0, "the caster still bears the price")
			pairs_of(m).touch("life", "heal", c.casting_arm().global_position)
			t.check(marks.has("sealed") and c.ev.open_cut == 0.0 and c.ev.blood_debt == debt, "close a cut without refunding the spell")
			pairs_of(m).touch(school, "bolt", p.pos)
			t.check(marks.has("brittle") and not p.in_flight(), school + " stops the edge")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not marks.has("paid_off"), "fragments never find the rival")
		await Kit.close(self, m)


func test_ice_opens_a_local_lane_in_the_hanging_curtain() -> void:
	var m := await duel()
	await lane(m, 8.3, 5.0)
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.4)
	if boil_paid(c, ID, "wall") and t.check(c.posts.size() >= 3, "a hanging curtain"):
		var count: int = c.posts.size()
		var first: Vector3 = c.posts.front()
		var far: Vector3 = c.posts.back()
		pairs_of(m).touch("ice", "bolt", first + UP)
		t.check(c.told.has("gap") and c.posts.size() < count and not c.posts.has(first) and c.posts.has(far), "one section yields, the far blade remains")
	await Kit.close(self, m)
