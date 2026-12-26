extends "res://tests/pair_wave_kit.gd"
## Real paid drawings. The step across the finished patch is driven at
## known velocities so a mistaken walk/run threshold cannot pass by luck.
const BATCH := ["nightglass"]


func test_all_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.nightglass), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "eight forms of Black Ice")
	await forms_on_a_man(BATCH)


func test_all_active_forms_in_the_room() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_can_use_it_too() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node) -> bool:
	return t.check(c != null and c.spec.subject == "shadow" and c.spec.payload == "ice"
		and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after, "a paid crescent then triangle, not Murk or a water freeze")


func _landed(m: DuelMatch, f: Fighter) -> Node:
	var c := await cast_pair(m, BOOK.nightglass, "bolt", f.torso.global_position)
	if not _paid(c):
		return null
	var told: Dictionary = c.told
	if not t.check(await until(HZ * 2, func(): return told.has("glaze") and told.has("rimmed")), "a visible hit and a floor patch"):
		return null
	await Kit.steps(self, HZ / 3)
	return c


func test_one_wisp_one_dulled_joint_and_one_slip_per_runner() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await _landed(m, f)
	if is_instance_valid(c):
		var part: VoxelPart = c.told.rimmed
		t.check(c.told.has("paid_off") and c.cuffs.size() == 1 and c.cuffs[0].p == part and float(c.cuffs[0].k) > 0, "only the contacted joint is rimed")
		t.check(c.frozen(f) == null and part.frozen_until <= VoxelPart.clock(), "nothing is primed for an ice shatter")
		var paid := float(c._given.get(f.get_instance_id(), 0.0))
		t.check(paid > 0.0 and paid <= float(c.budget), "the wisp spends its one budget")
		t.check(not c.told.has("skid"), "the wisp cannot trip someone who stands still")
		var mark: Vector3 = c.told.glaze
		f.teleport(mark, true)
		await Kit.steps(self, 6)
		t.check(not c.glass.under(f).is_empty(), "the soles really are on glazed cells")
		f.torso.linear_velocity = Vector3.RIGHT * 2.1
		c._on_glass()
		t.check(f.state == "stand" and not c.told.has("skid"), "an ordinary walk is safe")
		f.torso.linear_velocity = Vector3.RIGHT * 3.8
		c._on_glass()
		t.check(c.told.get("skid") == f and f.state == "down", "the same stride at a sprint takes his feet away")
		t.check(not RuneTrap.claim_control(f, 0.1), "the fall shares the anti-chain clock")
		await Kit.steps(self, HZ * 2)
		f.teleport(mark, true)
		await Kit.steps(self, 6)
		t.check(f.state == "stand" and not c.glass.under(f).is_empty(), "he can stand in the same patch again")
		f.torso.linear_velocity = Vector3.RIGHT * 3.8
		c._on_glass()
		t.check(f.state == "stand" and c.glass.slipped.size() == 1, "the same sheet cannot trip him twice")
	await Kit.close(self, m)


func test_light_exposes_the_cells_and_fire_cuts_a_real_path() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var c := await _landed(m, m.wizard(1).f)
	if is_instance_valid(c):
		var at: Vector3 = c.told.glaze
		var dark := []
		c.paint(dark)
		t.check(c.glass.has(at) and not c.hazard(at).is_finite(), "a concealed hazard the bot cannot see")
		pairs_of(m).touch("light", "", at)
		var bright := []
		c.paint(bright)
		t.check(c.told.has("glint") and c.hazard(at).is_finite() and bright.size() > dark.size(), "the same real cells glint for the player and the bot")
		pairs_of(m).touch("fire", "burn", at)
		await Kit.steps(self, 12)
		t.check(c.told.has("melted") and not c.glass.has(at) and not c.glass.cells.is_empty(), "a fire-sized opening with dangerous edges")
		c.retire()
		t.check(c.glass.cells.is_empty() and not c.busy(), "the ordinary zone cap clears all residual matter")
	await Kit.close(self, m)


func test_light_alters_the_real_wisp_in_flight() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.nightglass, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.thrown.size() == 1, "one shadow body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var told: Dictionary = c.told
		pairs_of(m).touch("light", "", p.pos)
		t.check(told.has("turned") and c.look.bright and p.vel.angle_to(before) > 0.35, "light makes the wisp glint and swerve")
		await Kit.steps(self, HZ)
		t.check(not told.has("rimmed"), "it went wide")
	await Kit.close(self, m)


func test_a_real_ward_leaves_no_patch_behind() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.nightglass)
	if _paid(c):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("glaze") and not told.has("paid_off"), "the pane takes the wisp and the slick")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_moving_toad_takes_real_matter_loss() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.nightglass)
	if _paid(c):
		var told: Dictionary = c.told
		t.check(await until(HZ * 2, func(): return told.has("rimmed") and told.has("paid_off")), "the same wisp touches the running creature")
		t.check(await until(HZ * 2, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the room actually removed cells")
	await shut(d)


func test_a_bot_reads_the_runners_feet_and_respects_the_ward() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "an active pair book"):
		m.bot.set_physics_process(false)
		var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
		var seen := {"slot": 0, "pos": me.pos + Vector3.LEFT * 2.0, "vel": Vector3.RIGHT * 3.8,
			"airborne": false, "down": false, "drawing": false, "ward": false}
		var form := func(extra: Dictionary) -> String:
			for r: Dictionary in m.bot._pairs.reasons(me, seen.merged(extra, true)):
				if r.pair == "shadow+ice":
					return r.form
			return ""
		t.eq(form.call({}), "burst", "intercept an incoming runner")
		t.eq(form.call({"vel": Vector3.ZERO, "drawing": true}), "bolt", "catch an exposed drawing hand")
		t.eq(form.call({"airborne": true}), "", "do not lay ice under a jumper")
		t.eq(form.call({"ward": true}), "", "hold fire against the pane")
	await Kit.close(self, m)
