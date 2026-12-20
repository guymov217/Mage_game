extends RefCounted
## Shared steps of package C's suites (test_duel_round, test_duel_match, test_duel_hud): a short duel against a scripted
## dummy (no bot needed), the bow, waiting for a phase or a round, a cut that takes voxels, both hands off.

const DEFAULTS := {"seed": 7, "headless": true, "foe": "dummy", "round_s": 6.0, "final_test_at_s": 4.0, "between_s": 0.1}


static func start(holder: Node, o := {}) -> DuelMatch:
	var opts := DEFAULTS.duplicate()
	opts.merge(o, true)
	return DuelMatch.start(holder, opts)


static func steps(holder: Node, n: int) -> void:
	for i in n:
		await holder.get_tree().physics_frame


## Both bow at once (each presses his wand hand's button), then wait for the fight.
static func fight(holder: Node, m: DuelMatch) -> bool:
	if not await wait_phase(holder, m, "bow", 240):
		return false
	for s in 2:
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	return await wait_phase(holder, m, "fight", 30)


## Wait (at most `n` physics steps) for `m` to reach phase `p`.
static func wait_phase(holder: Node, m: DuelMatch, p: String, n: int) -> bool:
	for i in n:
		if m.phase == p and not m._building:
			return true
		await holder.get_tree().physics_frame
	return m.phase == p and not m._building


## Wait for round `r`'s bow (the rebuilt court).
static func wait_round(holder: Node, m: DuelMatch, r: int, n := 600) -> bool:
	for i in n:
		if m.round_i == r and m.phase == "bow" and not m._building:
			return true
		await holder.get_tree().physics_frame
	return m.round_i == r and m.phase == "bow"


static func close(holder: Node, m: DuelMatch) -> void:
	if is_instance_valid(m):
		m.queue_free()
	Physique.forced = ""
	Engine.time_scale = 1.0
	await steps(holder, 3)


## A medium cut across `f`'s forearm on `side` (a spell's, through SpellHits): it takes voxels, never the limb at once.
static func cut(f: Fighter, side := "L", J := 26.0) -> Dictionary:
	var fo: VoxelPart = f.by_name["forearm" + side]
	var hb := fo.global_transform.basis.orthonormalized()
	var ev := HitEvent.new()
	ev.kind = "cut"
	ev.school = "ice"
	ev.point = fo.global_position
	ev.velocity = (hb * Vector3(1, 0, 0)) * 22.0
	SpellHits.set_edge(ev, hb * Vector3(0, 0, 1))
	ev.mass_kg = J / 22.0
	return SpellHits.apply(ev, f, fo)


## Both his forearms cut through at the wrist (the round is lost by "hands").
static func both_hands_off(f: Fighter) -> void:
	for sd in ["L", "R"]:
		var fo: VoxelPart = f.by_name["forearm" + sd]
		var keep := PackedInt32Array()
		for i in fo.fx.size():
			if fo.alive[i] and fo.fy[i] <= 3:
				keep.append(i)
		f.sever(fo, {"removed": [], "severed": []}, keep)
