extends Node
## Compare server pose capture and frame encoding on a fixed scene. No ENet.
## Run both paths on the exact same physics step and matched wound cursors.
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const SEATS := 8
const PAIRS := 96
const WARM := 8
var issue := ""


func _ready() -> void:
	if OS.get_cmdline_user_args() != PackedStringArray(["--probe", "pose_compare"]) \
			or DisplayServer.get_name() != "headless" or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		printerr("Run --headless --fixed-fps 120 -- --probe pose_compare")
		get_tree().quit(2)
		return
	await get_tree().physics_frame
	var m := Kit.start(self, {"mode":"net", "arena":"bell_market", "players":SEATS, "seed":441,
		"party":true, "open_arena":true, "dedicated":true, "probe":true})
	var report := {"seats":SEATS, "seed":441, "pairs_per_scene":PAIRS, "warmup_pairs":WARM}
	if m.court.wizards.size() != SEATS or m.opts.arena != "bell_market" or m.phase != "bow":
		issue = "unexpected room"
	else:
		m._fight()
		await Kit.steps(self, 40)
		report.idle = _study(m, 0)
		if issue.is_empty():
			var active := _combat(m, report)
			if issue.is_empty():
				report.combat = _study(m, active)
	await Kit.close(self, m)
	report.exact = issue.is_empty() and report.has("combat") and report.combat.has("total")
	report.issue = issue
	print("POSE_COMPARE ", JSON.stringify(report))
	get_tree().quit(0 if report.exact else 1)


func _combat(m: DuelMatch, report: Dictionary) -> int:
	# Actual spell hit on the off hand. Also exercise pagination with
	# a known 67-voxel torso fixture on a different seat.
	var target := m.wizard(7)
	var before := m.court.rules.voxels_lost(target)
	Kit.cut(target.f, "L")
	report.ice_cut_voxels = m.court.rules.voxels_lost(target) - before
	if report.ice_cut_voxels <= 0:
		issue = "ice cut did not wound"
		return 0
	m.wizard(0).f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	var active := 0
	for s in SEATS:
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		for k in 100:
			ci.look(Vector2(1.0 + s * 0.3, sin((k + s) * 0.2) * 3.0))
		if ci.drawing:
			# Distinct fixture estimates make leaks visible. No release.
			ci.caster.preview = {"cost":16.0+s, "debt":2.0, "perfect":true}
			active += 1
	if active < SEATS - 1:
		issue = "missing active pens"
	return active


func _study(m: DuelMatch, active: int) -> Dictionary:
	var independent := []
	var batched := []
	for s in SEATS:
		independent.append(Pose.new())
		batched.append(Pose.new())
		if active and s % 2 == 1:
			# A previous update reached alternate recipients only.
			independent[s].capture(m, s)
			batched[s].capture(m, s)
	var step := m.step_n
	var results := {"independent":[], "batched":[]}
	var fastlz := []
	for n in WARM + PAIRS:
		# AB, BA, BA, AB balances order against two-page wound cycles.
		var first := n % 4 in [0, 3]
		var a: Dictionary
		var b: Dictionary
		if first:
			a = _trial(m, independent, n + 1, false)
			b = _trial(m, batched, n + 1, true)
		else:
			b = _trial(m, batched, n + 1, true)
			a = _trial(m, independent, n + 1, false)
		# All verification and the isolated FastLZ measurement happen
		# outside both timers. Frames.split includes encoding and chunking.
		if m.step_n != step or b.built != SEATS or var_to_bytes(a.frames) != var_to_bytes(b.frames) \
				or var_to_bytes(a.packets) != var_to_bytes(b.packets):
			issue = "frame, split or step mismatch at pair %d" % n
			return {}
		for s in SEATS:
			var pose: Pose = independent[s]
			var candidate: Pose = batched[s]
			if a.packets[s].is_empty() or pose._offset != candidate._offset:
				issue = "missing packet or different cursor"
				return {}
			if active:
				var fighters: Array = a.frames[s].fighters
				var expected := Pose.WOUNDS if (n + s) % 2 == 0 else 3
				var pens := 0
				for i in SEATS:
					var f: Dictionary = fighters[i]
					if f.has("line"):
						pens += 1
					if f.has("ink") != (s == i and f.drawing):
						issue = "ink visibility"
						return {}
				if pens != active or fighters[0].scars.size() != expected or fighters[7].scars.is_empty():
					issue = "missing strokes or wound pages"
					return {}
		if n >= WARM:
			results.independent.append(a.times)
			results.batched.append(b.times)
			var raw := []
			for frame: Dictionary in a.frames:
				raw.append(var_to_bytes(frame))
			var start := Time.get_ticks_usec()
			for data: PackedByteArray in raw:
				data.compress(FileAccess.COMPRESSION_FASTLZ)
			fastlz.append(Time.get_ticks_usec() - start)
	var output := {"active_pens":active, "step":step, "fastlz_only_us":_summary(fastlz)}
	for metric in ["capture", "split", "total"]:
		var a := []
		var b := []
		var saved := []
		var wins := [0, 0]
		for n in PAIRS:
			var base: int = results.independent[n][metric]
			var trial: int = results.batched[n][metric]
			a.append(base)
			b.append(trial)
			saved.append(base - trial)
			if trial < base:
				wins[0 if n % 4 in [0, 3] else 1] += 1
		output[metric] = {"independent_us":_summary(a), "batch_us":_summary(b),
			"saved_us":_summary(saved), "wins_ab":wins[0], "wins_ba":wins[1]}
	return output


func _trial(m: DuelMatch, views: Array, seq: int, share: bool) -> Dictionary:
	var start := Time.get_ticks_usec()
	var batch := Pose.BodyBatch.new() if share else null
	var frames := []
	for s in SEATS:
		var d: Dictionary = views[s].capture(m, s, batch)
		d.merge({"seq":seq, "phase":m.phase, "last":m.last, "winner":m.winner})
		frames.append(d)
	var middle := Time.get_ticks_usec()
	var packets := []
	for d: Dictionary in frames:
		packets.append(Frames.split(d))
	var finish := Time.get_ticks_usec()
	return {"frames":frames, "packets":packets, "built":batch.bodies.size() if share else SEATS * SEATS,
		"times":{"capture":middle-start, "split":finish-middle, "total":finish-start}}


func _summary(samples: Array) -> Dictionary:
	samples.sort()
	var mid := samples.size() / 2
	return {"median":(samples[mid-1] + samples[mid]) / 2.0, "p95":samples[ceili(samples.size()*0.95)-1]}
