extends Node
## (Clothes, docs/tech/clothes.md 5, 7.18) The cloth's cost: a blow's cloth step (on_hit), a sweep, an upload and a frame
## with two burning wizards hung with flaps, against the budget keys (cloth.budget_*): nothing runs a frame for a whole
## robe. A timing suite: NOT in the gate (tests/GATE.txt), whose machines run several Godots on a few cores; run it alone
## on a quiet machine: sh tools/gate.sh test_cloth_budget.

var t
const Kit := preload("res://tests/cloth_kit.gd")


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## This thread's own time on the CPU (µs; Linux), -1 where the system does not give it.
static func _cpu_us() -> int:
	var fa := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if fa == null:
		return -1
	return int(fa.get_line().get_slice(" ", 0)) / 1000


static func _median(a: Array) -> int:
	if a.is_empty():
		return 0
	var b := a.duplicate()
	b.sort()
	return int(b[b.size() / 2])


func test_the_cloth_stays_in_its_budget() -> void:
	var c := Courtyard.open(self, true)
	await _steps(90)
	var cl := ClothLayer.current
	var src: Vector3 = (c.wizards[0] as Wizard).f.torso.global_position
	var src2: Vector3 = (c.wizards[1] as Wizard).f.torso.global_position
	var w0 := Time.get_ticks_usec()
	var c0 := _cpu_us()
	for w in c.wizards:
		var f: Fighter = (w as Wizard).f
		var from := src if w == c.wizards[1] else src2
		# Flaps on him, then his robe on fire in two places.
		for up in [0.18, 0.06, -0.06, -0.18]:
			Kit.strike(f, f.torso, from, "cut", "air", 18.0, up)
		Kit.strike(f, Kit.part_named(f, "thighL"), from, "cut", "air", 18.0, 0.05)
		Kit.strike(f, Kit.part_named(f, "thighR"), from, "cut", "air", 18.0, 0.05)
		Kit.strike(f, f.torso, from, "burn", "fire", 0.0, 0.1)
		Kit.strike(f, Kit.part_named(f, "thighL"), from, "burn", "fire", 0.0, -0.1)
	var f1: Fighter = (c.wizards[1] as Wizard).f
	for k in 6:
		var fo: VoxelPart = f1.arm.L.fore
		var mid := Kit.loose_mid(fo, ClothLayout.R_BELL_L) + Vector3(0, 0.02 * k, 0)
		Kit.blade_through(f1, fo, mid, Vector3.RIGHT, Vector3.BACK, 0.4, 0.3)
	# (How much the machine's other work stretched these blows: their wall time against this thread's CPU time.)
	var wall := Time.get_ticks_usec() - w0
	var cpu := _cpu_us() - c0
	var stretch := maxf(1.0, float(wall) / float(cpu)) if c0 >= 0 and cpu > 0 else 1.0
	print("     the blows: %d us on the wall, %d us on the CPU: stretched x%.2f" % [wall, cpu, stretch])
	# A second of the two of them burning: the slow step and the frame's uploads.
	var ticks := []
	var frames := []
	for k in 120:
		await get_tree().physics_frame
		ticks.append(cl.tick_us)
		frames.append(cl.frame_us)
	var hit_med := _median(cl.hit_us)
	var hit_worst: int = cl.hit_us.max()
	var sorted_us: Array = cl.hit_us.duplicate()
	sorted_us.sort()
	var hit_p90 := int(sorted_us[mini(sorted_us.size() - 1, int(0.9 * float(sorted_us.size())))])
	var sweep_worst: int = cl.sweep_us.max() if not cl.sweep_us.is_empty() else 0
	var up_med := _median(cl.upload_us)
	var tick_mean := 0.0
	for x in ticks:
		tick_mean += float(x)
	tick_mean /= float(ticks.size())
	var frame_mean := 0.0
	for x in frames:
		frame_mean += float(x)
	frame_mean /= float(frames.size())
	print("     on_hit median %d us, worst %d; sweep worst %d; upload median %d; slow step mean %.0f us (worst %d); frame mean %.0f us; burning %s %s" % [hit_med, hit_worst, sweep_worst, up_med, tick_mean, ticks.max(), frame_mean, ClothLayer.burning((c.wizards[0] as Wizard).f), ClothLayer.burning(f1)])
	print("     per op [count, total us, worst us]: %s" % [cl.op_us])
	# (The budget keys are an idle machine's; the suites run on shared machines, several Godots on a few cores. The
	# stretch is measured over the blows themselves (wall time against this thread's CPU time, Linux) and allowed, with
	# cloth.budget_slack on top: see its doc.)
	var load := stretch * Tuning.f("cloth.budget_slack")
	t.check(hit_med <= Tuning.i("cloth.budget_hit_us") * load, "a blow's cloth step: median %d us (budget %d)" % [hit_med, Tuning.i("cloth.budget_hit_us")])
	# (Its worst: the 90th of a hundred, a single sample's worst on a shared machine being the machine's.)
	t.check(hit_p90 <= Tuning.i("cloth.budget_hit_worst_us") * load, "its worst %d us, 90th percentile %d (budget %d)" % [hit_worst, hit_p90, Tuning.i("cloth.budget_hit_worst_us")])
	t.check(tick_mean + frame_mean <= float(Tuning.i("cloth.budget_frame_us")) * load, "a frame of two burning wizards: %.0f us (budget %d)" % [tick_mean + frame_mean, Tuning.i("cloth.budget_frame_us")])
	c.queue_free()
